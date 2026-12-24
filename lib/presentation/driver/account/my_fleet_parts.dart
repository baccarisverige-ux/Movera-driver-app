import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// Driver new design (P3, wfle1.png): the parts of My fleet that the shared
/// parts do not have (asked of 3B in the report). Sizes of wfle.cjs / 3.069.
abstract final class FleetLook {
  /// Above the first band, between bands, around a section line.
  static const double top = 22.81;
  static const double bandGap = 31.28;
  static const double aboveSection = 11.73;
  static const double underSection = 5.87;

  /// .co b / span / i.
  static TextStyle get title => MoveraPageText.style(
    16.94,
    weight: FontWeight.w600,
    line: 22.16,
    spacing: -0.16,
  );
  static TextStyle get name =>
      MoveraPageText.style(15.64, weight: FontWeight.w500, line: 22.16);
  static TextStyle get line =>
      MoveraPageText.style(13.36, color: MoveraPageColors.second, line: 18.25);
  static TextStyle action(Color color) =>
      MoveraPageText.style(14.01, weight: FontWeight.w500, color: color);

  /// .sc2: the grey words above a band.
  static TextStyle get section => MoveraPageText.style(
    14.01,
    weight: FontWeight.w500,
    color: MoveraPageColors.label,
  );
}

/// wfle1.png .sc2.sr: the section's name left, its count right. Job 35:
/// from text 1.6 the count goes under a name that does not fit beside it.
class FleetSection extends StatelessWidget {
  const FleetSection(this.title, this.count, {super.key});

  final String title;
  final String count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      15.64,
      FleetLook.aboveSection,
      15.64,
      FleetLook.underSection,
    ),
    child: LabelBesideOrUnder(
      label: title,
      labelStyle: FleetLook.section,
      besideWidth: textWidth(context, count, FleetLook.section),
      under: KeepWordsText(count, style: FleetLook.section),
      beside: Row(
        children: [
          Expanded(child: KeepWordsText(title, style: FleetLook.section)),
          Text(count, style: FleetLook.section),
        ],
      ),
    ),
  );
}

/// wfle1.png .co: a block of a band, words left (a grey label above, the
/// bold line, grey lines under) and [trailing] right.
class FleetInfo extends StatelessWidget {
  const FleetInfo({
    super.key,
    this.label,
    required this.title,
    this.titleWidget,
    this.titleStyle,
    this.lines = const [],
    this.leading,
    this.trailing,
    this.topPadding = 12.38,
  });

  final String? label;
  final String title;

  /// In place of the bold [title] (the selectable fleet code).
  final Widget? titleWidget;
  final TextStyle? titleStyle;
  final List<Widget> lines;
  final Widget? leading;
  final Widget? trailing;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    // Job 35: from text 1.6 the right part goes under the words.
    final under = trailing != null && isLargeText(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(15.64, topPadding, 15.64, 12.38),
      child: Row(
        children: [
          ?leading,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label != null) KeepWordsText(label!, style: FleetLook.line),
                titleWidget ??
                    KeepWordsText(title, style: titleStyle ?? FleetLook.title),
                ...lines,
                if (under) trailing!,
              ],
            ),
          ),
          if (trailing != null && !under) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// wfle1.png: a grey line under the bold one.
class FleetLine extends StatelessWidget {
  const FleetLine(this.text, {super.key, this.textKey, this.color});

  final String text;
  final Key? textKey;
  final Color? color;

  @override
  Widget build(BuildContext context) => KeepWordsText(
    text,
    textKey: textKey,
    style: color == null
        ? FleetLook.line
        : FleetLook.line.copyWith(color: color),
  );
}

/// wfle1.png: "Copy", "Share", "Remove": coloured words that are a button,
/// with a 44 pt touch area.
class FleetTextAction extends StatelessWidget {
  const FleetTextAction({
    super.key,
    required this.label,
    required this.onTap,
    this.color = MoveraPageColors.blueText,
  });

  final String label;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        child: Center(
          widthFactor: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: KeepWordsText(
              label,
              style: FleetLook.action(
                onTap == null ? MoveraPageColors.off : color,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// wfle1.png .off: the grey dot before an offline driver; green online.
class FleetDot extends StatelessWidget {
  const FleetDot({super.key, required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) => Container(
    width: 6.52,
    height: 6.52,
    margin: const EdgeInsets.only(right: 8.47),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: online ? MoveraPageColors.green : const Color(0xFFB9BDC6),
    ),
  );
}
