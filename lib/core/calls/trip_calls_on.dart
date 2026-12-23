import 'package:flutter/foundation.dart';

/// Contract v0.18.252 (`contract.json#inAppCalls.callsOn`): the trips whose
/// zone has calls switched off, as the server last said it. The trip read,
/// the stream and the Accept's answer say it; the answer of a step does not,
/// and changes nothing. A trip never heard of has calls on (older server).
abstract final class TripCallsOn {
  static final ValueNotifier<Set<String>> _off = ValueNotifier(const {});
  static ValueListenable<Set<String>> get listenable => _off;

  static bool of(String? tripId) => !_off.value.contains(tripId);

  /// Folds one server projection of [tripId] in.
  static void note(String tripId, Map<String, dynamic> projection) {
    final on = projection['callsOn'];
    if (on is! bool || on == of(tripId)) return;
    _off.value = on
        ? ({..._off.value}..remove(tripId))
        : {..._off.value, tripId};
  }

  /// Sign-out or another driver.
  static void reset() => _off.value = const {};
}
