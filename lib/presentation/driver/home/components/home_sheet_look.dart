import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/widgets/large_text.dart';

/// The approved look of the open Home sheet (owner 2026-12-24, "Today",
/// whome5.png and whome4.png): a white head, a light grey body, full-width
/// white bands, solid grey icons. Every message on this sheet is a
/// [HomeSheetRow] in a [HomeSheetBand] ("any message come on this sheet
/// must be like this design").
abstract final class HomeSheetLook {
  static const Color ink = Color(0xFF1B1C20);
  static const Color text = Color(0xFF54575E);
  static const Color section = Color(0xFF5B5F68);
  static const Color sub = Color(0xFF7A818C);
  static const Color status = Color(0xFF777C86);
  static const Color body = Color(0xFFF1F2F7);
  static const Color headLine = Color(0xFFE3E5EA);
  static const Color line = Color(0xFFE4E6EB);
  static const Color chevron = Color(0xFF8A919C);
  static const Color handle = Color(0xFFC9CDD5);
  static const Color blue = Color(0xFF058CFF);
  static const Color red = Color(0xFFC2352A);
  static const Color amber = Color(0xFFB0700B);

  /// From the screen's edges, the icon, and from it to the words.
  static const double pad = 15.6;
  static const double icon = 27.4;
  static const double gap = 15;
  static const double textStart = pad + icon + gap;

  /// The rows of "Right now", of a list with a second line, and without.
  static const double rowHeight = 58.6;
  static const double statusRowHeight = 56;
  static const double shortRowHeight = 49;

  static const TextStyle rowStyle = TextStyle(
    color: ink,
    fontSize: 15.6,
    height: 1.29,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.2,
  );
  static const TextStyle valueStyle = TextStyle(
    color: sub,
    fontSize: 13.7,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const TextStyle statusStyle = TextStyle(
    color: status,
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );
  static const TextStyle sectionStyle = TextStyle(
    color: section,
    fontSize: 14,
    height: 1.21,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.13,
  );
}

/// A full-width white band on the sheet's grey body.
class HomeSheetBand extends StatelessWidget {
  const HomeSheetBand({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: const Border.symmetric(
      horizontal: BorderSide(color: HomeSheetLook.line),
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
            style: HomeSheetLook.sectionStyle,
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
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(
      left: HomeSheetLook.textStart,
      right: HomeSheetLook.pad,
    ),
    child: SizedBox(
      height: 1,
      width: double.infinity,
      child: ColoredBox(color: HomeSheetLook.line),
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
    this.color = HomeSheetLook.chevron,
  });

  /// 0 right, 1 down, 3 up.
  final int quarterTurns;
  final double size;
  final double stroke;
  final Color color;

  @override
  Widget build(BuildContext context) => RotatedBox(
    quarterTurns: quarterTurns,
    child: CustomPaint(
      size: Size.square(size),
      painter: _ChevronPainter(stroke, color),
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
        color: primary ? HomeSheetLook.blue : Colors.white,
        border: primary ? null : Border.all(color: const Color(0xFFDDE0E7)),
        borderRadius: BorderRadius.circular(wide ? 24 : 15),
      ),
      child: KeepWordsText(
        label,
        textAlign: TextAlign.center,
        style: (wide ? _small.copyWith(fontSize: 15.6) : _small).copyWith(
          color: primary ? Colors.white : HomeSheetLook.ink,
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
    this.statusColor = HomeSheetLook.status,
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
  final Color statusColor;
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
          style: HomeSheetLook.rowStyle,
        ),
        if (status case final status?)
          KeepWordsText(
            status,
            textKey: statusKey,
            from: 1,
            style: HomeSheetLook.statusStyle.copyWith(color: statusColor),
          ),
        if (detail case final detail?)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: KeepWordsText(
              detail,
              from: 1,
              style: HomeSheetLook.statusStyle,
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
