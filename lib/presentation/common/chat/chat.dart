import 'dart:async';

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_trip_chat.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/trip_chat_options.dart';
import 'package:movera/presentation/common/chat/chat_g92.dart';
import 'package:movera/presentation/common/chat/components/chat_look.dart';
import 'package:movera/presentation/common/chat/trip_call.dart';
import 'package:movera/presentation/common/chat/local_chat_messages.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:movera/widgets/owned_route_exit.dart';

// Moved to its own file (LT-4) so the app can clear it at sign-out without
// loading Chat; still exported here for older imports.
export 'package:movera/presentation/common/chat/components/chat_look.dart'
    show RiderMessage, SenderMessage;
export 'package:movera/presentation/common/chat/local_chat_messages.dart';

class Chat extends StatefulWidget {
  const Chat({
    super.key,
    required this.riderDisplayName,
    this.tripId,
    this.liveChat,
  });

  final String riderDisplayName;

  /// The trip whose messages this Chat shows: the server's in a live
  /// build, this phone's local ones in the demo.
  final String? tripId;

  /// Test seam: the live chat; by default the live build's.
  final LiveTripChat? liveChat;

  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  final TextEditingController _messageController = TextEditingController();

  late final List<String> _messages = LocalChatMessages.forTrip(widget.tripId);

  /// A live build: the trip's chat on the server; null in the demo.
  late final LiveTripChat? _live = widget.tripId == null
      ? null
      : widget.liveChat ?? LiveDriverServices.instance?.chat;
  TripChatThread? _thread;
  bool _historyFailed = false;
  final ScrollController _scroll = ScrollController();
  bool showSendIcon = false;

