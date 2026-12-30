import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The approved look of the open Home sheet (owner 2026-12-24, "Today",
/// whome5.png and whome4.png): a white head, a light grey body, full-width
/// white bands, solid grey icons. Every message on this sheet is a
/// [HomeSheetRow] in a [HomeSheetBand] ("any message come on this sheet
/// must be like this design").
abstract final class HomeSheetLook {
  // Dark mode G1: the colours are MoveraTokens (light = the approved
  // whome5 colours exactly): ink = text, text = notice, section = label,
  // sub = textValue, status = textSecond, body = surface, headLine =
  // headerLine, line = line, chevron = chevronStrong, handle =
  // handleStrong, blue = brand, red = danger, amber = warning.

  /// From the screen's edges, the icon, and from it to the words.
  static const double pad = 15.6;
  static const double icon = 27.4;
  static const double gap = 15;
  static const double textStart = pad + icon + gap;

  /// The rows of "Right now", of a list with a second line, and without.
  static const double rowHeight = 58.6;
  static const double statusRowHeight = 56;
  static const double shortRowHeight = 49;

  static const TextStyle _row = TextStyle(
    fontSize: 15.6,
    height: 1.29,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.2,
  );
  static const TextStyle _value = TextStyle(
    fontSize: 13.7,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const TextStyle _status = TextStyle(
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );
  static const TextStyle _section = TextStyle(
    fontSize: 14,
    height: 1.21,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.13,
  );

  static TextStyle rowStyle(BuildContext context) =>
      _row.copyWith(color: MoveraTokens.of(context).text);
  static TextStyle valueStyle(BuildContext context) =>
      _value.copyWith(color: MoveraTokens.of(context).textValue);
  static TextStyle statusStyle(BuildContext context) =>
      _status.copyWith(color: MoveraTokens.of(context).textSecond);
  static TextStyle sectionStyle(BuildContext context) =>
      _section.copyWith(color: MoveraTokens.of(context).label);
}

/// A full-width white band on the sheet's grey body.
class HomeSheetBand extends StatelessWidget {
  const HomeSheetBand({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: MoveraTokens.of(context).surfaceRaised,
    shape: Border.symmetric(
      horizontal: BorderSide(color: MoveraTokens.of(context).line),
    ),
    clipBehavior: Clip.hardEdge,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: child,
    ),
  );
}

/// The grey words over a band.
class HomeSheetSection extends StatelessWidget {
  const HomeSheetSection(this.label, {super.key, this.textKey, this.trailing});

  final String label;
  final Key? textKey;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      HomeSheetLook.pad,
      13,
      HomeSheetLook.pad,
      6.5,
    ),
    child: Row(
      children: [
        Expanded(
          child: KeepWordsText(
            label,
            textKey: textKey,
            from: 1,
            style: HomeSheetLook.sectionStyle(context),
          ),
        ),
        if (trailing case final trailing?) ...[
          const SizedBox(width: 8),
          trailing,
        ],
      ],
    ),
  );
}

/// A row's solid grey picture.
class HomeSheetIcon extends StatelessWidget {
  const HomeSheetIcon(this.asset, {super.key});

  final String asset;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset,
    width: HomeSheetLook.icon,
    height: HomeSheetLook.icon,
  );
}

/// The thin line between two rows of a band, from the words on.
class HomeSheetLine extends StatelessWidget {
  const HomeSheetLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: HomeSheetLook.textStart,
      right: HomeSheetLook.pad,
    ),
    child: SizedBox(
      height: 1,
      width: double.infinity,
      child: ColoredBox(color: MoveraTokens.of(context).line),
    ),
  );
}

/// A thin arrow: right at the end of a row, up or down over a list and in
/// the sheet's head.
class HomeSheetChevron extends StatelessWidget {
  const HomeSheetChevron({
    super.key,
    this.quarterTurns = 0,
    this.size = 14.3,
    this.stroke = 1.43,
    this.color,
  });

  /// 0 right, 1 down, 3 up.
  final int quarterTurns;
  final double size;
  final double stroke;

  /// [MoveraTokens.chevronStrong] when not given.
  final Color? color;

  @override
  Widget build(BuildContext context) => RotatedBox(
    quarterTurns: quarterTurns,
    child: CustomPaint(
      size: Size.square(size),
      painter: _ChevronPainter(
        stroke,
        color ?? MoveraTokens.of(context).chevronStrong,
      ),
    ),
  );
}

