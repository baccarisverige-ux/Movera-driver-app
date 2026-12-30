import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// Owner 2026-12-25 (plan/pictures/driver-old-look/pair-15-new-terms.png):
/// the new terms, over the whole screen. The text moves in one white card;
/// "I accept" is always in reach. Both terms screens of the gate use it.
class NewTermsPage extends StatelessWidget {
  const NewTermsPage({
    super.key,
    required this.title,
    required this.text,
    required this.acceptKey,
    required this.failed,
    required this.onAccept,
  });

  final String title;
  final List<Widget> text;
  final Key acceptKey;

  /// The answer was not saved: the line over the button.
  final bool failed;

  /// null: an answer is on its way.
  final VoidCallback? onAccept;

  // Dark mode G7: the words follow the mode (light = the picture).
  static TextStyle part(BuildContext context) => MoveraPageText.style(
    15.3,
    weight: FontWeight.w700,
    color: MoveraTokens.of(context).rideInk,
    line: 19.7,
    spacing: -.13,
  );
  static TextStyle body(BuildContext context) => MoveraPageText.style(
    13.6,
    color: MoveraTokens.of(context).termsMuted,
    line: 20.1,
  );
  static TextStyle _title(BuildContext context) => MoveraPageText.style(
    24.5,
    weight: FontWeight.w700,
    color: MoveraTokens.of(context).rideInk,
    line: 29.6,
    spacing: -.6,
  );

  static const _paper =
      '<svg viewBox="0 0 176 176"><defs>'
      '<linearGradient id="q" x1="0" y1="0" x2="1" y2="1">'
      '<stop offset="0" stop-color="#FFFFFF"/>'
      '<stop offset="1" stop-color="#E8EFF9"/></linearGradient></defs>'
      '<rect x="1" y="1" width="174" height="174" rx="48" fill="url(#q)" '
      'stroke="#DFE6F0" stroke-width="1.5"/>'
      '<path d="M61 48h37l19 19v55a7 7 0 0 1-7 7H61a7 7 0 0 1-7-7V55a7 7 0 0 '
      '1 7-7z" fill="none" stroke="#0A84FF" stroke-width="7" '
      'stroke-linejoin="round"/>'
      '<path d="M71 85h30M71 103h20" fill="none" stroke="#7FC0FF" '
      'stroke-width="7" stroke-linecap="round"/></svg>';

  static const _side = 16.2;

  @override
  Widget build(BuildContext context) {
    final edges = MediaQuery.paddingOf(context);
    // Little room: the head moves away with the text.
    final together =
        isLargeText(context) || MediaQuery.sizeOf(context).height < 640;
    final head = Container(
      width: double.infinity,
      color: MoveraTokens.of(context).contentCard,
      padding: EdgeInsets.fromLTRB(
        _side,
        edges.top + (together ? 12 : 16.7),
        _side,
        together ? 20 : 43.9,
      ),
      child: Column(
        children: [
          SvgPicture.string(
            _paper,
            width: 65.5,
            height: 65.5,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: 9.6),
          Semantics(
            header: true,
            child: KeepWordsText(
              title,
              textAlign: TextAlign.center,
              style: _title(context),
            ),
          ),
        ],
      ),
    );
    final words = Padding(
      padding: const EdgeInsets.fromLTRB(17.5, 18.4, 17.5, 18.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: text,
      ),
    );
    Widget card(Widget child) => Padding(
      padding: const EdgeInsets.fromLTRB(_side, 15.7, _side, 0),
      child: Material(
        key: const ValueKey<String>('new-terms-card'),
        color: MoveraTokens.of(context).contentCard,
        clipBehavior: Clip.antiAlias,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(17.5)),
        child: child,
      ),
    );
    return Positioned.fill(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: moveraStatusBar(context),
        child: RideLetters(
          child: Material(
            color: MoveraTokens.of(context).destGround,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (together)
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [head, card(words)],
                      ),
                    ),
                  )
                else ...[
                  head,
                  Expanded(child: card(SingleChildScrollView(child: words))),
                  const SizedBox(height: 8.7),
                ],
                _foot(context, edges.bottom),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _foot(BuildContext context, double edge) => Container(
    decoration: BoxDecoration(
      color: MoveraTokens.of(context).contentCard,
      boxShadow: [
        BoxShadow(
          color: Color(0x121B1C20),
          blurRadius: 8.7,
          offset: Offset(0, -2.6),
        ),
      ],
    ),
    padding: EdgeInsets.fromLTRB(19.2, 10.5, 19.2, edge < 12 ? 12 : edge + 2.7),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (failed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                tr.contentTermsFailed,
                textAlign: TextAlign.center,
                style: body(
                  context,
                ).copyWith(color: MoveraTokens.of(context).contentRed),
              ),
            ),
          RideQuestionPill(
            key: acceptKey,
            label: tr.contentTermsAccept,
            color: RideSheet.blue,
            fontSize: 16.6,
            weight: FontWeight.w700,
            onTap: onAccept,
          ),
        ],
      ),
    ),
  );
}
