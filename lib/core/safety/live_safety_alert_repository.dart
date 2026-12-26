import 'dart:async';

import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/live/live_trip_commands.dart' show LiveFix;
import 'package:movera/core/safety/driver_sos.dart';
import 'package:movera/core/safety/kept_ride_checks.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/safety_alert_repository.dart';

/// The contract name of a trigger (v0.12.0 §22).
String rideCheckTriggerWire(RideCheckTrigger trigger) => switch (trigger) {
  RideCheckTrigger.droppedFar => 'dropped_far',
  RideCheckTrigger.longStop => 'long_stop',
  RideCheckTrigger.offRoute => 'off_route',
  RideCheckTrigger.possibleCrash => 'possible_crash',
};

/// Contract v0.12.0 §22 (owner safety part 2, 2026-10-28): the driver's Ride
/// check goes to `POST /driver/trips/{tripId}/ride-check`, once when the card
/// shows (no answer: Movera's 2-minute clock starts) and once with the
/// answer. "I'm OK" is only saved; a red row or Call 112 is "I need help",
/// the safety team's red alarm. One Idempotency-Key per report, kept for
/// every retry. Afterwards the card says only "Sent". A report that does not
/// get through stays on the phone and goes again ([KeptRideChecks]).
///
/// Contract v0.18.285: a report after a row carries `details` (the row, the
/// follow-up answers, the driver's own words). They never cost the answer:
/// a server that refuses them gets the same report at once without them.
class LiveSafetyAlertRepository implements SafetyAlertRepository {
  LiveSafetyAlertRepository({
    required ApiClient api,
    LiveFix? Function()? fix,
    Future<void> Function(Duration)? sleep,
    DateTime Function()? now,
  }) : _reports = KeptRideChecks(api: api, sleep: sleep, now: now),
       _fix = fix ?? (() => null),
       _now = now ?? DateTime.now;

  final KeptRideChecks _reports;
  final LiveFix? Function() _fix;
  final DateTime Function() _now;
  final Map<String, SafetyAlert> _alerts = <String, SafetyAlert>{};

  @override
  Future<void> shown({
    required String checkId,
    required String tripId,
    required RideCheckTrigger trigger,
    required DateTime at,
  }) => _report(tripId: tripId, checkId: checkId, trigger: trigger, at: at);

  @override
  Future<void> answeredOk({
    required String checkId,
    required String tripId,
    required RideCheckTrigger trigger,
    RideCheckDetails? details,
  }) => _report(
    tripId: tripId,
    checkId: checkId,
    trigger: trigger,
    at: _now(),
    answer: 'ok',
    details: details,
  );

  @override
  Future<void> helpDetails({
    required String checkId,
    required String tripId,
    required RideCheckTrigger trigger,
    required RideCheckDetails details,
  }) => _report(
    tripId: tripId,
    checkId: checkId,
    trigger: trigger,
    at: _now(),
    answer: 'need_help',
    details: details,
  );

  @override
  Future<SafetyAlert> send({
    required SafetyAlertTrip trip,
    required RideCheckTrigger trigger,
    required String reason,
    required String topic,
    required List<RideCheckAnswer> answers,
    String? checkId,
    RideCheckDetails? details,
  }) async {
    final at = _now();
    final id =
        checkId ?? 'ride-check-${trip.tripId}-${at.microsecondsSinceEpoch}';
    final receipt = await _report(
      tripId: trip.tripId,
      checkId: id,
      trigger: trigger,
      at: at,
      answer: 'need_help',
      details: details,
    );
    if (receipt == null) {
      throw StateError('The trip no longer takes Ride checks');
    }
    final incident = receipt['incidentId'];
    final alert = SafetyAlert(
      id: incident is String && incident.isNotEmpty ? incident : id,
      trip: trip,
      trigger: trigger,
      reason: reason,
      topic: topic,
      answers: List<RideCheckAnswer>.unmodifiable(answers),
      sentAt: at,
      updatedAt: at,
    );
    _alerts[alert.id] = alert;
    return alert;
  }

  /// The alert as this phone keeps it. Movera keeps "I need help" whatever
  /// follows; the follow-up answers reach it with [helpDetails].
  @override
  Future<SafetyAlert> update(String alertId, RideCheckAnswer answer) async {
    final current = _alerts[alertId];
    if (current == null) throw StateError('Unknown safety alert $alertId');
    return _alerts[alertId] = current.withAnswer(answer);
  }

  /// The receipt; null when the trip no longer takes checks (409).
  Future<Map<String, dynamic>?> _report({
    required String tripId,
    required String checkId,
    required RideCheckTrigger trigger,
    required DateTime at,
    String? answer,
    RideCheckDetails? details,
  }) {
    final position = DriverSos.positionOf(_fix());
    final body = <String, Object?>{
      'checkId': checkId,
      'trigger': rideCheckTriggerWire(trigger),
      'at': at.toUtc().toIso8601String(),
      if (answer != null) 'answer': answer,
      if (position != null) 'position': position,
      if (details != null) 'details': details.toJson(),
    };
    return _reports.send(tripId: tripId, body: body);
  }
}
