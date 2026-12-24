import 'package:flutter/material.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/trip_chat_options.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_card.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_head.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';

enum RideMessageKind { suggestions, received, sent }

/// The quick replies the card offers: always and only the server's own.
abstract final class RideReplies {
  /// Said while driving to the pickup; they make no sense once there.
  static const onTheWay = {'on_my_way', 'five_min', 'traffic'};

  /// The id proposed for the new text "I'm here, outside".
  static const here = 'here_outside';
  static const gotIt = 'ok_got_it';

  static List<QuickReply> of(
    TripChatOptions options, {
    required bool atPickup,
    String? first,
    String? sent,
  }) {
    final left = [
      for (final reply in options.chips)
        if (reply.id != sent && !(atPickup && onTheWay.contains(reply.id)))
          reply,
    ];
    return [
      ...left.where((r) => r.id == first),
      ...left.where((r) => r.id != first),
    ];
  }
}

/// The white card as a message: suggestions at the pickup, the rider's
/// words with quick answers, or what was just sent.
class RideMessageCard extends StatelessWidget {
  const RideMessageCard({
    super.key,
    required this.kind,
    required this.small,
    required this.text,
    required this.initial,
    required this.replies,
    required this.onReply,
    required this.onClose,
    this.onWrite,
    this.onOpen,
  });

  final RideMessageKind kind;

  /// The small line and the big one ([kind] sent and received); the title
  /// and the line under it (suggestions).
  final String small, text;

  /// The first letter of who wrote.
  final String initial;
  final List<QuickReply> replies;

  /// Null while a reply is being sent.
  final void Function(QuickReply reply)? onReply;
  final VoidCallback onClose;

  /// "Write": the chat; none with the suggestions.
  final VoidCallback? onWrite;

  /// A touch on the rider's words.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final suggestions = kind == RideMessageKind.suggestions;
    final smallLine = Text(
      small,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: RideSheet.quiet,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 18 / 13,
        letterSpacing: 0,
      ),
    );
    final bigLine = Text(
      text,
      key: const ValueKey<String>('active-ride-chat-card-text'),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: RideSheet.ink,
        fontSize: suggestions ? 16 : 17,
        fontWeight: FontWeight.w600,
        height: suggestions ? 21 / 16 : 23 / 17,
        letterSpacing: 0,
      ),
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: suggestions ? [bigLine, smallLine] : [smallLine, bigLine],
    );
    return Padding(
      key: const ValueKey<String>('active-ride-chat-card'),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 0, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 2), child: _mark()),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    container: true,
                    button: onOpen != null,
                    child: GestureDetector(
                      key: const ValueKey<String>('active-ride-chat-card-open'),
                      behavior: HitTestBehavior.opaque,
                      onTap: onOpen,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: words,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 2, end: 12),
                  child: RideRoundButton(
                    key: const ValueKey<String>('ride-message-close'),
                    tooltip: tr.close,
                    size: 32,
                    onTap: onClose,
                    child: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Color(0xFF5B6470),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _chips(context),
        ],
      ),
    );
  }

  Widget _mark() => switch (kind) {
    RideMessageKind.suggestions => _circle(
      RideSheet.grey,
      RideSheet.picture(RideSheet.message, 19),
    ),
    RideMessageKind.sent => _circle(
      RideSheet.green,
      const Icon(Icons.check_rounded, size: 24, color: Colors.white),
    ),
    RideMessageKind.received => Stack(
      clipBehavior: Clip.none,
      children: [
        _circle(
          RideSheet.slate,
          Text(
            initial,
            textScaler: TextScaler.noScaling,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        PositionedDirectional(
          start: 27,
          top: -1,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: RideSheet.blue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ],
    ),
  };

  static Widget _circle(Color color, Widget child) => ExcludeSemantics(
    child: Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: child,
    ),
  );

  Widget _chips(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      container: true,
      label: tr.chatQuickReplies,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (box) => LinearGradient(
          begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
          end: rtl ? Alignment.centerLeft : Alignment.centerRight,
          colors: const [Colors.black, Colors.black, Colors.transparent],
          stops: const [0, .88, 1],
        ).createShader(box),
        child: SingleChildScrollView(
          key: const ValueKey<String>('chat-quick-replies'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsetsDirectional.only(end: 44),
          child: Row(
            children: [
              for (final (i, reply) in replies.indexed)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: RidePill(
                    key: ValueKey<String>('chat-quick-reply-${reply.id}'),
                    text: reply.textIn(DriverAppTexts.language),
                    strong: i == 0 && kind != RideMessageKind.sent,
                    onTap: onReply == null ? null : () => onReply!(reply),
                  ),
                ),
              if (onWrite != null)
                RidePill(
                  key: const ValueKey<String>('ride-message-write'),
                  text: tr.rideMessageWrite,
                  onTap: onWrite,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
