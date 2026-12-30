import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail_legacy.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_page.dart';
import 'package:movera/widgets/map_control_button.dart';
import 'package:movera/widgets/owned_route_exit.dart';

export 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail_helpers.dart';

/// A past ride (Trip history → a trip). v0.18.226 P1c (owner 2026-12-16,
/// Rules mockups/receipts-2026-12-16/driver-trip-details-sv-v5-*): the page
/// is read from `GET /driver/trips/{tripId}/details` ([TripDetailsPage]); an
/// older server (404) and the demo build keep today's page
/// ([LegacyRideHistoryDetail]); offline / a server error shows a retry and
/// never the list record's exact places (owner Q1).
class DriverRideHistoryDetail extends StatefulWidget {
  const DriverRideHistoryDetail({
    super.key,
    required this.record,
    this.loadRideChecks,
    this.loadPath,
    this.loadTip,
    this.loadDetails,
    this.loadDetailsPath,
    this.now,
  });

  final TripHistoryRecord record;

  /// Ride checks of this trip; the ones saved on this phone by default.
  final Future<List<RideCheckRecord>> Function(String tripId)? loadRideChecks;

  /// The ride's route; [loadPastRidePath] by default.
  final Future<TripPath?> Function(TripHistoryRecord record)? loadPath;

  /// v0.18.10: reads a tip given after the trip (tests pass their own).
  final Future<String?> Function(TripHistoryRecord record)? loadTip;

  /// v0.18.226: the Trip details read; [loadDriverTripDetails] by default.
  final Future<TripDetailsResult> Function(String tripId)? loadDetails;

  /// v0.18.226: the masked /path for the new page (by trip id, never the
  /// list record's pins); [loadTripDetailsPath] by default.
  final Future<TripPath?> Function(String tripId)? loadDetailsPath;

  /// The clock for the call window (tests pass their own).
  final DateTime Function()? now;

  /// Share of the screen height the map takes (today's page).
  static const double mapShare = LegacyRideHistoryDetail.mapShare;

  @override
  State<DriverRideHistoryDetail> createState() =>
      _DriverRideHistoryDetailState();
}

class _DriverRideHistoryDetailState extends State<DriverRideHistoryDetail> {
  late Future<TripDetailsResult> _details = _demo
      ? Future.value(const TripDetailsUseLegacy())
      : _load();

  Future<TripDetailsResult> _load() =>
      (widget.loadDetails ?? loadDriverTripDetails)(widget.record.tripId);

  void _retry() {
    final next = _load();
    setState(() {
      _details = next;
    });
  }

  /// The demo build (no live API, no injected read): today's page at once,
  /// with no extra frame.
  bool get _demo =>
      widget.loadDetails == null && LiveDriverServices.instance?.api == null;

  @override
  Widget build(BuildContext context) => _demo
      ? _legacy()
      : FutureBuilder<TripDetailsResult>(
          future: _details,
          builder: (context, snapshot) => switch (snapshot.data) {
            TripDetailsLoaded(:final details) => TripDetailsPage(
              details: details,
              loadRideChecks: widget.loadRideChecks,
              loadPath: widget.loadDetailsPath,
              record: widget.record,
              now: widget.now,
            ),
            TripDetailsUseLegacy() => _legacy(),
            TripDetailsFailed() => _frame(failed: true),
            null => _frame(failed: false),
          },
        );

  Widget _legacy() => LegacyRideHistoryDetail(
    record: widget.record,
    loadRideChecks: widget.loadRideChecks,
    loadPath: widget.loadPath,
    loadTip: widget.loadTip,
  );

  /// The page frame while loading, or with the load error and a retry.
  Widget _frame({required bool failed}) {
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: MoveraTokens.of(context).surfaceRaised,
      body: Padding(
        padding: EdgeInsets.fromLTRB(20, safe.top + 8, 20, safe.bottom + 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MapControlButton(
              key: const ValueKey<String>('history-detail-back'),
              tooltip: tr.back,
              size: 48,
              onTap: () => popOwned(context),
              child: const Icon(Icons.arrow_back_rounded, size: 24),
            ),
            const Spacer(),
            Center(
              child: failed
                  ? Column(
                      key: const ValueKey<String>('trip-details-error'),
                      children: [
                        Text(
                          tr.tripDetailsCouldNotLoad,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: MoveraTokens.of(context).detailMuted,
                            fontSize: 14,
                          ),
                        ),
                        TextButton(
                          key: const ValueKey<String>('trip-details-retry'),
                          onPressed: _retry,
                          child: Text(tr.retry),
                        ),
                      ],
                    )
                  : const CircularProgressIndicator(
                      key: ValueKey<String>('trip-details-loading'),
                    ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}
