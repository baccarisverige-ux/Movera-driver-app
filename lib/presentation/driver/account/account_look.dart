import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// Small parts of the fleet and account pages in the new design
/// (approved pictures wfle1 and wall1), built on the shared parts of
/// movera_page.dart.

/// The grey words above a band with a count at the right edge ("Drivers
/// 2 drivers"). From text 1.6 the count stands under the words.
class CountedSection extends MoveraSection {
  const CountedSection(super.text, this.count, {super.key, this.countLabel});

  final String count;

  /// What a screen reader says in place of [count] when these rows wait for
  /// this account's answer.
  final String? countLabel;

  Widget _count(BuildContext context) => KeepWordsText(
    count,
    style: MoveraPageText.section.copyWith(
      color: MoveraTokens.of(context).label,
    ),
  );

  @override
  Widget build(BuildContext context) => MoveraInset(
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      children: [
        Semantics(
          header: true,
          child: KeepWordsText(
            text,
            style: MoveraPageText.section.copyWith(
              color: MoveraTokens.of(context).label,
            ),
          ),
        ),
        if (countLabel == null)
          _count(context)
        else
          Semantics(
            key: const ValueKey('invitation-badge'),
            container: true,
            excludeSemantics: true,
            label: countLabel,
            child: _count(context),
          ),
      ],
    ),
  );
}

/// What went wrong, in red on the grey; a screen reader says it at once.
class ErrorNotice extends MoveraNotice {
  const ErrorNotice(
    super.text, {
    super.key,
    super.textKey = const ValueKey('account-error'),
  });

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: MoveraInset(
      child: KeepWordsText(
        text,
        textKey: textKey,
        style: MoveraPageText.notice.copyWith(
          color: MoveraTokens.of(context).danger,
        ),
      ),
    ),
  );
}

/// A form's page: everything is built at once (a field in a lazy list
/// would lose its words when it scrolls away), with the shared gaps.
class FormPageBody extends StatelessWidget {
  const FormPageBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.only(bottom: 28 + MediaQuery.paddingOf(context).bottom),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: moveraSpaced(children),
    ),
  );
}

/// A band with its button right under it (wall1 no. 2, wall2 no. 7);
/// [notice] between them. A [MoveraBand], so that the page leaves the room
/// of a band above it.
class BandAndButton extends MoveraBand {
  BandAndButton({
    super.key,
    required Widget band,
    this.notice,
    required this.button,
    this.gap = 15,
  }) : super(children: [band]);

  final Widget? notice;
  final Widget button;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...children,
      if (notice != null) ...[const SizedBox(height: 9.5), notice!],
      SizedBox(height: gap),
      MoveraInset(child: button),
    ],
  );
}

/// Chips close to each other (wmyp1, wadd1): 44 pt to touch, not 48. At
/// large text a long word stays whole ([keepWordsScale]).
class CloseChips extends StatelessWidget {
  const CloseChips(this.chips, {super.key});

  final List<MoveraChoiceChip> chips;

  @override
  Widget build(BuildContext context) {
    if (!isLargeText(context)) {
      return Wrap(
        spacing: 6.5,
        children: [
          for (final chip in chips)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 44),
              child: chip,
            ),
        ],
      );
    }
    final style = MoveraPageText.style(
      14,
      weight: FontWeight.w500,
      color: MoveraTokens.of(context).text,
    );
    return LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 6.5,
        children: [
          for (final chip in chips)
            MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: _scaler(context, chip, style, box)),
              child: chip,
            ),
        ],
      ),
    );
  }

  /// The chip has 13 pt left and right of its words.
  TextScaler _scaler(
    BuildContext context,
    MoveraChoiceChip chip,
    TextStyle style,
    BoxConstraints box,
  ) {
    final held = keepWordsScale(context, chip.label, style, box.maxWidth - 27);
    return held == null
        ? MediaQuery.textScalerOf(context)
        : TextScaler.linear(held);
  }
}

/// The plus in the header of Vehicles (wveh3).
class PlusIcon extends StatelessWidget {
  const PlusIcon({super.key, this.color});

  /// The page's ink when null (it follows the mode).
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(24.8),
    painter: _Plus(color ?? MoveraTokens.of(context).text),
  );
}

class _Plus extends CustomPainter {
  const _Plus(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(const Offset(12, 5) * s, const Offset(12, 19) * s, paint)
      ..drawLine(const Offset(5, 12) * s, const Offset(19, 12) * s, paint);
  }

  @override
  bool shouldRepaint(_Plus old) => old.color != color;
}

/// White bands 14 pt apart (wmyp1, wveh3).
class ClosePanels extends StatelessWidget {
  const ClosePanels(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, child) in children.indexed) ...[
        if (i > 0) const SizedBox(height: 14.3),
        child,
      ],
    ],
  );
}

/// "Join your fleet" and the words under it, above a form (wadd1).
class LeadWords extends StatelessWidget {
  const LeadWords(this.title, this.text, {super.key, this.titleKey});

  final String title;
  final String text;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) => MoveraInset(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: KeepWordsText(
            title,
            textKey: titleKey,
            style: MoveraPageText.style(
              19.55,
              weight: FontWeight.w600,
              line: 26,
              color: MoveraTokens.of(context).text,
            ),
          ),
        ),
        const SizedBox(height: 3.9),
        KeepWordsText(
          text,
          style: MoveraPageText.notice.copyWith(
            fontSize: 14.34,
            height: 20.2 / 14.34,
            color: MoveraTokens.of(context).notice,
          ),
        ),
      ],
    ),
  );
}