  /// The call answer ("Calls coming soon – use the chat"), shown above the
  /// write field for a few seconds so it never covers the field or the
  /// send button (G9 live 2026-11-02).
  String? _callNotice;
  Timer? _callNoticeTimer;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(() {
      if (!mounted) {
        return;
      }
      setState(() {
        showSendIcon = _messageController.text.trim().isNotEmpty;
      });
    });
    final live = _live;
    final tripId = widget.tripId;
    if (live != null && tripId != null) {
      _thread = live.thread(tripId)..addListener(_onThread);
      // After this frame: opening marks the thread read, which redraws
      // the trip screen's badge under this route (not while it builds).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openLive(live, tripId));
      });
    }
  }

  @override
  void dispose() {
    _thread?.removeListener(_onThread);
    if (widget.tripId case final tripId? when _thread != null) {
      _live?.close(tripId);
    }
    _callNoticeTimer?.cancel();
    _scroll.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _onThread() {
    if (!mounted) return;
    setState(() {});
    final count = _thread?.messages.length ?? 0;
    if (count > _shown) {
      _shown = count;
      _scrollToNewest();
    }
  }

  void _showCallNotice(String text) {
    if (!mounted) return;
    _callNoticeTimer?.cancel();
    setState(() => _callNotice = text);
    _callNoticeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _callNotice = null);
    });
  }

  /// The conversation starts at the top (owner decision G9 2c); a new
  /// message scrolls to the newest one when the list is longer than the
  /// screen.
  void _scrollToNewest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(end);
      } else {
        _scroll.animateTo(
          end,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Opened on the live trip: the history is read once (then the trip's
  /// stream brings every message); the screen says when it could not be.
  Future<void> _openLive(LiveTripChat live, String tripId) async {
    unawaited(live.loadOptions(tripId));
    final ok = await live.open(tripId);
    if (mounted && !ok) setState(() => _historyFailed = true);
  }

  /// "See original" ↔ "Translate" under a message from the other side.
  /// v0.18.64 §85: the thread keeps the translations (messages arrive
  /// translated); only a tap that asked and got nothing says so.
  Future<void> _toggleTranslation(TripChatMessage message) async {
    final live = _live;
    final tripId = widget.tripId;
    if (live == null || tripId == null) return;
    final outcome = await live.toggleTranslation(tripId, message);
    if (!mounted || outcome == null) return;
    if (translateNotice(outcome.result) case final notice?) {
      _showCallNotice(notice);
    }
  }

  void _sendQuickReply(QuickReply reply) {
    final live = _live;
    final tripId = widget.tripId;
    if (live == null || tripId == null || (_thread?.closed ?? false)) return;
    unawaited(_deliver(live.sendQuickReply(tripId, reply)));
    _scrollToNewest();
  }

  Future<void> _loadAgain() async {
    final live = _live;
    final tripId = widget.tripId;
    if (live == null || tripId == null) return;
    setState(() => _historyFailed = false);
    final ok = await live.load(tripId);
    if (mounted && !ok) setState(() => _historyFailed = true);
  }

  // Function to send message
  void _sendMessage() {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (_thread?.closed ?? false) return;
    final text = _messageController.text.trim();
    if (text.isEmpty) {
      return; // Don't send if text is empty
    }

    final live = _live;
    final tripId = widget.tripId;
    if (live != null && tripId != null) {
      unawaited(_deliver(live.send(tripId, text)));
    } else {
      _messages.add(text);
    }
    setState(() {});
    _messageController.clear();
    if (ModalRoute.of(context)?.isCurrent == true) _scrollToNewest();
  }

  /// The server's answer to a send (or a retry): a refusal is said the
  /// app's usual way; the message stays in the list, marked not sent.
  Future<void> _deliver(Future<LiveTripOutcome> sending) async {
    final outcome = await sending;
    if (outcome.ok || !mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(outcome.message!),
        backgroundColor: SupportColours.of(context).chatToast,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _notice(String text, {VoidCallback? onRetry}) => Container(
    margin: const EdgeInsets.fromLTRB(15.6, 0, 15.6, 17),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
    decoration: BoxDecoration(
      color: SupportColours.of(context).chatTile,
      borderRadius: BorderRadius.circular(13.7),
    ),
    child: Row(
      children: [
        ExcludeSemantics(
          child: Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: MoveraTokens.of(context).icon,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: KeepWordsText(
            text,
            style: MoveraPageText.style(
              13,
              color: MoveraTokens.of(context).notice,
              line: 17.6,
            ),
          ),
        ),
        if (onRetry != null)
          MoveraTextButton(
            key: const ValueKey<String>('chat-history-retry'),
            onTap: onRetry,
            label: tr.retry,
          ),
      ],
    ),
  );

  Widget _localNotice() => _notice(tr.chatLocalDemo);

  /// Under the driver's own live message: when it was sent, or where it is.
  String _ownLabel(TripChatMessage message) => switch (message.state) {
    TripChatSendState.sending => tr.chatSending,
    TripChatSendState.failed => tr.chatNotSentTapToRetry,
    TripChatSendState.sent => DriverDates.time(message.at.toLocal()),
  };

  /// "Automatic · 14:05" for a message the server wrote (§78).
  String _timeLabel(TripChatMessage message, String label) =>
      message.automatic ? '${tr.chatAutomatic} · $label' : label;

  Widget _liveMessage(TripChatMessage message) {
    if (!message.own) {
      final id = message.messageId;
      final thread = _thread!;
      final translations = thread.translations;
      return RiderMessage(
        sender: message.fromSupport ? tr.chatSupportSender : null,
        text: thread.shownText(message),
        label: _timeLabel(message, DriverDates.time(message.at.toLocal())),
        footer: thread.options.translation
            ? ChatTranslateLink(
                showingTranslation: translations.showsTranslation(id),
                busy: translations.busy(id),
                onTap: () => unawaited(_toggleTranslation(message)),
              )
            : null,
      );
    }
    final failed = message.state == TripChatSendState.failed;
    return SenderMessage(
      text: message.text,
      label: message.local
          ? _ownLabel(message)
          : _timeLabel(message, _ownLabel(message)),
      onTap: failed
          ? () => unawaited(_deliver(_live!.retry(widget.tripId!, message)))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final thread = _thread;
    final live = thread != null;
    final count = live ? thread.messages.length : _messages.length;
    // Contract v0.13.0 §22: the chat closes at drop-off; the history stays.
    final closed = thread?.closed ?? false;
    final canSend = showSendIcon && !closed;
    final options = thread?.options ?? TripChatOptions.defaults;
    final chips = live && !closed && options.chips.isNotEmpty;
    final notice = _callNotice;
    // At large text the line under the header would take half of a small
    // phone for good: there it scrolls away with the messages.
    final large = isLargeText(context);
    return MoveraPage(
      white: true,
      title: widget.riderDisplayName,
      onBack: () => popOwned(context),
      action: ChatCallButton(
        tripId: widget.tripId,
        // Contract v0.13.0 §22: a masked call, never the rider's number.
        onCall: () => callRider(
          context,
          tripId: widget.tripId,
          chat: widget.liveChat,
          riderName: widget.riderDisplayName,
          onSay: _showCallNotice,
        ),
      ),
      body: Column(
        children: [
          if (live && !large) ChatHeaderLine(options: thread.options),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.only(top: live && large ? 0 : 19.5),
              itemCount: count + 1,
              itemBuilder: (_, index) {
                if (index == 0) {
                  if (!live) return _localNotice();
                  return Column(
                    children: [
                      if (large) ...[
                        ChatHeaderLine(options: thread.options),
                        const SizedBox(height: 19.5),
                      ],
                      if (_historyFailed)
                        _notice(tr.chatHistoryFailed, onRetry: _loadAgain),
                    ],
                  );
                }
                return live
                    ? _liveMessage(thread.messages[index - 1])
                    : SenderMessage(text: _messages[index - 1]);
              },
            ),
          ),
          ChatBottomBar(
            chipsFirst: chips && notice == null,
            children: [
              if (notice != null)
                Container(
                  key: const ValueKey<String>('chat-call-notice'),
                  margin: EdgeInsets.only(bottom: chips ? 0 : 8.5),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: SupportColours.of(context).chatToast,
                    borderRadius: BorderRadius.circular(13.7),
                  ),
                  child: KeepWordsText(
                    notice,
                    style: MoveraPageText.style(
                      13,
                      color: SupportColours.of(context).onChatToast,
                    ),
                  ),
                ),
              if (chips)
                QuickReplyChips(replies: options.chips, onTap: _sendQuickReply),
              if (closed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8.5),
                  child: KeepWordsText(
                    tr.chatClosedAfterTrip,
                    textKey: const ValueKey<String>('chat-closed'),
                    textAlign: TextAlign.center,
                    style: MoveraPageText.style(
                      13,
                      weight: FontWeight.w500,
                      color: MoveraTokens.of(context).label,
                    ),
                  ),
                ),
              ChatLengthCounter(
                controller: _messageController,
                maxLength: options.maxLength,
              ),
              Row(
                children: [
                  Expanded(
                    child: ChatField(
                      controller: _messageController,
                      enabled: !closed,
                      maxLength: options.maxLength,
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 7.2),
                  ChatSendButton(
                    says: live ? tr.chatSend : tr.chatSaveLocally,
                    onSend: canSend ? _sendMessage : null,
                    pale: closed,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
