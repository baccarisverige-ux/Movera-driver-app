import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// The virtual session's state in words: "Waiting for approval" until
/// Movera approves it, else the document's own word.
String virtualSessionWord(String status) => status == 'waiting_for_movera'
    ? tr.docWaitingForApproval
    : statusWord(tr, 'documentStatus', status) ?? tr.docWaitingForApproval;

/// Owner 2026-12-25 (plan/pictures/driver-old-look/
/// virtual-session-waiting.png): a tap on the virtual session (Documents,
/// or its reminder on Home) says only its state. The page with the booking
/// text (InfoSessionScreen) waits in the code until it is built further.
Future<void> showVirtualSession(
  BuildContext context, {
  String status = 'waiting_for_movera',
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: const Color(0xAD05080B),
  builder: (_) => VirtualSessionSheet(status: status),
);

class VirtualSessionSheet extends StatelessWidget {
  const VirtualSessionSheet({super.key, required this.status});

  final String status;

  static TextStyle _title(BuildContext context) => MoveraPageText.style(
    20.5,
    weight: FontWeight.w700,
    color: AuthPalette.of(context).sheetInk,
    line: 24.8,
    spacing: -.44,
  );
  static TextStyle _state(BuildContext context) => MoveraPageText.style(
    14,
    weight: FontWeight.w700,
    color: AuthPalette.of(context).sheetInk,
    line: 16.9,
  );

  /// Phosphor "video-camera-duotone", MIT, THIRD_PARTY_NOTICES.md.
  static const _picture =
      '<svg viewBox="0 0 176 176"><defs>'
      '<linearGradient id="p" x1="0" y1="0" x2="1" y2="1">'
      '<stop offset="0" stop-color="#FFFFFF"/>'
      '<stop offset="1" stop-color="#E8EFF9"/></linearGradient></defs>'
      '<rect x="1" y="1" width="174" height="174" rx="48" fill="url(#p)" '
      'stroke="#DFE6F0" stroke-width="1.5"/>'
      '<g transform="translate(33 33) scale(.4297)" fill="#0A84FF">'
      '<path opacity="0.2" d="M200,72V184a8,8,0,0,1-8,8H32a8,8,0,0,1-8-8V72a'
      '8,8,0,0,1,8-8H192A8,8,0,0,1,200,72Z"/>'
      '<path d="M251.77,73a8,8,0,0,0-8.21.39L208,97.05V72a16,16,0,0,0-16-16'
      'H32A16,16,0,0,0,16,72V184a16,16,0,0,0,16,16H192a16,16,0,0,0,16-16V159'
      'l35.56,23.71A8,8,0,0,0,248,184a8,8,0,0,0,8-8V80A8,8,0,0,0,251.77,73Z'
      'M192,184H32V72H192V184Zm48-22.95-32-21.33V116.28L240,95Z"/></g></svg>';

  @override
  Widget build(BuildContext context) {
    final edge = MediaQuery.paddingOf(context).bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight:
            MediaQuery.sizeOf(context).height -
            MediaQuery.paddingOf(context).top -
            44,
      ),
      child: RideLetters(
        child: Material(
          key: const ValueKey<String>('virtual-session'),
          color: AuthPalette.of(context).card,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              19.2,
              8.7,
              19.2,
              edge < 14 ? 14 : edge,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: RideQuestionGrip(
                    36.7,
                    3.5,
                    AuthPalette.of(context).grip,
                  ),
                ),
                const SizedBox(height: 21),
                Flexible(child: SingleChildScrollView(child: _what(context))),
                const SizedBox(height: 21.8),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 2,
                  child: RideQuestionPill(
                    key: const ValueKey<String>('virtual-session-ok'),
                    label: tr.ok,
                    color: RideSheet.blue,
                    fontSize: 16.2,
                    weight: FontWeight.w700,
                    onTap: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _what(BuildContext context) => Row(
    children: [
      SvgPicture.string(
        _picture,
        width: 76.9,
        height: 76.9,
        excludeFromSemantics: true,
      ),
      const SizedBox(width: 15.7),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: KeepWordsText(
                OnboardingSettingsStore.instance.nameOf(
                  OnboardingSettings.virtualSession,
                  tr.localeName,
                ),
                style: _title(context),
              ),
            ),
            const SizedBox(height: 7),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AuthPalette.of(context).sheetPill,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11.4,
                  vertical: 5.2,
                ),
                child: KeepWordsText(
                  virtualSessionWord(status),
                  textKey: const ValueKey<String>('virtual-session-state'),
                  style: _state(context),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
