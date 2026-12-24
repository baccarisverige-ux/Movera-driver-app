import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page.dart';

/// wsup2 (right): one message. His own in Movera blue on the right,
/// support's in grey on the left with the sender under it.
class SupportBubble extends StatelessWidget {
  const SupportBubble({
    super.key,
    required this.text,
    required this.mine,
    this.sender,
  });

  static const grey = Color(0xFFF1F2F7);

  final String text;
  final bool mine;

  /// Shown under a support message (the name line, or Movera's own).
  final Widget? sender;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: mine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        FractionallySizedBox(
          widthFactor: 0.82,
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: mine ? MoveraPageColors.blue : grey,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Text(
                  text,
                  style: MoveraPageText.style(
                    16,
                  ).copyWith(color: mine ? Colors.white : MoveraPageColors.ink),
                ),
              ),
            ),
          ),
        ),
        if (sender != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 3),
            child: DefaultTextStyle.merge(
              style: MoveraPageText.style(
                13,
              ).copyWith(color: MoveraPageColors.label),
              child: sender!,
            ),
          ),
      ],
    ),
  );
}

/// wsup2 (right): the grey reply field and the blue Send pill.
class SupportReplyBar extends StatelessWidget {
  const SupportReplyBar({
    super.key,
    required this.field,
    required this.send,
    this.error,
  });

  final Widget field;
  final Widget send;
  final String? error;

  @override
  Widget build(BuildContext context) => MoveraBottomBar(
    color: Colors.white,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              error!,
              style: MoveraPageText.style(
                14,
              ).copyWith(color: MoveraPageColors.red),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: field),
            const SizedBox(width: 6),
            send,
          ],
        ),
      ],
    ),
  );
}
