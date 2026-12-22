import 'package:flutter/widgets.dart';

/// S6 I-1 / S8 R2 (2026-11-07): the trip screens open now, by trip, so a
/// tap on a trip push (`movera-driver://trip(s)/{tripId}`) can bring the
/// trip screen back from under a menu page and a push about a trip that
/// is not on screen (a pay change, « Course annulée ») opens the bell.
class OpenTripScreens {
  OpenTripScreens._();

  static final Map<String, VoidCallback> _screens = {};
  static final Map<String, VoidCallback> _chats = {};

  /// The ride whose chat was tapped before its screen was up (the tap
  /// started the app and Home restores the ride).
  static String? _chatWanted;

  /// The trip screen of [tripId] is up; [bringToFront] closes what covers
  /// it and reads the trip again; [openChat] opens its chat.
  static void add(
    String tripId,
    VoidCallback bringToFront, {
    VoidCallback? openChat,
  }) {
    _screens[tripId] = bringToFront;
    if (openChat == null) return;
    _chats[tripId] = openChat;
    if (_chatWanted == tripId) _openChat(tripId);
  }

  static void remove(String tripId, VoidCallback bringToFront) {
    if (!identical(_screens[tripId], bringToFront)) return;
    _screens.remove(tripId);
    _chats.remove(tripId);
  }

  /// Opens the chat over the ride, after the frame that shows the ride.
  static void _openChat(String tripId) {
    _chatWanted = null;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _chats[tripId]?.call())
      ..scheduleFrame();
  }

  static bool isOpen(String tripId) => _screens.containsKey(tripId);

  /// True when the trip screen of [tripId] is up (and is now on top).
  static bool bringToFront(String tripId) {
    final screen = _screens[tripId];
    if (screen == null) return false;
    screen();
    return true;
  }

  @visibleForTesting
  static void reset() {
    _screens.clear();
    _chats.clear();
    _chatWanted = null;
  }
}

/// A tap on a trip push: true when it is about the trip being driven (its
/// screen is brought back, or Home is still restoring it), false when the
/// notice is about another trip, so the bell list opens on it.
///
/// [chat]: a new message of the ride: its chat opens too, at once or as soon
/// as the ride's screen is up.
bool openTripPush(String tripId, {String? activeTripId, bool chat = false}) {
  final open = OpenTripScreens.bringToFront(tripId);
  if (chat && open) {
    OpenTripScreens._openChat(tripId);
  } else if (chat && activeTripId == tripId) {
    OpenTripScreens._chatWanted = tripId;
  }
  return open || activeTripId == tripId;
}
