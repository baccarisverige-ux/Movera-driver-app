part of 'scheduled_rides.dart';

/// A scheduled ride given to another driver because the driver on the way
/// would reach its pickup too late (`reservations.lateEta`).
class ScheduledReassignment {
  const ScheduledReassignment({
    required this.id,
    required this.pickupTime,
    required this.lateMinutes,
    required this.reassignTo,
    required this.at,
  });

  /// The reservation id; empty for a sample ride.
  final String id;
  final String pickupTime;

  /// How late the driver would have been, past the pickup time.
  final int lateMinutes;

  /// Where the admin sends it; the demo only records it.
  final LateEtaReassignTo reassignTo;
  final DateTime at;
}

/// Why a driver gets no scheduled rides right now.
class ScheduledRidesBlock {
  const ScheduledRidesBlock({
    this.byAdmin = false,
    this.zoneOff = false,
    this.until,
  });

  /// Admin turned them off for this driver ([zoneOff]: for every driver
  /// in the zone); otherwise too many late cancels paused them.
  final bool byAdmin;
  final bool zoneOff;

  /// Back on at this time; null until admin turns them on.
  final DateTime? until;
}
