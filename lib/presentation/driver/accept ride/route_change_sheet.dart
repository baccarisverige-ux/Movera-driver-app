import 'package:movera/core/island/trip_island_controller.dart';
import 'package:movera/core/money/money.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/core/safety/ride_check.dart';

// The trip screen's part file reads the zone's on-trip settings with it.
export 'package:movera/core/admin/on_trip_config.dart';
export 'package:movera/core/admin/ride_check_admin_config.dart';

/// Contract v0.18.9 (owner G7 decision 3, `onTrip.routeChange`): the rider
/// asked for a new drop-off or other stops. The driver reads the new route
/// and the new earnings and answers Accept or Refuse before the time is up;
/// no answer keeps the old route (the server's `expired`).
class RouteChangeSheet extends StatefulWidget {
  const RouteChangeSheet({
    super.key,
    required this.change,
    required this.maxStops,
    required this.onAnswer,
    this.canRefuse = true,
    this.now = DateTime.now,
    this.driverTotal,
  });

  /// The new money as one number (earnings + pickup pay + bonus, G8 Q3),
  /// as the server sent it (`TripRouteChange.driverTotal`);
  /// null = the change's `driverEarnings`.
  final Money? driverTotal;

  final TripRouteChange change;

  /// `booking.maxStops` of the zone, shown next to the stop count.
  final int maxStops;

  /// `routeChange.driverCanRefuse`: off hides Refuse.
  final bool canRefuse;

  /// Accept (true) or Refuse (false); the sheet waits while it runs.
  final Future<void> Function(bool accept) onAnswer;
  final DateTime Function() now;

  @override
  State<RouteChangeSheet> createState() => _RouteChangeSheetState();
}

class _RouteChangeSheetState extends State<RouteChangeSheet> {
  Timer? _ticker;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _answer(bool accept) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onAnswer(accept);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final change = widget.change;
    final left = change.secondsLeft(widget.now().toUtc());
    // Price audit 2026-11-14 gap 16 (contract v0.18.89 §90): only the
    // server's `driverTotal` for the whole trip with the new route; the
    // change's `driverEarnings` alone leaves out the pickup pay and bonus,
    // and nothing is added on the phone. No number: the line is hidden.
    final earnings = widget.driverTotal ?? change.driverTotal;
    final difference = change.earningsDifference;
    final theme = Theme.of(context);
    return Material(
      key: const ValueKey<String>('route-change-sheet'),
      color: Colors.white,
      elevation: 12,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.alt_route_rounded, color: Color(0xFF146B45)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr.g7RouteAsk,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (change.dropoff case final drop?) ...[
              Text(
                tr.g7RouteNewDestination,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: Colors.black54,
                ),
              ),
              Text(
                drop.address ?? '',
                key: const ValueKey<String>('route-change-dropoff'),
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 6),
            ],
            for (final stop in change.stops)
              if (stop.address case final address?)
                Text('• $address', style: theme.textTheme.bodyMedium),
            Text(
              tr.g7RouteStops(change.stops.length, widget.maxStops),
              key: const ValueKey<String>('route-change-stops'),
              style: theme.textTheme.bodySmall?.copyWith(color: Colors.black54),
            ),
            if (earnings != null) ...[
              const SizedBox(height: 10),
              Text(
                tr.g7RouteEarnings(
                  earnings.formatted,
                  difference == null ? '' : signedMoneyLabel(difference),
                ),
                key: const ValueKey<String>('route-change-earnings'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF146B45),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              tr.g7RouteSecondsLeft(left),
              key: const ValueKey<String>('route-change-timer'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (widget.canRefuse) ...[
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey<String>('route-change-refuse'),
                      onPressed: _busy || left == 0
                          ? null
                          : () => unawaited(_answer(false)),
                      child: Text(tr.g7RouteRefuse),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    key: const ValueKey<String>('route-change-accept'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF146B45),
                    ),
                    onPressed: _busy || left == 0
                        ? null
                        : () => unawaited(_answer(true)),
                    child: Text(tr.g7RouteAccept),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Contract v0.18.9: the island's one line once the rider's route change
/// has an answer (accepted, refused, expired, withdrawn); null while it
/// still waits for the driver.
String? routeChangeIslandLine(TripRouteChange change) =>
    switch (change.status) {
      // Supervisor 2026-11-20 (owner Q4 "driver updates meter to app price"):
      // an accepted change also says the trip's new price, so the driver
      // sets the meter to it (existing words + the server's amount only).
      'accepted' => _withNewPrice(
        change.answeredBy == 'system'
            ? tr.g7RouteChanged
            : tr.g7RouteAcceptedIsland,
        change,
      ),
      'refused' => tr.g7RouteRefusedIsland,
      'expired' => tr.g7RouteExpiredIsland,
      'withdrawn' => tr.g7RouteWithdrawnIsland,
      _ => null,
    };

/// The picture beside [routeChangeIslandLine].
TripNews routeChangeNews(TripRouteChange change) => switch (change.status) {
  'accepted' when change.answeredBy != 'system' => TripNews.routeAccepted,
  'refused' => TripNews.routeRefused,
  'expired' => TripNews.unanswered,
  _ => TripNews.routeChanged,
};

String _withNewPrice(String line, TripRouteChange change) {
  final total = change.total;
  return total == null ? line : '$line · ${total.formatted}';
}

/// The waybill's "To" after a route change: the stops on the way, then the
/// drop-off ("Fridhemsplan → Brommaplan").
String waybillRouteLabel(String dropoff, List<String> stops) =>
    stops.isEmpty ? dropoff : [...stops, dropoff].join(' → ');

/// The places of a [waybillRouteLabel]: the stops, then the drop-off.
List<String> waybillRoutePlaces(String label) => label.split(' → ');

/// The card's trigger and reason line for the server's "Is everything OK?":
/// the contract's words. No number: the server sends none, and the zone's
/// setting is not what was measured (contract v0.18.233 `textsRule`).
(RideCheckTrigger, RideCheckReason) serverRideCheckReason(
  TripRideCheck check,
) => switch (check.trigger) {
  'off_route' => (
    RideCheckTrigger.offRoute,
    const RideCheckReason(RideCheckReasonKind.offRoute),
  ),
  'dropped_far' => (
    RideCheckTrigger.droppedFar,
    const RideCheckReason(RideCheckReasonKind.droppedFar),
  ),
  _ => (
    RideCheckTrigger.longStop,
    const RideCheckReason(RideCheckReasonKind.longStop),
  ),
};
