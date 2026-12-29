import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show IconData;

/// Colour and icon of a message on the top island.
enum IslandTone { info, success, warning, alert }

/// How a message is drawn on Home's white island (New Year design, owner
/// 29 Dec 2026, plan/NEW-YEAR-DESIGN.md designs 2 to 18).
enum IslandLook {
  /// Design 18: text 13.5 semi-bold, icon 19, the island fitted to the text.
  fitted,

  /// Design 2: "Accepting" with three dots that jump on the text's bottom
  /// line; the island text-fit and then 12 % longer, the words a little to
  /// the left of centre.
  accepting,

  /// Design 3: "Trip matched", the owner's green check, exactly as wide as
  /// the accepting island.
  accepted,

  /// Designs 4, 11, 12 and 17: as before (icon 23.4, text 16.6 bold), the
  /// island [IslandMessage.width] wide.
  kept,

  /// Designs 11, 12 and 18: red island #FF5A4E, white words, a white circle
  /// with a red X.
  reversedRed,

  /// Design 18: green island #17A25B, white words, a white circle with a
  /// green check.
  reversedGreen,

  /// Design 1: the rider cancelled, the owner's red icon, the fee in green
  /// under the words.
  riderCancelled,
}

/// How long a message stays on the island.
enum IslandPriority {
  /// Quick confirmations: online, offline, matching.
  low(Duration(seconds: 2)),

  /// Things the driver should notice: a trip gone, a new reservation.
  normal(Duration(seconds: 3)),

  /// Things that change the driver's situation: a rider cancelled, a
  /// trip that needs attention.
  high(Duration(milliseconds: 4500));

  const IslandPriority(this.duration);

  final Duration duration;
}

/// One message for the driver, shown on the Home island's screen.
@immutable
class IslandMessage {
  const IslandMessage({
    required this.title,
    this.tone = IslandTone.info,
    this.priority = IslandPriority.normal,
    this.onTap,
    this.live = false,
    this.group,
    this.icon,
    this.ride,
    this.look = IslandLook.fitted,
    this.underline,
    this.width,
    this.semiBold = false,
    this.detail,
    this.iconColor,
  });

  /// A few essential words, e.g. "Rider cancelled" or "Radar online".
  final String title;
  final IslandTone tone;
  final IslandPriority priority;

  /// Tapping the island while the message shows, e.g. to retry.
  final VoidCallback? onTap;

  /// A breathing dot instead of an icon, for live states like "online".
  final bool live;

  /// Messages of one group replace each other at once: "Matching trip"
  /// gives way to "Trip matched" without waiting out its time. A message
  /// about a [ride] replaces only one about the same ride.
  final String? group;

  /// Drawn instead of the tone's own icon, in the tone's colour, e.g. a
  /// bolt for "Exclusive ride".
  final IconData? icon;

  /// The offer or booked ride this message is about (its id), or null for
  /// a state of the driver (online, cash, a hold).
  final String? ride;

  /// How the white island draws it (designs 1 to 18).
  final IslandLook look;

  /// Designs 7, 8 and 13: a small line in this colour under the last
  /// letter (0xAARRGGBB), e.g. green under "Radar online".
  final int? underline;

  /// [IslandLook.kept] and the red holds: the island's own width (e.g. 238
  /// for "Taken by another driver", 250 as before).
  final double? width;

  /// Design 11: a kept or reversed text a little thinner (semi-bold).
  final bool semiBold;

  /// Design 1: a second line under the words, e.g. the fee "+4,50 €".
  final String? detail;

  /// Design 8: the tone's icon recoloured (0xAARRGGBB), e.g. red info.
  final int? iconColor;

  /// This message about [id].
  IslandMessage forRide(String? id) => IslandMessage(
    title: title,
    tone: tone,
    priority: priority,
    onTap: onTap,
    live: live,
    group: group,
    icon: icon,
    ride: id,
    look: look,
    underline: underline,
    width: width,
    semiBold: semiBold,
    detail: detail,
    iconColor: iconColor,
  );

  /// Owner 2026-11-12 "Keep both": this message is a newer word of
  /// [other], which it replaces: same group and, when either is about a
  /// ride, the same ride. Two reminders about different booked rides are
  /// both shown.
  bool replaces(IslandMessage other) =>
      group != null && group == other.group && ride == other.ride;
}

/// Messages waiting for the Home island. Any screen can post one; the
/// island shows them one after another, each for its priority's time.
/// Important messages go ahead of quick ones still waiting.
class IslandMessages {
  IslandMessages._();

  static final ValueNotifier<int> _changes = ValueNotifier<int>(0);
  static final List<IslandMessage> _queue = <IslandMessage>[];

  /// Notifies when a message is posted.
  static ValueListenable<int> get changes => _changes;

  static bool get hasPending => _queue.isNotEmpty;

  /// The newest messages posted since the last [reset] (at most
  /// [maxPosted]), oldest first.
  @visibleForTesting
  static final List<IslandMessage> posted = <IslandMessage>[];

  /// driver-63: a long shift posts many messages, each often holding a
  /// closure over Home; only the newest are kept for tests to read.
  static const int maxPosted = 100;

  static void show(IslandMessage message) {
    posted.add(message);
    if (posted.length > maxPosted) {
      posted.removeRange(0, posted.length - maxPosted);
    }
    // G27: as the group's doc says, the newer message replaces a waiting
    // one of its group ("Accepting…" gives way to "Trip matched"), only
    // about the same ride (owner 2026-11-12 "Keep both").
    _queue.removeWhere(message.replaces);
    if (message.priority == IslandPriority.high) {
      final at = _queue.indexWhere(
        (queued) => queued.priority != IslandPriority.high,
      );
      _queue.insert(at < 0 ? _queue.length : at, message);
    } else {
      _queue.add(message);
    }
    _changes.value++;
  }

  /// Next message to show, still in the queue.
  static IslandMessage? peek() => _queue.isEmpty ? null : _queue.first;

  /// Next message to show, removed from the queue.
  static IslandMessage? take() => _queue.isEmpty ? null : _queue.removeAt(0);

  /// G27: drops the waiting messages of [groups] about offer [offerId]
  /// (or about no ride). A won offer's trip opened: its accept notices
  /// ("Accepting…", "Trip matched") and the offer's own ("Exclusive
  /// ride") would only be shown after the trip, about a state that no
  /// longer exists. One about another offer (an "Assigned by Movera"
  /// still to answer) stays.
  static void dropOffer(String offerId, Set<String> groups) {
    _queue.removeWhere(
      (queued) =>
          groups.contains(queued.group) &&
          (queued.ride == null || queued.ride == offerId),
    );
  }

  /// Drops every waiting message (logout, driver-r5-27): each may hold a
  /// closure over the departing driver's Home, and the next driver must
  /// not see the previous one's notices.
  static void clear() {
    _queue.clear();
    posted.clear();
  }

  @visibleForTesting
  static void reset() => clear();
}
