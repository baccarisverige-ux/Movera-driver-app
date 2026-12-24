import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';

/// [text] without one lonely word on its last line ([even]: with lines of
/// about the same length), as the pictures break it. It never takes a line
/// more than it needs, and its words stay whole.
class EvenText extends StatelessWidget {
  const EvenText(
    this.text, {
    super.key,
    this.textKey,
    required this.style,
    this.even = false,
    this.align = TextAlign.start,
  });

  final String text;

  /// The key of the [Text] itself (tests find it by its key).
  final Key? textKey;
  final TextStyle style;
  final bool even;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textAlign: align,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout(maxWidth: box.maxWidth);
      final lines = painter.computeLineMetrics().length;
      bool lonely() {
        final last = painter.getPositionForOffset(
          Offset(painter.width / 2, painter.height - 1),
        );
        final line = painter.getLineBoundary(last);
        return !text.substring(line.start, line.end).trim().contains(' ');
      }

      var width = box.maxWidth;
      if (lines > 1) {
        final least = math.max(painter.minIntrinsicWidth, width * .5);
        for (var w = width; w >= least && (even || lonely()); w -= 6) {
          painter.layout(maxWidth: w);
          if (painter.computeLineMetrics().length > lines) break;
          width = w;
        }
      }
      painter.dispose();
      return Align(
        heightFactor: 1,
        alignment: align == TextAlign.center
            ? Alignment.topCenter
            : AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: KeepWordsText(
            text,
            textKey: textKey,
            from: 0,
            style: style,
            textAlign: align,
          ),
        ),
      );
    },
  );
}
