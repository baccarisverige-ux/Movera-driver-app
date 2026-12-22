part of 'accept_ride.dart';

// Rule 25 tidy-up (owner Q84, 2026-11-10, before G9 part 2): the trip
// screen's chat and call handling, moved word for word out of
// accept_ride_panel.dart and accept_ride_trip.dart (no behaviour change).

extension _AcceptRideTripChat on _AcceptRideState {
  /// A tap on a push about this trip brings it back, or opens its chat.
  void _offerPushTaps() => OpenTripScreens.add(
    widget.tripId,
    _bringToFront,
    openChat: _openChatFromPush,
  );

  /// The tap may have started the app: the chat waits until the trip screen
  /// has come in (no page opens over one that is still coming).
  void _openChatFromPush() {
    if (!mounted || _rideLifecycle.terminal) return;
    final entry = ModalRoute.of(context)?.animation;
    if (entry == null || entry.isCompleted) return _messageRider();
    late final AnimationStatusListener listener;
    listener = (status) {
      if (!status.isCompleted) return;
      entry.removeStatusListener(listener);
      WidgetsBinding.instance.addPostFrameCallback((_) => _openChatFromPush());
    };
    entry.addStatusListener(listener);
  }

  /// v0.18.56 §78: the live trip's new-message watcher; none in the demo.
  TripChatAlerts? _newChatAlerts() {
    final chat = LiveDriverServices.instance?.chat;
    if (chat == null) return null;
    return TripChatAlerts(
      chat: chat,
      tripId: widget.tripId,
      onNew: _onNewChatMessage,
    );
  }

  /// Owner Q82: a folded sheet opens by itself on a new message only
  /// (admin `sheetAutoOpen`); then the sound, vibration and read aloud.
  void _onNewChatMessage(TripChatMessage message, TripChatOptions options) {
    if (!mounted || _rideLifecycle.terminal) return;
    if (options.opensSheet &&
        _ridePanelController.isAttached &&
        _ridePanelController.panelPosition < _rideSnapPoint(context) - 0.02) {
      _showRideMiddle();
    }
    final chat = LiveDriverServices.instance?.chat;
    unawaited(
      ChatMessageAlert.forMessage(
        // v0.18.64 §85: read aloud in the driver's language when the
        // translation comes within 3 s, else as written.
        chat?.spokenText(widget.tripId, message) ?? message.text,
        sound: options.sound,
        readAloudDefault: options.readAloudDefault,
      ),
    );
  }

  /// The message card under the rider row (G9-2.8).
  Widget _chatCard() {
    final alerts = _chatAlerts;
    if (alerts == null) return const SizedBox.shrink();
    return TripChatCard(
      alerts: alerts,
      riderFirstName: _riderName.split(' ').first,
      onOpen: () {
        alerts.dismiss();
        _messageRider();
      },
    );
  }

  /// Chat with the rider; a live build counts their unread messages on it.
  Widget _chatButton() {
    final chat = LiveDriverServices.instance?.chat;
    TripRoundButton button(String tooltip) => TripRoundButton(
      key: const ValueKey<String>('active-ride-message-rider'),
      tooltip: tooltip,
      onTap: _messageRider,
      asset: AppAssets.solarChatRoundDots,
    );
    if (chat == null) {
      return button(tr.messageRider);
    }
    return ListenableBuilder(
      listenable: chat.thread(widget.tripId),
      builder: (_, __) {
        final unread = chat.unreadOf(widget.tripId);
        return Badge.count(
          key: const ValueKey<String>('active-ride-chat-unread'),
          count: unread,
          isLabelVisible: unread > 0,
          backgroundColor: const Color(0xFFE0474C),
          child: button(
            unread == 0
                ? tr.messageRider
                : chat.thread(widget.tripId).unreadFromSupport > 0
                ? tr.chatNewMessagesAny(unread)
                : tr.chatNewMessages(unread),
          ),
        );
      },
    );
  }

  /// Contract v0.13.0 §22: a masked call, never the rider's number.
  void _callRider() {
    unawaited(
      callRider(
        context,
        tripId: widget.tripId,
        snackBar: (text) => SnackBar(
          content: Text(text),
          backgroundColor: _AcceptRideState._ink,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  void _messageRider() {
    pushSingle(
      context,
      BottomToTopTransition(
        chatScreen(riderDisplayName: _riderName, tripId: widget.tripId),
      ),
    );
  }

  /// The rider's "I'm on my way" signal (G9-2.14 builds on this).
  void _showRiderOnTheWay(DriverRealtimeEvent event) {
    if (_rideLifecycle.terminal) {
      return;
    }
    _rebuild(() => _riderOnTheWay = true);
    // v0.18.56 §78 (G9-2.14): live, the server writes the rider's "I'm on
    // my way" into the chat (`Message.auto = on_my_way`), shown as the
    // sheet's message card; the short notice stays for the demo only.
    if (_chatAlerts != null) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          // The rider app sends its own English words ("I'm on the
          // way"); they read in the driver's language.
          event.message?.trim().isNotEmpty == true &&
                  event.message!.trim() != riderOnTheWayMessage
              ? event.message!
              : tr.riderNameIsOnWay(_passengerName),
        ),
        backgroundColor: _AcceptRideState._ink,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