/// The words at the left of a row of My fleet: a small grey line, the name,
/// a second grey line.
class FleetWords extends StatelessWidget {
  const FleetWords({
    super.key,
    this.above,
    required this.title,
    this.titleKey,
    this.strong = false,
    this.selectable = false,
    this.below = const [],
  });

  final String? above;
  final String title;
  final Key? titleKey;
  final bool strong;

  /// The fleet code can be marked and copied by hand.
  final bool selectable;

  /// Small grey lines under the name.
  final List<String> below;

  static final small = MoveraPageText.style(
    13.36,
    color: MoveraPageColors.second,
    line: 18.2,
  );

  /// [small] in the colours of the theme around [context] (dark mode G6).
  static TextStyle smallIn(BuildContext context) =>
      small.copyWith(color: MoveraTokens.of(context).textSecond);

  @override
  Widget build(BuildContext context) {
    final ink = MoveraTokens.of(context).text;
    final small = smallIn(context);
    final style = strong
        ? MoveraPageText.style(
            16.9,
            weight: FontWeight.w600,
            line: 22.2,
            spacing: -.16,
            color: ink,
          )
        : MoveraPageText.row.copyWith(height: 22.2 / 15.64, color: ink);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (above != null) KeepWordsText(above!, style: small),
        if (selectable)
          SelectableText(title, key: titleKey, style: style)
        else
          KeepWordsText(title, textKey: titleKey, style: style),
        for (final line in below) KeepWordsText(line, style: small),
      ],
    );
  }
}

/// A row of My fleet: [words] and something at the end; from text 1.6 the
/// end stands under the words.
class FleetRow extends StatelessWidget {
  const FleetRow({
    super.key,
    this.leading,
    required this.words,
    this.end,
    this.under,
  });

  final Widget? leading;
  final Widget words;
  final Widget? end;

  /// Under both, as wide as the row.
  final Widget? under;

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    // The air is the words': a word to press at the end has 44 pt to touch
    // and leaves the row its height.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.64),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 8.5)],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.4),
                  child: words,
                ),
              ),
              if (end != null && !large) ...[const SizedBox(width: 12), end!],
            ],
          ),
          if (end != null && large)
            Align(alignment: AlignmentDirectional.centerStart, child: end),
          if (under != null)
            Padding(padding: const EdgeInsets.only(bottom: 12.4), child: under),
        ],
      ),
    );
  }
}

/// A word to press at the end of a row ("Copy", "Remove"): 44 pt to touch,
/// while the row keeps the height of its words.
class RowWord extends StatelessWidget {
  const RowWord({
    super.key,
    required this.label,
    required this.onTap,
    this.color,
  });

  final String label;
  final VoidCallback? onTap;

  /// The page's blue words when null (it follows the mode).
  final Color? color;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: color ?? MoveraTokens.of(context).brandText,
      disabledForegroundColor: MoveraTokens.of(context).textMuted,
      minimumSize: const Size(44, 44),
      padding: EdgeInsets.zero,
      alignment: AlignmentDirectional.centerEnd,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
      textStyle: MoveraPageText.style(14, weight: FontWeight.w500),
    ),
    child: KeepWordsText(label, textAlign: TextAlign.center),
  );
}

/// Whole sentences in a white band (wall1 no. 1 and 2).
final bandSentence = MoveraPageText.style(
  15,
  color: const Color(0xFF3A3D44),
  line: 21.8,
);

/// [bandSentence] in the colours of the theme around [context] (dark mode
/// G6b); light is the same as [bandSentence].
TextStyle bandSentenceOf(BuildContext context) =>
    bandSentence.copyWith(color: AuthPalette.of(context).bandSentence);

/// A yes/no question as a sheet (wall1 no. 3, Log out). The words scroll
/// when they are longer than the screen; the buttons always stay on it.
/// True only for [yes]; the X, [no] and a tap outside are no.
Future<bool> askInSheet(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
  required String no,
  bool red = false,
  Key? yesKey,
  Key? noKey,
}) async {
  final answer = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: moveraSheetBarrier,
    elevation: 0,
    builder: (sheet) {
      // A second tap while the sheet closes must not close what is under it.
      void close(bool result) {
        if (!sheet.mounted || ModalRoute.of(sheet)?.isCurrent != true) return;
        popOwned(sheet, result);
      }

      // One white sheet behind both parts: no seam between them.
      return DecoratedBox(
        decoration: BoxDecoration(
          color: MoveraTokens.of(sheet).surfaceRaised,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20.9)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: MediaQuery.removePadding(
                context: sheet,
                removeBottom: true,
                child: MoveraSheet(
                  title: title,
                  onClose: () => close(false),
                  child: MoveraInset(
                    child: KeepWordsText(
                      body,
                      style: MoveraPageText.notice.copyWith(
                        fontSize: 14.7,
                        height: 21 / 14.7,
                        color: MoveraTokens.of(sheet).notice,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Material(
              color: MoveraTokens.of(sheet).surfaceRaised,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: MoveraInset(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (red)
                          MoveraButton.red(
                            key: yesKey,
                            label: yes,
                            height: 45.6,
                            onTap: () => close(true),
                          )
                        else
                          MoveraButton(
                            key: yesKey,
                            label: yes,
                            onTap: () => close(true),
                          ),
                        const SizedBox(height: 14.7),
                        MoveraButton.white(
                          key: noKey,
                          label: no,
                          height: 45.6,
                          onTap: () => close(false),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
  return answer == true;
}

/// "2026-12-16" as "16 December 2026" in the app's language; anything else
/// as the server wrote it.
String longDay(String day) {
  final at = DateTime.tryParse(day);
  return at == null ? day : DriverDates.dayMonthNameYear(at);
}
