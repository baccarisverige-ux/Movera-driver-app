import 'package:flutter/material.dart';
import 'package:movera/core/pull_up_end.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// driver-support-2 (3, 4): one message. His own black on the right,
/// Movera's grey on the left with the sender above the words. Sizes:
/// d2.cjs px / 2.341.
class SupportBubble extends StatelessWidget {
  const SupportBubble({
    super.key,
    required this.text,
    required this.mine,
    this.sender,
    this.under,
    this.opening = false,
  });

  static const grey = Color(0xFFF1F2F7);

  final String text;
  final bool mine;

  /// Movera's own line, over the words of a message Movera started.
  final Widget? sender;

  /// The name and the time, under the bubble.
  final String? under;

  /// In a conversation that began on the writing page (its approved film):
  /// Movera's small corner is beside the car picture.
  final bool opening;

  @override
  Widget build(BuildContext context) {
    const round = Radius.circular(18.8);
    const small = Radius.circular(5.1);
    if (opening) return _opening(context);
    final side = mine ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    return Padding(
      padding: const EdgeInsets.only(top: 10.3),
      child: FractionallySizedBox(
        widthFactor: 0.82,
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: side,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: mine ? MoveraPageColors.ink : grey,
                borderRadius: BorderRadius.only(
                  topLeft: round,
                  topRight: round,
                  bottomLeft: mine ? round : small,
                  bottomRight: mine ? small : round,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14.5,
                  vertical: 10.2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (sender case final sender?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2.6),
                        child: DefaultTextStyle.merge(
                          style: MoveraPageText.style(
                            12,
                            color: MoveraPageColors.label,
                          ),
                          child: sender,
                        ),
                      ),
                    Text(
                      text,
                      style: MoveraPageText.style(
                        14.5,
                        line: 18.8,
                        color: mine ? Colors.white : MoveraPageColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (under case final under?)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4.6, 4, 0),
                child: Text(
                  under,
                  textAlign: mine ? TextAlign.end : TextAlign.start,
                  style: MoveraPageText.style(
                    12,
                    color: MoveraPageColors.label,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// driver-support-3.cjs, px / 3.
  Widget _opening(BuildContext context) {
    const round = Radius.circular(18);
    const small = Radius.circular(6);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 15.3),
        child: Column(
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14.7,
                vertical: 10.7,
              ),
              constraints: const BoxConstraints(maxWidth: 283),
              decoration: BoxDecoration(
                color: mine ? MoveraPageColors.ink : grey,
                borderRadius: BorderRadius.only(
                  topLeft: mine ? round : small,
                  topRight: round,
                  bottomLeft: round,
                  bottomRight: mine ? small : round,
                ),
              ),
              child: DefaultTextStyle.merge(
                textWidthBasis: TextWidthBasis.longestLine,
                child: KeepWordsText(
                  text,
                  style: MoveraPageText.style(
                    14.7,
                    line: 20.7,
                    color: mine ? Colors.white : MoveraPageColors.ink,
                  ),
                ),
              ),
            ),
            if (under case final under?)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4.6, 4, 0),
                child: Text(
                  under,
                  textAlign: mine ? TextAlign.end : TextAlign.start,
                  style: MoveraPageText.style(
                    12,
                    color: MoveraPageColors.label,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Anna has joined the conversation" (approved picture
/// admin-support-chat-5): the server's sentence, small and grey in the
/// middle, [name] darker where it stands in it.
class SupportJoinedLine extends StatelessWidget {
  const SupportJoinedLine({super.key, required this.text, this.name});

  final String text;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final name = this.name?.trim() ?? '';
    final at = name.isEmpty ? -1 : text.indexOf(name);
    final after = at + name.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 2),
      child: Text.rich(
        TextSpan(
          children: [
            if (at < 0)
              TextSpan(text: text)
            else ...[
              if (at > 0) TextSpan(text: text.substring(0, at)),
              TextSpan(
                text: name,
                style: const TextStyle(
                  color: MoveraPageColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (after < text.length) TextSpan(text: text.substring(after)),
            ],
          ],
        ),
        textAlign: TextAlign.center,
        style: MoveraPageText.style(12.8, color: MoveraPageColors.label),
      ),
    );
  }
}

/// The scrolling part of a Support page over its writing field. With large
/// text and the keyboard up on a small phone the field may be taller than
/// what is left: then it scrolls, its last line and the button in view.
class SupportPageBody extends StatelessWidget {
  const SupportPageBody({
    super.key,
    required this.above,
    required this.bottom,
    this.scroll,
  });

  /// A conversation opens at its newest message ([NewestMessageScroll]); a
  /// short one stands at the top of the page all the same.
  final ScrollController? scroll;
  final List<Widget> above;
  final Widget bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) => Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, room) => SingleChildScrollView(
              controller: scroll,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: room.maxHeight,
                  minWidth: room.maxWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(15.8, 18, 15.8, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: above,
                  ),
                ),
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: room.maxHeight),
          child: PullUpEndGate(
            // The bar with the buttons: it never moves.
            child: SingleChildScrollView(reverse: true, child: bottom),
          ),
        ),
      ],
    ),
  );
}

