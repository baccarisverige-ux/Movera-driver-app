import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/contracts/trip_transitions.dart';
import 'package:movera/core/ride/trip_live_details.dart';

/// News the server sends on purpose WITHOUT a new version: the pickup or
/// stop waiting stopped or went on (contract `autoArrive`), a waiting alert
/// (`arrivedWaiting.alerts`). After this phone's own Arrived such an event
/// has the same status and version as the echo of that tap; only what it
/// says about the waiting tells them apart.
///
/// Compared: `waiting` (arrivedAt, freeUntil, noShowAt, away, pausedSeconds,
/// alerts) and the stop visits (arrivedAt, leftAt, away, pausedSeconds,
/// pauseCount). Never the values worked out at read time (chargedSecondsNow,
/// chargedSoFar, paidMinutes): they differ at every read, so each echo would
/// be news. Every other field of the trip is named, with its reason, in
/// test/live/driver_stream_news_fields_test.dart.
abstract final class LiveTripNews {
  /// What [next] says anew about the waiting next to [known], the trip as it
  /// was stored BEFORE [next]; null when nothing changed, when they are not
  /// the same version and status, or when the trip ended or is back in the
  /// queue. The answer is content only: it carries no status, so it can
  /// never move the trip a step.
  static Map<String, dynamic>? contentOf(
    Map<String, dynamic>? known,
    Map<String, dynamic> next,
  ) {
    if (known == null) return null;
    final version = next['version'];
    final wire = next['status'];
    if (version is! num || known['version'] != version) return null;
    if (wire is! String || known['status'] != wire) return null;
    final status = TripStatusWire.tryParse(wire);
    if (status == null || status.isTerminal || status.isReleasedToDispatch) {
      return null;
    }
    final before = TripLiveDetails.fromProjection(known);
    final after = TripLiveDetails.fromProjection(next);
    // A part the event leaves out says nothing.
    final waiting =
        after.waiting != null &&
        _waiting(before.waiting) != _waiting(after.waiting);
    final stops =
        after.stopVisits != null &&
        _stops(before.stopVisits) != _stops(after.stopVisits);
    if (!waiting && !stops) return null;
    return {
      for (final key in [
        'tripId',
        'version',
        // The waiting of a booked ride counts from its pickup time.
        'kind',
        'scheduledAt',
        if (waiting) 'waiting',
        if (stops) ...['stops', 'stopVisits'],
      ])
        if (next.containsKey(key)) key: next[key],
    };
  }

  static String _waiting(TripWaitingNow? waiting) => waiting == null
      ? ''
      : [
          waiting.arrivedAt,
          waiting.freeUntil,
          waiting.noShowAt,
          waiting.awaySince,
          waiting.pausedSeconds,
          ...waiting.alerts.toList()..sort(),
        ].join('|');

  static String _stops(List<TripStopVisit>? visits) => [
    for (final (i, visit) in (visits ?? const <TripStopVisit>[]).indexed)
      if (visit.arrivedAt != null || visit.leftAt != null)
        [
          i,
          visit.arrivedAt,
          visit.leftAt,
          visit.awaySince,
          visit.pausedSeconds,
          visit.pauseCount,
        ].join('|'),
  ].join('/');
}
