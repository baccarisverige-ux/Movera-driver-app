import 'package:movera/core/navigation/route_progress.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/sound/trip_announcer.dart';

/// SOUND-VOICE plan 5.5 and 5.6: what the trip voice says from the
/// navigation (navigation_controller.dart `_rebuildBanner`):
/// - each new turn once, when it is [announceMeters] or closer, with the
///   banner's own words (Voice navigation);
/// - "1 minute to destination" once per trip (Announce trip events);
/// - "arrived" once per leg, at the pickup and at the destination.
///
/// Nothing while waiting at the pickup or off the route.
class NavigationVoice {
  /// A turn is said once, when it is this close (the first line under
  /// it). Owner ~18:10 UTC 30 Dec: "Only 100 m before the turn".
  static const double announceMeters = 100;

  /// Seconds left that count as "1 minute to destination".
  static const double oneMinuteSeconds = 60;

  ActiveRideStage? _stage;
  int? _spoken;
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
      _spoken = null;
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
    if (next != null &&
        progress.instructionIndex != _spoken &&
        meters <= announceMeters &&
        banner.status == null) {
      _spoken = progress.instructionIndex;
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
