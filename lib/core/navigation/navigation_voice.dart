import 'package:movera/core/navigation/route_progress.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/sound/trip_announcer.dart';

/// SOUND-VOICE plan 5.5 and 5.6: what the trip voice says from the
/// navigation (navigation_controller.dart `_rebuildBanner`):
/// - each turn twice, with the banner's own words (Voice navigation):
///   at [farMeters] and again at [nearMeters] before it; a turn that is
///   already closer than [farMeters] when it becomes the next one (a short
///   street) gets only the [nearMeters] call;
/// - "1 minute to destination" once per trip (Announce trip events);
/// - "arrived" once per leg, at the pickup and at the destination.
///
/// Nothing while waiting at the pickup or off the route.
class NavigationVoice {
  /// Owner ~18:26 UTC 30 Dec (Rules decisions line 43): "I want before
  /// like 600 meters. And repeat before 100 meters." Each call once per
  /// turn, at the first line at or under it.
  static const double farMeters = 600;
  static const double nearMeters = 100;

  /// Seconds left that count as "1 minute to destination".
  static const double oneMinuteSeconds = 60;

  ActiveRideStage? _stage;
  int? _turn;
  bool _farDue = false;
  bool _nearDue = false;
  bool _arrived = false;
  bool _oneMinute = false;

  /// After each banner of the controller.
  void update({
    required ActiveRideStage stage,
    required RouteProgress? progress,
    required NavigationBanner banner,
    required RoadRoute? route,
  }) {
    if (stage != _stage) {
      _stage = stage;
      _turn = null;
      _arrived = false;
      if (stage != ActiveRideStage.onTrip) _oneMinute = false;
    }
    if (stage == ActiveRideStage.waitingForRider ||
        progress == null ||
        progress.offRoute) {
      return;
    }
    final next = progress.nextInstruction;
    final meters = progress.distanceToManeuverMeters;
    if (next != null && progress.instructionIndex != _turn) {
      // A new next turn: the far call only when it starts farther away.
      _turn = progress.instructionIndex;
      _farDue = meters >= farMeters;
      _nearDue = true;
    }
    var call = false;
    if (next != null && banner.status == null) {
      if (_nearDue && meters <= nearMeters) {
        // Close: the near call (and the far one is no longer due).
        _nearDue = false;
        _farDue = false;
        call = true;
      } else if (_farDue && meters <= farMeters) {
        _farDue = false;
        call = true;
      }
    }
    if (call) {
      final road = banner.roadName;
      TripAnnouncer.navigation(
        road == null || road.isEmpty || banner.primary.contains(road)
            ? banner.primary
            : '${banner.primary}, $road',
      );
    }
    final end = next == null
        ? progress.remainingMeters
        : (next.isArrival ? meters : null);
    if (!_arrived && end != null && end < RouteInstructionCopy.nowMeters) {
      _arrived = true;
      TripAnnouncer.event(TripEvent.arrived);
    }
    if (stage == ActiveRideStage.onTrip && !_oneMinute && route != null) {
      final seconds = route.durationSeconds;
      final total = route.distanceMeters;
      if (seconds.isFinite && seconds > 0 && total.isFinite && total > 0) {
        final left = progress.remainingMeters * seconds / total;
        if (left <= oneMinuteSeconds &&
            progress.remainingMeters >= RouteInstructionCopy.nowMeters &&
            seconds > oneMinuteSeconds) {
          _oneMinute = true;
          TripAnnouncer.event(TripEvent.oneMinute);
        }
      }
    }
  }
}
