import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:movera/core/pull_up_end.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/widgets/large_text.dart';

import 'package:movera/widgets/movera_page.dart';

/// One message: his own light blue on the right, Movera's light grey on the
/// left, the [time] under it.
class SupportBubble extends StatelessWidget {
  const SupportBubble({
    super.key,
    required this.text,
    required this.mine,
    this.sender,
    this.time,
    this.sent = false,
    this.above = 11.3,
  });

  final String text;
  final bool mine;

  /// The room over it.
  final double above;

  /// Movera's own line, over the words of a message Movera started.
  final Widget? sender;
  final String? time;

  /// The server has it: two ticks.
  final bool sent;

  static BorderRadius corners({required bool mine, double round = 15.3}) {
    final big = Radius.circular(round);
    const small = Radius.circular(4.7);
    return BorderRadius.only(
      topLeft: big,
      topRight: big,
      bottomLeft: mine ? big : small,
      bottomRight: mine ? small : big,
    );
  }

  static TextStyle words(BuildContext context) => SupportLook.text(
    15.3,
    line: 22,
    spacing: -.2,
    color: SupportColours.of(context).ink,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: above),
    child: FractionallySizedBox(
      widthFactor: .876,
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: mine
                  ? SupportColours.of(context).mine
                  : SupportColours.of(context).bubble,
              borderRadius: corners(mine: mine),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 15.3,
                vertical: 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (sender case final sender?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2.6),
                      child: sender,
                    ),
                  DefaultTextStyle.merge(
                    textWidthBasis: TextWidthBasis.longestLine,
                    child: KeepWordsText(text, style: words(context)),
                  ),
                ],
              ),
            ),
          ),
          if (time case final time?) SupportTimeLine(time, sent: sent),
        ],
      ),
    ),
  );
}

/// Around the messages of every conversation.
const supportInset = EdgeInsets.fromLTRB(16, 18, 16, 14.7);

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
  /// short one stands at the bottom, over the field.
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
                  padding: supportInset,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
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

/// The writing field and the round send button in their white bar, the same
/// on the writing page and in the conversation.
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
    this.hint,
    this.sendName,
  });

  final TextEditingController controller;
  final Key fieldKey;
  final Key sendKey;

  /// Null: nothing can be sent now.
  final VoidCallback? onSend;
  final bool busy;
  final int maxLength;
  final String? error;
  final String? hint;
  final String? sendName;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: SupportColours.of(context).panel,
      boxShadow: SupportLook.footShadow,
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13.3, 13.3, 17.3, 8),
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
                    style: SupportLook.text(
                      14,
                      color: MoveraTokens.of(context).danger,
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
                    cursorColor: SupportColours.of(context).blue,
                    style: SupportLook.text(
                      15,
                      spacing: -.13,
                      color: SupportColours.of(context).ink,
                    ),
                    decoration: supportFieldLook(
                      context,
                      hint ?? tr.supportReplyHint,
                      height: 46.7,
                    ),
                  ),
                ),
                const SizedBox(width: 11.3),
                ValueListenableBuilder(
                  valueListenable: controller,
                  builder: (context, words, _) {
                    final empty = !busy && words.text.trim().isEmpty;
                    return IconButton(
                      key: sendKey,
                      tooltip: sendName ?? tr.supportReplySend,
                      onPressed: busy ? null : onSend,
                      style: IconButton.styleFrom(
                        backgroundColor: empty
                            ? SupportColours.of(context).sendOff
                            : SupportColours.of(context).send,
                        disabledBackgroundColor: SupportColours.of(
                          context,
                        ).sendOff,
                        fixedSize: const Size.square(46.7),
                        minimumSize: const Size.square(46.7),
                        padding: EdgeInsets.zero,
                      ),
                      icon: busy
                          ? SizedBox.square(
                              dimension: 19.6,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: SupportColours.of(context).blue,
                              ),
                            )
                          : CustomPaint(
                              size: const Size.square(20.7),
                              painter: _ArrowUp(
                                empty
                                    ? SupportColours.of(context).sendOffInk
                                    : SupportColours.of(context).blue,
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

/// A light grey pill without a line: the writing field and the comment.
InputDecoration supportFieldLook(
  BuildContext context,
  String hint, {
  required double height,
}) {
  final shape = OutlineInputBorder(
    borderRadius: BorderRadius.circular(height / 2),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    // Its longest word stays whole with large text.
    hint: KeepWordsText(
      hint,
      style: SupportLook.text(
        15,
        color: SupportColours.of(context).hint,
        spacing: -.13,
      ),
    ),
    counterText: '',
    isDense: true,
    filled: true,
    fillColor: SupportColours.of(context).field,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 18,
      vertical: (height - 18.5) / 2,
    ),
    enabledBorder: shape,
    focusedBorder: shape,
    border: shape,
  );
}

/// M12 20V4.5M5.5 11L12 4.5 18.5 11, 2.1 wide, of 24.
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
        ..moveTo(5.5, 11)
        ..lineTo(12, 4.5)
        ..lineTo(18.5, 11),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArrowUp old) => old.color != color;
}
