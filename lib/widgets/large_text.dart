import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Job 35 (owner 2026-12-22, every driver page at large text): the repairs
/// for large text start at this text size; at 1.0 to 1.5 every page stays
/// exactly as it was.
const double largeTextFrom = 1.6;

/// The phone's text size is [largeTextFrom] or more.
bool isLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(100) / 100 >= largeTextFrom - 1e-9;

/// A text kept on one line, ending in "…", below text 1.6 exactly as
/// before; from 1.6 the whole text, on as many lines as it needs (3A,
/// owner 2026-12-23: nothing cut at the largest text).
int? oneLineBelowLarge(BuildContext context) => isLargeText(context) ? null : 1;

/// The overflow that goes with [oneLineBelowLarge].
TextOverflow? dotsBelowLarge(BuildContext context) =>
    isLargeText(context) ? null : TextOverflow.ellipsis;

/// A fixed [height] below large text (exactly a `SizedBox`); from
/// [largeTextFrom] the least height, so a box grows with its words instead
/// of cutting them (row L-BUTTON-HEIGHT-54).
class HeightOrMore extends StatelessWidget {
  const HeightOrMore({
    super.key,
    required this.height,
    this.width,
    this.from = largeTextFrom,
    required this.child,
  });

  final double height;
  final double? width;

  /// The text size from which the height grows ([largeTextFrom] unless a
  /// box is cut earlier).
  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(100) / 100 < from - 1e-9) {
      return SizedBox(width: width, height: height, child: child);
    }
    return SizedBox(
      width: width,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: child,
      ),
    );
  }
}

/// A [Text] whose words stay whole: from [largeTextFrom], when its longest
/// word is wider than the room it has, its text size is held at the largest
/// size where that word fits, instead of breaking the word inside. Only a
/// word that does not fit at 1.0 either ("Favoritområden" as a title in a
/// wide font) gets smaller than 1.0, and never below 0.6. Below large text
/// it is exactly `Text(data, ...)`.
class KeepWordsText extends StatelessWidget {
  const KeepWordsText(
    this.data, {
    super.key,
    this.textKey,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.from = largeTextFrom,
  }) : span = null,
       widestStyle = null;

  /// The same for a text with styled parts (links); [widestStyle] is the
  /// widest of those styles, so a bold word is measured as it is drawn.
  const KeepWordsText.rich(
    InlineSpan this.span, {
    super.key,
    this.textKey,
    this.style,
    this.widestStyle,
    this.textAlign,
    this.from = largeTextFrom,
  }) : data = '',
       maxLines = null,
       overflow = null;

  final String data;
  final InlineSpan? span;
  final TextStyle? widestStyle;

  /// The key of the [Text] itself (tests find it by its key).
  final Key? textKey;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// The text size from which words are held ([largeTextFrom] unless one
  /// breaks earlier).
  final double from;

  @override
  Widget build(BuildContext context) {
    final span = this.span;
    final text = span != null
        ? Text.rich(span, key: textKey, style: style, textAlign: textAlign)
        : Text(
            data,
            key: textKey,
            style: style,
            textAlign: textAlign,
            maxLines: maxLines,
            overflow: overflow,
          );
    if (MediaQuery.textScalerOf(context).scale(100) / 100 < from - 1e-9) {
      return text;
    }
    return _HoldWords(
      scaler: MediaQuery.textScalerOf(context),
      widestStyle: widestStyle,
      child: text,
    );
  }
}

/// Holds the text size of the [Text] below it during layout (no
/// LayoutBuilder: a parent may ask its intrinsic size, which a
/// LayoutBuilder cannot answer).
class _HoldWords extends SingleChildRenderObjectWidget {
  const _HoldWords({
    required this.scaler,
    this.widestStyle,
    required super.child,
  });

  final TextScaler scaler;
  final TextStyle? widestStyle;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHoldWords(scaler, widestStyle);

  @override
  void updateRenderObject(BuildContext context, _RenderHoldWords renderObject) {
    renderObject
      ..scaler = scaler
      ..widestStyle = widestStyle;
  }
}

class _RenderHoldWords extends RenderProxyBox {
  static const _smallest = 0.6;

  _RenderHoldWords(this._scaler, this._widestStyle);

  TextStyle? _widestStyle;
  set widestStyle(TextStyle? value) {
    if (value == _widestStyle) return;
    _widestStyle = value;
    markNeedsLayout();
  }

  TextScaler _scaler;
  set scaler(TextScaler value) {
    if (value == _scaler) return;
    _scaler = value;
    markNeedsLayout();
  }

  RenderParagraph? get _paragraph {
    final child = this.child;
    return child is RenderParagraph ? child : null;
  }

