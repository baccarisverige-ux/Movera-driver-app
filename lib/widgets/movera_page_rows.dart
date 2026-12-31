import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_controls.dart';
import 'package:movera/widgets/movera_page_icons.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// Where the lines between the rows of a [MoveraBand] begin.
enum MoveraSeparator {
  /// At the text of rows with an icon.
  icon(58.65, 15.64),

  /// At the text of rows without an icon.
  text(15.64, 15.64),

  /// From edge to edge (fields).
  full(0, 0),

  none(0, 0);

  const MoveraSeparator(this.left, this.right);
  final double left;
  final double right;
}

/// A full-width white band with a line above and below. Between its
/// children it draws the separators; a child that shows nothing (height 0)
/// gets none.
class MoveraBand extends StatelessWidget {
  const MoveraBand({
    super.key,
    required this.children,
    this.separator = MoveraSeparator.icon,
    this.bottomLine = true,
  });

  final List<Widget> children;
  final MoveraSeparator separator;

  /// False in a bottom sheet, where the band is the last thing.
  final bool bottomLine;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    final line = BorderSide(color: k.bandLine, width: .98);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(top: line, bottom: bottomLine ? line : BorderSide.none),
      ),
      child: Material(
        color: k.surfaceRaised,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed)
              if (i == 0 || separator == MoveraSeparator.none)
                child
              else
                _LineAbove(separator: separator, child: child),
          ],
        ),
      ),
    );
  }
}

class _LineAbove extends SingleChildRenderObjectWidget {
  const _LineAbove({required this.separator, required super.child});

  final MoveraSeparator separator;

  /// Full lines are the band's line colour, the others the separator's.
  Color _colour(BuildContext context) {
    final k = MoveraTokens.of(context);
    return separator == MoveraSeparator.full ? k.bandLine : k.line;
  }

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLineAbove(separator, _colour(context));

  @override
  void updateRenderObject(BuildContext context, _RenderLineAbove line) => line
    ..separator = separator
    ..colour = _colour(context);
}

class _RenderLineAbove extends RenderProxyBox {
  _RenderLineAbove(this._separator, this._colour);

  MoveraSeparator _separator;
  set separator(MoveraSeparator value) {
    if (value == _separator) return;
    _separator = value;
    markNeedsPaint();
  }

  Color _colour;
  set colour(Color value) {
    if (value == _colour) return;
    _colour = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (size.height < 1) return;
    context.canvas.drawRect(
      Rect.fromLTRB(
        offset.dx + _separator.left,
        offset.dy,
        offset.dx + size.width - _separator.right,
        offset.dy + .98,
      ),
      Paint()..color = _colour,
    );
  }
}

/// The colour of a row: normal, blue (an action: "Add contact"), red
/// (112, "Delete") or off (shown but not to be used now).
enum MoveraTone {
  normal,
  blue,
  red,
  off;

  /// The words' colour in the theme's [k].
  Color text(MoveraTokens k) => switch (this) {
    normal => k.text,
    blue => k.brandText,
    red => k.danger,
    off => k.textMuted,
  };

  /// The icon's colour in the theme's [k].
  Color icon(MoveraTokens k) => switch (this) {
    normal => k.icon,
    blue => k.brandText,
    red => k.danger,
    off => k.chevron,
  };
}

/// A row of a [MoveraBand]: icon, text, second line, value, and at the end
/// a chevron (when [onTap] is set and [chevron] is not false) or [trailing].
class MoveraRow extends StatelessWidget {
  const MoveraRow({
    super.key,
    required this.title,
    this.titleKey,
    this.icon,
    this.leading,
    this.subtitle,
    this.subtitleWidget,
    this.value,
    this.trailing,
    this.chevron,
    this.onTap,
    this.onLongPress,
    this.tone = MoveraTone.normal,
    this.selected,
  }) : thin = false;

  /// The row of the white pages (main menu, Support, Profile): thin icon,
  /// dark chevron. Give the band [MoveraThinList] around it.
  const MoveraRow.thin({
    super.key,
    required this.title,
    this.titleKey,
    this.icon,
    this.leading,
    this.subtitle,
    this.subtitleWidget,
    this.value,
    this.trailing,
    this.chevron,
    this.onTap,
    this.onLongPress,
    this.tone = MoveraTone.normal,
  }) : thin = true,
       selected = null;

  final String title;
  final Key? titleKey;
  final MoveraIcon? icon;

  /// In place of [icon]: initials, a picture, a logo.
  final Widget? leading;
  final String? subtitle;

  /// In place of [subtitle] (a coloured status word in the line).
  final Widget? subtitleWidget;

  /// The grey words at the end ("EN · English").
  final String? value;
  final Widget? trailing;
  final bool? chevron;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final MoveraTone tone;
  final bool thin;

