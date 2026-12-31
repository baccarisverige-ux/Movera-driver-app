import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/common/chat/calls_on_gate.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/movera_support_colours.dart';

/// The message screen with the rider as in the approved picture wmsg1, in
/// the style of the Support conversation (blue and the pages' grey).

/// The call button of the header: the ride sheet's phone in a grey circle.
class ChatCallButton extends StatelessWidget {
  const ChatCallButton({super.key, required this.tripId, required this.onCall});

  final String? tripId;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) => CallsOnGate(
    tripId: tripId,
    child: Padding(
      padding: const EdgeInsets.only(right: 4.6),
      child: IconButton(
        tooltip: tr.callRider,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        padding: EdgeInsets.zero,
        onPressed: () {
          if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
            return;
          }
          onCall();
        },
        icon: Container(
          width: 35.2,
          height: 35.2,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: RideSheet.grey,
            shape: BoxShape.circle,
          ),
          child: RideSheet.picture(RideSheet.call, 18.9),
        ),
      ),
    ),
  );
}

/// The driver's own message: on the right, in Movera blue, with no avatar
/// (driver-u55). The rider's messages sit on the left ([RiderMessage]).
class SenderMessage extends StatelessWidget {
  const SenderMessage({super.key, required this.text, this.label, this.onTap});

  final String text;

  /// Under the bubble: when it was sent, or where it is. The demo's "not
  /// sent" when not given.
  final String? label;

  /// Set when the message was not sent: a tap sends it again.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Message(
    mine: true,
    bubble: Semantics(
      button: onTap != null,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: _Bubble(
          key: const ValueKey<String>('chat-own-message'),
          text: text,
          mine: true,
        ),
      ),
    ),
    under: GestureDetector(
      onTap: onTap,
      excludeFromSemantics: true,
      child: _under(
        label ?? tr.chatLocalNotSent,
        onTap == null
            ? MoveraTokens.of(context).textSecond
            : MoveraTokens.of(context).danger,
        align: TextAlign.end,
      ),
    ),
  );
}

/// The rider's (or support's) message: on the left, in grey, with the time
/// and the translate link under it.
class RiderMessage extends StatelessWidget {
  const RiderMessage({
    super.key,
    required this.text,
    required this.label,
    this.sender,
    this.footer,
  });

  /// Beside the time: the translate link (§78).
  final Widget? footer;

  /// Over the bubble: "Movera" for a support message, so it never looks
  /// like the rider's (G9 live 2026-11-02). None for the rider.
  final String? sender;

  final String text;
  final String label;

  @override
  Widget build(BuildContext context) => _Message(
    mine: false,
    above: sender,
    bubble: _Bubble(
      key: const ValueKey<String>('chat-rider-message'),
      text: text,
      mine: false,
    ),
    under: Wrap(
      children: [
        _under(label, MoveraTokens.of(context).textSecond),
        if (footer case final link?) ...[
          // At large text the link has a line of its own: no dot there.
          if (isLargeText(context))
            const SizedBox(width: 8)
          else
            ExcludeSemantics(
              child: _under('  ·  ', MoveraTokens.of(context).textSecond),
            ),
          link,
        ],
      ],
    ),
  );
}

/// A line under a bubble starts 4.6 below it and the next message 17 below
/// the line; that room belongs to the line, so to the touch of its link.
const chatLineRoom = EdgeInsets.only(top: 4.6, bottom: 17);

Widget _under(String text, Color color, {TextAlign align = TextAlign.start}) =>
    Padding(
      padding: chatLineRoom,
      child: KeepWordsText(
        text,
        textAlign: align,
        style: MoveraPageText.style(12.05, color: color, line: 14.6),
      ),
    );

class _Message extends StatelessWidget {
  const _Message({
    required this.mine,
    required this.bubble,
    required this.under,
    this.above,
  });

  final bool mine;
  final Widget bubble, under;
  final String? above;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: mine
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    children: [
      if (above case final name?)
        Padding(
          padding: const EdgeInsets.only(left: 19.5, right: 15.6, bottom: 4),
          child: Text(
            name,
            key: const ValueKey<String>('chat-support-sender'),
            style: MoveraPageText.style(
              12.4,
              weight: FontWeight.w600,
              color: MoveraTokens.of(context).label,
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15.6),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * .746,
          ),
          child: bubble,
        ),
      ),
      // The time's line is lower than a finger: a touch just above it, on
      // the bubble's edge, is the link's too.
      TouchReachesUp(
        by: 8,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 19.5),
          child: under,
        ),
      ),
    ],
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.text, required this.mine});

  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    const round = Radius.circular(13.7), corner = Radius.circular(3.9);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11.1),
      decoration: BoxDecoration(
        color: mine
            ? MoveraTokens.of(context).brand
            : SupportColours.of(context).chatTheirs,
        borderRadius: BorderRadius.only(
          topLeft: round,
          topRight: round,
          bottomLeft: mine ? round : corner,
          bottomRight: mine ? corner : round,
        ),
      ),
      child: KeepWordsText(
        text,
        style: MoveraPageText.style(
          15,
          line: 20.9,
          color: mine
              ? MoveraTokens.of(context).onBrand
              : SupportColours.of(context).chatTheirsInk,
        ),
      ),
    );
  }
}