  /// The phone's text size, or the size held so the longest word fits
  /// [width].
  TextScaler _for(RenderParagraph p, double width) {
    final style = p.text.style?.merge(_widestStyle) ?? _widestStyle;
    final words = p.text
        .toPlainText()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    double widest(TextScaler scaler) {
      var most = 0.0;
      for (final word in words) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: p.textDirection,
          textScaler: scaler,
          locale: p.locale,
          maxLines: 1,
        )..layout();
        most = math.max(most, painter.width);
        painter.dispose();
      }
      return most;
    }

    if (!width.isFinite || width <= 0 || words.isEmpty) return _scaler;
    var wide = widest(_scaler);
    if (wide <= width) return _scaler;
    final fontSize = style?.fontSize ?? 14;
    var factor = _scaler.scale(fontSize) / fontSize;
    var held = _scaler;
    for (var i = 0; i < 8 && wide > width && factor > _smallest; i++) {
      factor = math.max(_smallest, factor * (width / wide) * 0.99);
      held = _scaler.clamp(maxScaleFactor: factor);
      wide = widest(held);
    }
    return held;
  }

  @override
  void performLayout() {
    final p = _paragraph;
    if (p != null) {
      final want = _for(p, constraints.maxWidth);
      if (p.textScaler != want) {
        invokeLayoutCallback<BoxConstraints>((_) => p.textScaler = want);
      }
    }
    super.performLayout();
  }

  double _heightAt(double width, double Function(double) fallback) {
    final p = _paragraph;
    if (p == null || !width.isFinite) return fallback(width);
    final painter = TextPainter(
      text: p.text,
      textAlign: p.textAlign,
      textDirection: p.textDirection,
      textScaler: _for(p, width),
      maxLines: p.maxLines,
      ellipsis: p.overflow == TextOverflow.ellipsis ? '\u2026' : null,
      locale: p.locale,
      strutStyle: p.strutStyle,
      textWidthBasis: p.textWidthBasis,
      textHeightBehavior: p.textHeightBehavior,
    )..layout(maxWidth: width);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _heightAt(width, super.computeMinIntrinsicHeight);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _heightAt(width, super.computeMaxIntrinsicHeight);
}

/// The text size at which the longest word of [data] just fits [width],
/// or null when it fits at today's size (or the room has no limit).
double? keepWordsScale(
  BuildContext context,
  String data,
  TextStyle? style,
  double width,
) {
  if (!width.isFinite || width <= 0) return null;
  final base = DefaultTextStyle.of(context).style.merge(style);
  final fontSize = base.fontSize ?? 14;
  final now = MediaQuery.textScalerOf(context).scale(fontSize) / fontSize;
  final words = data.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
  // The widest word, measured at [scale] itself (glyphs do not grow
  // exactly with the size).
  double widest(double scale) {
    var most = 0.0;
    for (final word in words) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: base),
        textDirection: direction,
        textScaler: TextScaler.linear(scale),
        maxLines: 1,
      )..layout();
      most = math.max(most, painter.width);
      painter.dispose();
    }
    return most;
  }

  var wide = widest(now);
  if (wide == 0 || wide <= width) return null;
  var scale = now;
  for (var i = 0; i < 8 && wide > width && scale > 1.0; i++) {
    scale = math.max(1.0, scale * (width / wide) * 0.99);
    wide = widest(scale);
  }
  return scale;
}

/// The width [text] takes on one line in [style] at the phone's text size.
double textWidth(BuildContext context, String text, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// A label with something at its end (a count, a status). Below large text
/// it is exactly [beside]. From [largeTextFrom], when a word of [label] does
/// not fit in the room beside the end ([besideWidth] of the width is taken
/// by the rest of the line), the label takes its own line and [under] comes
/// on the next one (row L-DETAILS-LABEL-BREAKS): the label never breaks
/// inside a word.
class LabelBesideOrUnder extends StatelessWidget {
  const LabelBesideOrUnder({
    super.key,
    required this.beside,
    required this.label,
    this.labelStyle,
    this.labelKey,
    required this.besideWidth,
    required this.under,
  });

  final Widget beside;
  final String label;
  final TextStyle? labelStyle;
  final Key? labelKey;
  final double besideWidth;
  final Widget under;

  @override
  Widget build(BuildContext context) {
    if (!isLargeText(context)) return beside;
    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth - besideWidth;
        if (keepWordsScale(context, label, labelStyle, room) == null &&
            room > 0) {
          return beside;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            KeepWordsText(label, textKey: labelKey, style: labelStyle),
            const SizedBox(height: 4),
            under,
          ],
        );
      },
    );
  }
}

/// [KeepWordsText] from [largeTextFrom], a plain [Text] below it: for pages
/// whose widget tree must stay exactly the same at normal text sizes.
Widget keepWordsText(
  BuildContext context,
  String data, {
  TextStyle? style,
  TextAlign? textAlign,
}) => isLargeText(context)
    ? KeepWordsText(data, style: style, textAlign: textAlign)
    : Text(data, style: style, textAlign: textAlign);

/// A row of a label and its value ("Accepted offers  94%"): below large text
/// exactly `Row([...lead, Expanded(label), ...value])`; from [largeTextFrom]
/// the value stands under the label, so the label's words have the width.
class LabelValueRow extends StatelessWidget {
  const LabelValueRow({
    super.key,
    this.lead = const [],
    required this.label,
    required this.value,
  });

  final List<Widget> lead;
  final Widget label;
  final List<Widget> value;

  @override
  Widget build(BuildContext context) {
    final head = [...lead, Expanded(child: label)];
    if (!isLargeText(context)) return Row(children: [...head, ...value]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: head),
        Row(children: value),
      ],
    );
  }
}

/// The driver's text size, but 2 x at most: for a word in a bar that keeps
/// its height (Home's "Today").
TextScaler textUpTo2(BuildContext context) =>
    MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2);