  /// Set for a row that can be chosen ([MoveraCheckRow]).
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final k = MoveraTokens.of(context);
    final second =
        subtitleWidget ??
        (subtitle == null
            ? null
            : KeepWordsText(
                subtitle!,
                style: thin
                    ? MoveraPageText.second.copyWith(
                        fontSize: 13.7,
                        height: 20.2 / 13.7,
                        color: k.textSecond,
                      )
                    : MoveraPageText.second.copyWith(color: k.textSecond),
              ));
    final valueText = value == null
        ? null
        : KeepWordsText(
            value!,
            style: MoveraPageText.value.copyWith(color: k.textSecond),
          );
    final hasChevron = chevron ?? (onTap != null && trailing == null);
    final lead =
        leading ??
        (icon == null
            ? null
            : MoveraPageIcon(
                icon!,
                thin: thin,
                size: thin ? 24.1 : 27.4,
                color: thin && tone == MoveraTone.normal
                    ? k.thinIcon
                    : tone.icon(k),
              ));
    final minHeight = thin
        ? (second == null ? 61.6 : 73.6)
        : (second == null ? 58.65 : 66.5);
    var vertical = thin ? 8.0 : (second == null ? 10.0 : 13.0);
    // The padding is the words': a 44 pt control at the end (a switch's
    // touch area) only needs the row's height (wsnd1), and a row with long
    // words keeps the picture's padding round them (wacc1). A slider under
    // the words lets the padding give way (wsnd1).
    if (subtitleWidget != null) vertical = math.min(vertical, 9);
    final body = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15.64),
        child: Row(
          children: [
            if (lead != null) ...[lead, const SizedBox(width: 15)],
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: vertical),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KeepWordsText(
                      title,
                      textKey: titleKey,
                      style: MoveraPageText.row.copyWith(color: tone.text(k)),
                    ),
                    ?second,
                    // From text 1.6 the value stands under the words.
                    if (valueText != null && large)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: valueText,
                      ),
                  ],
                ),
              ),
            ),
            if (valueText != null && !large)
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .5,
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: 12,
                      right: hasChevron || trailing != null ? 0 : 2.6,
                    ),
                    child: valueText,
                  ),
                ),
              ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            if (hasChevron) ...[
              const SizedBox(width: 9),
              MoveraStrokeIcon.chevron(color: thin ? k.text : k.chevron),
            ],
          ],
        ),
      ),
    );
    if (onTap == null && onLongPress == null && selected == null) return body;
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      selected: selected,
      child: InkWell(onTap: onTap, onLongPress: onLongPress, child: body),
    );
  }
}

/// A row to choose: the chosen one has the blue tick.
class MoveraCheckRow extends StatelessWidget {
  const MoveraCheckRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final MoveraIcon? icon;
  final Widget? leading;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MoveraRow(
    title: title,
    subtitle: subtitle,
    icon: icon,
    leading: leading,
    selected: selected,
    onTap: onTap,
    chevron: false,
    trailing: SizedBox(
      width: 20.9,
      child: selected ? MoveraStrokeIcon.check() : null,
    ),
  );
}

/// A row with a switch. [onChanged] null = the switch is shown pale and does
/// nothing. The switch carries the title for a screen reader.
class MoveraSwitchRow extends StatelessWidget {
  const MoveraSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    required this.value,
    required this.onChanged,
    this.switchKey,
  });

  final String title;
  final String? subtitle;
  final MoveraIcon? icon;
  final Widget? leading;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Key? switchKey;

  @override
  Widget build(BuildContext context) => MoveraRow(
    title: title,
    subtitle: subtitle,
    icon: icon,
    leading: leading,
    trailing: MoveraSwitch(
      key: switchKey,
      label: title,
      value: value,
      onChanged: onChanged,
    ),
  );
}

/// A label and its value on one line ("Next payout   28 December"); from
/// text 1.6 the value stands under the label.
class MoveraValueRow extends StatelessWidget {
  const MoveraValueRow({
    super.key,
    required this.label,
    this.value,
    this.valueWidget,
    this.second,
    this.strong = true,
    this.valueColor,
    this.valueKey,
    this.secondKey,
  });

  final String label;
  final String? value;

  /// In place of [value]: a pill button, a status word.
  final Widget? valueWidget;

  /// A small grey line under the label.
  final String? second;
  final bool strong;

  /// The main text colour ([MoveraTokens.text]) when not given.
  final Color? valueColor;
  final Key? valueKey;

  /// The [second] line's own key (a test reads it alone).
  final Key? secondKey;

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final k = MoveraTokens.of(context);
    final end =
        valueWidget ??
        KeepWordsText(
          value ?? '',
          textKey: valueKey,
          textAlign: large ? TextAlign.start : TextAlign.end,
          style: MoveraPageText.style(
            15,
            line: 19.6,
            weight: strong ? FontWeight.w600 : FontWeight.w400,
            color: valueColor ?? k.text,
          ),
        );
    final start = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        KeepWordsText(
          label,
          style: MoveraPageText.style(15, line: 19.6, color: k.textSoft),
        ),
        if (second != null)
          KeepWordsText(
            second!,
            textKey: secondKey,
            style: MoveraPageText.second.copyWith(color: k.textSecond),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 9.8),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [start, const SizedBox(height: 2), end],
            )
          : Row(
              children: [
                Expanded(child: start),
                const SizedBox(width: 12),
                Flexible(flex: 0, child: end),
              ],
            ),
    );
  }
}

/// A status word in the text: green, amber, red or grey.
enum MoveraStatus {
  good,
  waiting,
  bad,
  neutral;

  /// The word's colour in the theme's [k].
  Color color(MoveraTokens k) => switch (this) {
    good => k.success,
    waiting => k.warning,
    bad => k.danger,
    neutral => k.label,
  };
}

class MoveraStatusText extends StatelessWidget {
  const MoveraStatusText(this.text, this.status, {super.key, this.textKey});

  final String text;
  final MoveraStatus status;
  final Key? textKey;

  @override
  Widget build(BuildContext context) => KeepWordsText(
    text,
    textKey: textKey,
    style: MoveraPageText.style(
      13.7,
      weight: FontWeight.w500,
      color: status.color(MoveraTokens.of(context)),
    ),
  );
}

/// The list of the white pages: rows with a line under each but the last,
/// from 16 pt to 16 pt; no band around it.
class MoveraThinList extends StatelessWidget {
  const MoveraThinList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: MoveraTokens.of(context).surfaceRaised,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed)
          i == 0
              ? child
              : _LineAbove(separator: MoveraSeparator.text, child: child),
      ],
    ),
  );
}
