import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';

/// The label of a button inside a [HeightOrMore] (row L-BUTTON-HEIGHT-54):
/// below large text exactly `Text(data, ...)`; from [largeTextFrom] centred
/// on as many lines as it needs, its words whole, with a little air above
/// and below where the button has grown.
class ButtonLabel extends StatelessWidget {
  const ButtonLabel(this.data, {super.key, this.style});

  final String data;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => isLargeText(context)
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: KeepWordsText(data, textAlign: TextAlign.center, style: style),
        )
      : Text(data, style: style);
}

/// The label of a step button that must keep its height (the trip panel is
/// measured with it): below large text exactly `Text(data, ...)`; from
/// [largeTextFrom] one line that shrinks to fit and is never cut.
class OneLineLabel extends StatelessWidget {
  const OneLineLabel(this.data, {super.key, this.style});

  final String data;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => isLargeText(context)
      ? FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(data, maxLines: 1, style: style),
        )
      : Text(data, style: style);
}
