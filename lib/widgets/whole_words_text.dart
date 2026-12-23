import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Job 39: a title that never breaks inside a word ("Connectio / n lost").
///
/// Up to text size 1.5 it is exactly a [Text]. From 1.6, when the longest word
/// of [data] is wider than the room, the text size of this title alone goes
/// down just so far that the word fits whole; never below 1.5 unless even
/// that is too wide.
class WholeWordsText extends StatelessWidget {
  const WholeWordsText(this.data, {super.key, this.style, this.textAlign});

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// Text sizes up to this stay exactly as before.
  static const double untouchedUpTo = 1.5;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final scale = scaler.scale(100) / 100;
    if (scale <= untouchedUpTo) {
      return Text(data, style: style, textAlign: textAlign);
    }
    return LayoutBuilder(
      builder: (context, box) {
        final fitting = fittingScale(
          context,
          data,
          style: style,
          scale: scale,
          maxWidth: box.maxWidth,
        );
        return Text(
          data,
          style: style,
          textAlign: textAlign,
          textScaler: fitting == scale ? null : TextScaler.linear(fitting),
        );
      },
    );
  }

  /// The largest text size, at most [scale], at which every word of [data]
  /// fits in [maxWidth].
  static double fittingScale(
    BuildContext context,
    String data, {
    required TextStyle? style,
    required double scale,
    required double maxWidth,
  }) {
    if (!maxWidth.isFinite || maxWidth <= 0) return scale;
    final words = data.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    if (words.isEmpty) return scale;
    final effective = DefaultTextStyle.of(context).style.merge(style);
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    double widest(double s) {
      var most = 0.0;
      for (final word in words) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: effective),
          textDirection: direction,
          textScaler: TextScaler.linear(s),
          maxLines: 1,
        )..layout();
        most = math.max(most, painter.width);
        painter.dispose();
      }
      return most;
    }

    // A word that fits is left alone.
    if (widest(scale) <= maxWidth) return scale;
    // Width grows with the size: find the largest size that fits.
    var low = 1.0, high = scale;
    if (widest(untouchedUpTo) <= maxWidth) low = untouchedUpTo;
    for (var i = 0; i < 12; i++) {
      final mid = (low + high) / 2;
      if (widest(mid) <= maxWidth) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return low;
  }
}
