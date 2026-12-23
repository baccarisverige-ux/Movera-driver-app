import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/widgets/large_text.dart';

/// The approved look of the open Home sheet (owner 2026-12-23, "Today"):
/// a white head, a light grey body, white cards without an outline and
/// two-tone icons on a grey circle. Every message on this sheet is a
/// [HomeSheetRow] in a [HomeSheetCard] ("any message come on this sheet
/// must be like this design").
abstract final class HomeSheetLook {
  static const Color ink = Color(0xFF1B1C20);
  static const Color text = Color(0xFF4A4D55);
  static const Color sub = Color(0xFF7A818C);
  static const Color status = Color(0xFF6B727D);
  static const Color body = Color(0xFFEFF0F5);
  static const Color chevron = Color(0xFF8A919C);
  static const Color handle = Color(0xFFC9CDD5);
  static const Color arrow = Color(0xFF33363D);
  static const Color blue = Color(0xFF058CFF);

  /// Beside the cards, and inside a card.
  static const double side = 16;
  static const double pad = 13;

  /// The three big rows of "Right now" and the smaller rows of a list.
  static const double circle = 46;
  static const double smallCircle = 36;
  static const double gap = 12;
  static const double textStart = pad + circle + gap;
  static const double smallTextStart = pad + smallCircle + gap;
  static const double rowHeight = 69;
  static const double smallRowHeight = 52;

  static const TextStyle rowStyle = TextStyle(
    color: ink,
    fontSize: 14.7,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );
  static const TextStyle valueStyle = TextStyle(
    color: sub,
    fontSize: 13.4,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const TextStyle nameStyle = TextStyle(
    color: ink,
    fontSize: 14,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );
  static const TextStyle statusStyle = TextStyle(
    color: status,
    fontSize: 11.8,
    height: 1.25,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
}

/// A white card on the sheet's grey body.
class HomeSheetCard extends StatelessWidget {
  const HomeSheetCard({super.key, required this.child});

  final Widget child;

  static final BorderRadius radius = BorderRadius.circular(14);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D283750),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// A row's picture on its grey circle.
class HomeSheetIcon extends StatelessWidget {
  const HomeSheetIcon({super.key, required this.child, this.small = false});

  HomeSheetIcon.asset(String asset, {super.key, this.small = false})
    : child = SvgPicture.asset(
        asset,
        width: small ? 22 : 30,
        height: small ? 22 : 30,
      );

  final Widget child;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final size = small ? HomeSheetLook.smallCircle : HomeSheetLook.circle;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: HomeSheetLook.body,
        shape: BoxShape.circle,
      ),
      child: child,
    );
  }
}

/// The thin line between two rows of a card, from the words on.
class HomeSheetLine extends StatelessWidget {
  const HomeSheetLine({super.key, this.small = false});

  final bool small;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: small ? HomeSheetLook.smallTextStart : HomeSheetLook.textStart,
      right: HomeSheetLook.pad,
    ),
    child: const SizedBox(
      height: 1,
      width: double.infinity,
      child: ColoredBox(color: HomeSheetLook.body),
    ),
  );
}

/// The small grey arrow at the end of a row.
class HomeSheetChevron extends StatelessWidget {
  const HomeSheetChevron(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) =>
      Icon(icon, size: 21, color: HomeSheetLook.chevron);
}

/// A button's face: blue, or grey for the second of two. It only draws;
/// the row or an InkWell around it takes the tap.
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

  static const double _sidePad = 12;
  static const TextStyle _small = TextStyle(
    fontSize: 12.2,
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
      constraints: BoxConstraints(minHeight: wide ? 47 : 29),
      width: wide ? double.infinity : null,
      alignment: wide ? Alignment.center : null,
      padding: EdgeInsets.symmetric(
        horizontal: _sidePad,
        vertical: wide ? 10 : 7,
      ),
      decoration: BoxDecoration(
        color: primary ? HomeSheetLook.blue : HomeSheetLook.body,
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

/// One message on the Home sheet: a round icon, a bold name, one status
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
          style: HomeSheetLook.nameStyle,
        ),
        if (status case final status?)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: KeepWordsText(
              status,
              textKey: statusKey,
              from: 1,
              style: HomeSheetLook.statusStyle.copyWith(color: statusColor),
            ),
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
        constraints: const BoxConstraints(
          minHeight: HomeSheetLook.smallRowHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HomeSheetLook.pad,
            vertical: 7,
          ),
          child: Row(
            children: [
              HomeSheetIcon.asset(asset, small: true),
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