/// A touch up to [by] above [child] is a touch on its upper edge.
class TouchReachesUp extends SingleChildRenderObjectWidget {
  const TouchReachesUp({super.key, required this.by, required super.child});

  final double by;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderTouchReach(by);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTouchReach renderObject,
  ) => renderObject.by = by;
}

class RenderTouchReach extends RenderProxyBox {
  RenderTouchReach(this.by);

  double by;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      super.hitTest(
        result,
        position: position.dy < 0 && position.dy >= -by
            ? Offset(position.dx, 0)
            : position,
      );
}

/// The white bar at the bottom: the quick replies over the field and
/// "Send". The chips bring their own room above ([chipsFirst]).
class ChatBottomBar extends StatelessWidget {
  const ChatBottomBar({
    super.key,
    required this.chipsFirst,
    required this.children,
  });

  final bool chipsFirst;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: SupportColours.of(context).chatBar,
      boxShadow: const [
        BoxShadow(
          color: Color.fromRGBO(40, 44, 56, .22),
          offset: Offset(0, -2.6),
          blurRadius: 16.3,
        ),
      ],
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, chipsFirst ? 0 : 8, 8, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// The grey field.
class ChatField extends StatelessWidget {
  const ChatField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.maxLength,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool enabled;
  final int maxLength;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(24.4)),
      borderSide: BorderSide.none,
    );
    return TextFormField(
      controller: controller,
      enabled: enabled,
      textInputAction: TextInputAction.send,
      onFieldSubmitted: (_) => onSubmitted(),
      // §78: the country's chat max length; the server refuses longer
      // messages.
      inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
      cursorColor: MoveraTokens.of(context).brand,
      style: MoveraPageText.style(15, color: MoveraTokens.of(context).text),
      decoration: InputDecoration(
        hintText: tr.chatSendMessageHint,
        hintMaxLines: 1,
        hintStyle: MoveraPageText.style(
          15,
          color: MoveraTokens.of(context).textSecond,
        ),
        filled: true,
        fillColor: SupportColours.of(context).chatTile,
        constraints: const BoxConstraints(minHeight: 48.9),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15.6,
          vertical: 12,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        disabledBorder: border,
      ),
    );
  }
}

/// The blue "Send" pill. It is said as what it does ([says]): "Send
/// message", in the demo "Save message locally".
class ChatSendButton extends StatelessWidget {
  const ChatSendButton({
    super.key,
    required this.says,
    required this.onSend,
    required this.pale,
  });

  final String says;

  /// Null while there is nothing to send.
  final VoidCallback? onSend;

  /// The chat is closed. (An empty field keeps the blue, as in wmsg1.)
  final bool pale;

  @override
  Widget build(BuildContext context) {
    final blue = pale
        ? MoveraTokens.of(context).brand.withValues(alpha: .4)
        : MoveraTokens.of(context).brand;
    return Semantics(
      container: true,
      label: says,
      button: true,
      enabled: onSend != null,
      onTap: onSend,
      child: ExcludeSemantics(
        child: IconButton(
          tooltip: says,
          onPressed: onSend,
          style: IconButton.styleFrom(
            backgroundColor: blue,
            disabledBackgroundColor: blue,
            foregroundColor: MoveraTokens.of(context).onBrand,
            disabledForegroundColor: MoveraTokens.of(context).onBrand,
            minimumSize: const Size(75, 48.9),
            // Very large text: the word is held so the field keeps its room.
            maximumSize: Size(
              math.max(75, MediaQuery.sizeOf(context).width * .4),
              double.infinity,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: const StadiumBorder(),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: KeepWordsText(
            tr.supportReplySend,
            style: MoveraPageText.style(
              15.6,
              weight: FontWeight.w600,
              color: MoveraTokens.of(context).onBrand,
            ),
          ),
        ),
      ),
    );
  }
}