/// driver-support-2 (2, 3): the writing field and the round blue send
/// button, the same on the writing page and in the conversation.
class SupportComposer extends StatelessWidget {
  const SupportComposer({
    super.key,
    required this.controller,
    required this.fieldKey,
    required this.sendKey,
    required this.onSend,
    this.busy = false,
    this.maxLength = 5000,
    this.error,
    this.greyWhenEmpty = false,
  });

  final TextEditingController controller;
  final Key fieldKey;
  final Key sendKey;

  /// Null: nothing can be sent now.
  final VoidCallback? onSend;
  final bool busy;
  final int maxLength;
  final String? error;

  /// The button is grey until he has written something (driver-support-3).
  final bool greyWhenEmpty;

  static OutlineInputBorder _line(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(23),
    borderSide: BorderSide(color: color, width: 1.3),
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15.8, 8, 15.8, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: MoveraPageText.style(
                      14,
                      color: MoveraPageColors.red,
                    ),
                  ),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    key: fieldKey,
                    controller: controller,
                    maxLength: maxLength,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    cursorColor: MoveraPageColors.blue,
                    style: MoveraPageText.style(15),
                    decoration: InputDecoration(
                      // Its longest word stays whole with large text.
                      hint: KeepWordsText(
                        tr.supportReplyHint,
                        style: MoveraPageText.style(
                          15,
                          color: MoveraPageColors.second,
                        ),
                      ),
                      counterText: '',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 13.5,
                      ),
                      enabledBorder: _line(const Color(0xFFDCE0E8)),
                      focusedBorder: _line(MoveraPageColors.blue),
                      border: _line(const Color(0xFFDCE0E8)),
                    ),
                  ),
                ),
                const SizedBox(width: 9.4),
                ValueListenableBuilder(
                  valueListenable: controller,
                  builder: (context, words, _) {
                    final grey =
                        greyWhenEmpty && !busy && words.text.trim().isEmpty;
                    return IconButton(
                      key: sendKey,
                      tooltip: tr.supportReplySend,
                      onPressed: busy ? null : onSend,
                      style: IconButton.styleFrom(
                        backgroundColor: grey
                            ? SupportBubble.grey
                            : MoveraPageColors.blue,
                        disabledBackgroundColor: const Color(0xFFB9DDFF),
                        fixedSize: const Size.square(46.1),
                        minimumSize: const Size.square(46.1),
                        padding: EdgeInsets.zero,
                      ),
                      icon: busy
                          ? const SizedBox.square(
                              dimension: 19.6,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : CustomPaint(
                              size: const Size.square(19.6),
                              painter: _ArrowUp(
                                grey ? const Color(0xFF8A8F99) : Colors.white,
                              ),
                            ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// d2.cjs: M12 20V4.5M5 11.5l7-7 7 7, 2.2 wide, of 24.
class _ArrowUp extends CustomPainter {
  const _ArrowUp(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      Path()
        ..moveTo(12, 20)
        ..lineTo(12, 4.5)
        ..moveTo(5, 11.5)
        ..lineTo(12, 4.5)
        ..lineTo(19, 11.5),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArrowUp old) => old.color != color;
}