class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.stroke, this.color);

  final double stroke;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.drawPath(
      Path()
        ..moveTo(9 * s, 5 * s)
        ..lineTo(16 * s, 12 * s)
        ..lineTo(9 * s, 19 * s),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronPainter old) =>
      old.stroke != stroke || old.color != color;
}

/// A button's face: blue, or white with a line for the second of two. It
/// only draws; the row or an InkWell around it takes the tap.
class HomeSheetButton extends StatelessWidget {
  const HomeSheetButton(
    this.label, {
    super.key,
    this.primary = true,
    this.wide = false,
  });

  final String label;
  final bool primary;

  /// The full-width button of a single reminder.
  final bool wide;

  static const double _sidePad = 12.4;
  static const TextStyle _small = TextStyle(
    fontSize: 13.7,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// The width a small button takes on one line.
  static double widthOf(BuildContext context, String label) =>
      textWidth(context, label, _small) + 2 * _sidePad + 1;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: wide ? 43 : 30),
      width: wide ? double.infinity : null,
      alignment: wide ? Alignment.center : null,
      padding: EdgeInsets.symmetric(
        horizontal: _sidePad,
        vertical: wide ? 10 : 6.8,
      ),
      decoration: BoxDecoration(
        color: primary
            ? MoveraTokens.of(context).brand
            : MoveraTokens.of(context).surfaceRaised,
        border: primary
            ? null
            : Border.all(color: MoveraTokens.of(context).whiteButtonLine),
        borderRadius: BorderRadius.circular(wide ? 24 : 15),
      ),
      child: KeepWordsText(
        label,
        textAlign: TextAlign.center,
        style: (wide ? _small.copyWith(fontSize: 15.6) : _small).copyWith(
          color: primary
              ? MoveraTokens.of(context).onBrand
              : MoveraTokens.of(context).text,
        ),
      ),
    );
  }
}

/// One message on the Home sheet: an icon, a name, one status
/// line in its level's colour, the long explanation in grey under it, and
/// a blue button (or [buttons], or an arrow) when there is something to do.
class HomeSheetRow extends StatelessWidget {
  const HomeSheetRow({
    super.key,
    required this.asset,
    required this.name,
    this.nameKey,
    this.status,
    this.statusKey,
    this.statusColor,
    this.detail,
    this.button,
    this.buttons = const [],
    this.trailing = const [],
    this.spoken,
    this.onTap,
  });

  final String asset;
  final String name;
  final Key? nameKey;
  final String? status;
  final Key? statusKey;

  /// [MoveraTokens.textSecond] when not given.
  final Color? statusColor;
  final String? detail;

  /// The label of the row's button; the whole row takes the tap.
  final String? button;

  /// Buttons that take their own tap (Accept / Decline), under the words.
  final List<Widget> buttons;
  final List<Widget> trailing;

  /// The full sentence for a screen reader, instead of the short words.
  final String? spoken;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KeepWordsText(
          name,
          textKey: nameKey,
          from: 1,
          style: HomeSheetLook.rowStyle(context),
        ),
        if (status case final status?)
          KeepWordsText(
            status,
            textKey: statusKey,
            from: 1,
            style: HomeSheetLook.statusStyle(context).copyWith(
              color: statusColor ?? MoveraTokens.of(context).textSecond,
            ),
          ),
        if (detail case final detail?)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: KeepWordsText(
              detail,
              from: 1,
              style: HomeSheetLook.statusStyle(context),
            ),
          ),
      ],
    );
    final said = spoken == null
        ? words
        : Semantics(
            label: spoken,
            child: ExcludeSemantics(child: words),
          );
    final label = button;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: status == null
              ? HomeSheetLook.shortRowHeight
              : HomeSheetLook.statusRowHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HomeSheetLook.pad,
            vertical: 7,
          ),
          child: Row(
            children: [
              HomeSheetIcon(asset),
              const SizedBox(width: HomeSheetLook.gap),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    // Beside the words where they keep at least half of
                    // the room, else under them.
                    final beside =
                        label != null &&
                        !isLargeText(context) &&
                        HomeSheetButton.widthOf(context, label) <=
                            box.maxWidth * 0.5;
                    return Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              said,
                              if (label != null && !beside)
                                Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: HomeSheetButton(label),
                                ),
                              if (buttons.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: buttons,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (label != null && beside) ...[
                          const SizedBox(width: 8),
                          HomeSheetButton(label),
                        ],
                      ],
                    );
                  },
                ),
              ),
              ...trailing,
            ],
          ),
        ),
      ),
    );
  }
}
