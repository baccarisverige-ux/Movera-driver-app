import 'dart:async';
import 'dart:math' as math;

import 'package:movera/presentation/driver/accept%20ride/guest_name_block.dart';
import 'package:movera/core/geo/compact_address.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:dotted_line/dotted_line.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/constants/appfontweight.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/geo/geo_point_maps.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/presentation/common/chat/call_window_gate.dart';
import 'package:movera/presentation/common/chat/trip_call.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/ride_check_history_entry.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/custom_text_widget.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/widgets/map_control_button.dart';
import 'package:movera/widgets/responsive_size.dart';
import 'package:movera/widgets/route_mark_pins.dart';
import 'package:movera/widgets/sizedbox_extention.dart';

import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail_helpers.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/button_label.dart';

/// v0.18.226 P1c (owner 2026-12-16): TODAY's past-ride page, moved here word for
/// word from history_detail.dart. It is shown when the server has no
/// `GET /driver/trips/{tripId}/details` (an older server, 404) and in the demo
/// build; the live page is trip_details_page.dart.
/// A past ride (owner 2026-10-29): the map stays fixed at the top (about
/// 40 % of the screen) with the whole route and the pickup and drop-off
/// pins; only the details below it scroll; back is always on the map.
class LegacyRideHistoryDetail extends StatefulWidget {
  const LegacyRideHistoryDetail({
    super.key,
    required this.record,
    this.loadRideChecks,
    this.loadPath,
    this.loadTip,
  });

  final TripHistoryRecord record;

  /// Ride checks of this trip; the ones saved on this phone by default.
  final Future<List<RideCheckRecord>> Function(String tripId)? loadRideChecks;

  /// The ride's route; [loadPastRidePath] by default.
  final Future<TripPath?> Function(TripHistoryRecord record)? loadPath;

  /// v0.18.10: reads a tip given after the trip (tests pass their own).
  final Future<String?> Function(TripHistoryRecord record)? loadTip;

  /// Share of the screen height the map takes.
  static const double mapShare = 0.4;

  @override
  State<LegacyRideHistoryDetail> createState() =>
      _LegacyRideHistoryDetailState();
}

class _LegacyRideHistoryDetailState extends State<LegacyRideHistoryDetail> {
  late final Future<TripPath?> _path = (widget.loadPath ?? loadPastRidePath)(
    widget.record,
  );

  TripHistoryRecord get _ride => widget.record;

  /// The server's tip, once read (a tip given after the trip).
  String? _serverTip;

  @override
  void initState() {
    super.initState();
    if (_ride.status == TripStatus.completed ||
        _ride.status == TripStatus.cancelledByRider) {
      (widget.loadTip ?? loadPastRideTip)(_ride).then((tip) {
        if (mounted && tip != null) setState(() => _serverTip = tip);
      });
    }
  }

  /// When the trip ended, in the driver's language; the saved words for
  /// an older record without a time.
  String get _when {
    final at = _ride.completedAt;
    return at == null
        ? _ride.whenLabel
        : '${DriverDates.numericDate(at)}, ${DriverDates.time(at)}';
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: MoveraTokens.of(context).surfaceRaised,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final mapHeight =
              constraints.maxHeight * LegacyRideHistoryDetail.mapShare;
          return Column(
            children: [
              SizedBox(
                key: const ValueKey<String>('history-detail-map'),
                height: mapHeight,
                width: double.infinity,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FutureBuilder<TripPath?>(
                        future: _path,
                        builder: (context, snapshot) => _PastRideMap(
                          path: snapshot.data,
                          topInset: safe.top + 56,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      top: safe.top + 8,
                      child: MapControlButton(
                        key: const ValueKey<String>('history-detail-back'),
                        tooltip: tr.back,
                        size: 48,
                        onTap: () => popOwned(context),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          // On the white map button in both modes.
                          color: MoveraTokens.light.detailInk,
                          size: 24,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      bottom: 12,
                      child: FutureBuilder<TripPath?>(
                        future: _path,
                        builder: (context, snapshot) =>
                            snapshot.connectionState == ConnectionState.done
                            ? _sourceChip(snapshot.data?.source)
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  key: const ValueKey<String>('history-detail-scroll'),
                  padding: EdgeInsets.only(bottom: safe.bottom + 24),
                  child: _details(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sourceChip(TripPathSource? source) {
    final text = switch (source) {
      TripPathSource.driven => tr.pastRideRouteDriven,
      TripPathSource.planned => tr.pastRidePlannedRoute,
      TripPathSource.pins || null => tr.pastRideRouteUnavailable,
    };
    return Container(
      key: const ValueKey<String>('history-route-source'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172027).withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        text,
        style: TextStyle(
          color: MoveraTokens.of(context).detailInk,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _divider() =>
      Container(height: 8, color: MoveraTokens.of(context).legacyDivider);

  Widget _details() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            screenHorizPadding,
            20,
            screenHorizPadding,
            16,
          ),
          child: _header(),
        ),
        // v0.18.113 BQ-S13 (owner "Keep call open for 1 hour but not chat"):
        // a trip that ended a short while ago can still call its rider,
        // until the server's callOpenUntil.
        if (_ride.status == TripStatus.completed)
          CallWindowGate(
            tripId: _ride.tripId,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                screenHorizPadding,
                0,
                screenHorizPadding,
                16,
              ),
              child: HeightOrMore(
                height: 48,
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const ValueKey<String>('history-call-rider'),
                  onPressed: () => callRider(
                    context,
                    tripId: _ride.tripId,
                    riderName: _ride.riderName,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MoveraTokens.of(context).detailInk,
                    side: BorderSide(
                      color: MoveraTokens.of(context).detailInk,
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.call),
                  label: ButtonLabel(
                    tr.callRider,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        _divider(),
        16.height,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenHorizPadding),
          child: _buildPickupDropSection(),
        ),
        16.height,
        _divider(),
        16.height,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenHorizPadding),
          child: _buildSummaryRows(context),
        ),
        16.height,
        _divider(),
        16.height,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenHorizPadding),
          child: RideCheckHistoryEntry(
            tripId: _ride.tripId,
            load: widget.loadRideChecks,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: screenHorizPadding),
          child: _buildMetaRows(),
        ),
      ],
    );
  }

  /// The ride's category icon, when it ended and how (owner 2026-10-29:
  /// no person photo).
  Widget _header() {
    final completed = _ride.status == TripStatus.completed;
    return Row(
      children: [
        Container(
          key: const ValueKey<String>('history-category-icon'),
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: MoveraTokens.of(context).detailTile,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: MoveraTokens.of(context).detailLine),
          ),
          padding: const EdgeInsets.all(8),
          child: SvgPicture.asset(
            rideCategoryIcon(_ride.category),
            colorFilter: ColorFilter.mode(
              MoveraTokens.of(context).detailInk,
              BlendMode.srcIn,
            ),
          ),
        ),
        14.width,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _when,
                style: TextStyle(
                  color: MoveraTokens.of(context).detailInk,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              6.height,
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    key: const ValueKey<String>('history-status'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: completed
                          ? MoveraTokens.of(context).legacyDoneFill
                          : MoveraTokens.of(context).detailTile,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      tripOutcomeText(_ride.status),
                      style: TextStyle(
                        color: completed
                            ? MoveraTokens.of(context).legacyDone
                            : MoveraTokens.of(context).detailInk,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    categoryNameText(_ride.category),
                    style: TextStyle(
                      color: MoveraTokens.of(context).detailMuted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPickupDropSection() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: ResSize.h * 92,
          child: Column(
            children: [
              5.height,
              Container(
                height: ResSize.h * 32,
                width: ResSize.w * 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: MoveraTokens.of(context).legacyTile,
                ),
                child: Center(
                  child: Image.asset(
                    AppAssets.locationFill,
                    height: ResSize.h * 20,
                  ),
                ),
              ),
              Expanded(
                child: DottedLine(
                  dashLength: 3,
                  dashGapLength: 3,
                  lineThickness: 1.4,
                  dashColor: MoveraTokens.of(context).textBlack,
                  direction: Axis.vertical,
                ),
              ),
              Container(
                height: ResSize.h * 32,
                width: ResSize.w * 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: MoveraTokens.of(context).legacyTile,
                ),
                child: Center(
                  child: Image.asset(AppAssets.arrowUp, height: ResSize.h * 16),
                ),
              ),
            ],
          ),
        ),
        12.width,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    text: tr.pickupFrom,
                    color: MoveraTokens.of(context).legacyLabel,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextWidget(
                          text: compactAddress(_ride.pickup),
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: MoveraTokens.of(context).legacyTitle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              18.height,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    text: tr.dropOffLocation,
                    color: MoveraTokens.of(context).legacyLabel,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextWidget(
                          text: compactAddress(_ride.dropoff),
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: MoveraTokens.of(context).legacyTitle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value, {bool paymentIcon = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextWidget(
            text: label,
            color: MoveraTokens.of(context).legacySubtitle,
            fontSize: 16,
            fontWeight: fwBold,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            children: [
              if (paymentIcon && value != '—') ...[
                Image.asset(
                  AppAssets.wallet2,
                  color: MoveraTokens.of(context).legacyTitle,
                  height: 22,
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: TextWidget(
                  text: value,
                  color: MoveraTokens.of(context).legacyTitle,
                  textAlign: TextAlign.end,
                  fontSize: 16,
                  fontWeight: fwBold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryRows(BuildContext context) {
    // A trip that did not complete earned nothing and no bonus (as the
    // list shows it); its record keeps only the quoted pay.
    final completed = _ride.status == TripStatus.completed;
    return Column(
      children: [
        // D6 (v0.18.205): the guest picked up, with "Guest of <holder>".
        if (_ride.guestName case final guest?) ...[
          Row(
            key: const ValueKey<String>('history-guest-row'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextWidget(
                  text: tr.passenger,
                  color: MoveraTokens.of(context).legacySubtitle,
                  fontSize: 16,
                  fontWeight: fwBold,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GuestNameBlock(
                  guestName: guest,
                  holderName: _ride.riderName,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  textAlign: TextAlign.end,
                  nameStyle: TextStyle(
                    color: MoveraTokens.of(context).legacyTitle,
                    fontSize: 16,
                    fontWeight: fwBold,
                  ),
                ),
              ),
            ],
          ),
          16.height,
        ],
        // The driver's own money (owner decision 2026-10-26), or a cancel
        // or no-show fee the driver earned (driver-r5-13).
        _detailRow(
          tr.yourEarnings,
          completed ? _ride.fare : _ride.feeEarned ?? '—',
        ),
        16.height,
        _detailRow(tr.tip, _serverTip ?? _ride.tip),
        16.height,
        _detailRow(
          tr.paymentMethod,
          paymentMethodText(_ride.paymentMethod),
          paymentIcon: true,
        ),
        // v0.18.223 (cardPayments.driverApp): a card / Apple Pay / Google
        // Pay ride says nothing was to be collected.
        if (_ride.paidByCard) ...[
          8.height,
          Align(
            alignment: Alignment.centerRight,
            child: TextWidget(
              key: const ValueKey<String>('history-detail-paid-by-card'),
              text: tr.paidByCardCollectNothing,
              color: MoveraTokens.of(context).detailGreen,
              textAlign: TextAlign.end,
              fontSize: 14,
              fontWeight: fwBold,
            ),
          ),
        ],
        16.height,
        _detailRow(tr.rideType, categoryNameText(_ride.category)),
        // Q23 / R8-4: on a cash trip, the cash the driver collected and
        // the balance: earnings − cash, owed by (−) or to (+) the driver,
        // settled in the next payout.
        // Price audit 2026-11-14 gap 13: live, the balance is the server's
        // `owedToMovera` only; without it just the cash collected.
        if (_ride.cashBalance == null &&
            completed &&
            _ride.paidByCash &&
            _ride.cashCollected != null) ...[
          16.height,
          _detailRow(
            tr.cashCollected,
            Money.parseLabel(_ride.cashCollected!)?.formatted ??
                _ride.cashCollected!,
          ),
        ],
        if (_ride.cashBalance case final cash?) ...[
          16.height,
          _detailRow(tr.cashCollected, cash.cashCollected.formatted),
          16.height,
          KeyedSubtree(
            key: const ValueKey<String>('history-cash-balance'),
            child: _detailRow(cash.directionLabel, cash.signedLabel),
          ),
          8.height,
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              // driver-r5-34: a zero balance means the cash matched the
              // driver's earnings (the record's fare, owner decision
              // 2026-10-26), never a rider's fare.
              cash.balance.minorUnits != 0
                  ? tr.settledInYourNextPayout
                  : tr.cashMatchedYourEarnings,
              key: const ValueKey<String>('history-owed-note'),
              style: TextStyle(
                color: MoveraTokens.of(context).legacyNote,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMetaRows() {
    final outcome = _ride.status == TripStatus.completed
        ? tr.rideCompletedOn
        : tripOutcomeText(_ride.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _detailRow(tr.tripId, _ride.tripId),
        20.height,
        _detailRow(outcome, _when),
      ],
    );
  }
}

/// The past ride's map: the route line in the Movera route colours, the
/// Movera pickup and drop-off pins, fitted to the whole route. It does not
/// move with a finger: the screen around it stays put.
class _PastRideMap extends StatefulWidget {
  const _PastRideMap({required this.path, required this.topInset});

  final TripPath? path;

  /// Room the back button takes at the top.
  final double topInset;

  @override
  State<_PastRideMap> createState() => _PastRideMapState();
}

class _PastRideMapState extends State<_PastRideMap> {
  static const LatLng _stockholm = LatLng(59.3293, 18.0686);
  GoogleMapController? _controller;
  Set<Marker> _markers = const {};
  Timer? _fitTimer;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_buildMarkers());
  }

  @override
  void didUpdateWidget(covariant _PastRideMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      unawaited(_buildMarkers());
      _fit();
    }
  }

  @override
  void dispose() {
    _generation++;
    _fitTimer?.cancel();
    super.dispose();
  }

  Future<void> _buildMarkers() async {
    final generation = ++_generation;
    final path = widget.path;
    if (path == null) return;
    Future<Marker> pin(String id, GeoPoint at, RouteMarkKind kind) async {
      BitmapDescriptor icon;
      try {
        icon = await RouteMarkPins.pin(kind);
      } catch (_) {
        icon = BitmapDescriptor.defaultMarker;
      }
      return Marker(
        markerId: MarkerId(id),
        position: at.toLatLng(),
        icon: icon,
        anchor: RouteMarkPins.pinAnchor,
        zIndexInt: kind == RouteMarkKind.stop ? 1 : 2,
      );
    }

    final markers = <Marker>{
      await pin('history-pickup', path.pickup, RouteMarkKind.pickup),
      for (var i = 0; i < path.stops.length; i++)
        await pin('history-stop-$i', path.stops[i], RouteMarkKind.stop),
      await pin('history-dropoff', path.dropoff, RouteMarkKind.dropoff),
    };
    if (mounted && generation == _generation) {
      setState(() => _markers = markers);
    }
  }

  LatLngBounds? _bounds() {
    final points = widget.path?.extent;
    if (points == null || points.isEmpty) return null;
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final p in points) {
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
    }
    return LatLngBounds(
      southwest: LatLng(south, west),
      northeast: LatLng(north, east),
    );
  }

  void _fit() {
    final controller = _controller;
    final bounds = _bounds();
    if (controller == null || bounds == null) return;
    // Let the map lay out first: fitting a map of no size throws.
    _fitTimer?.cancel();
    _fitTimer = Timer(const Duration(milliseconds: 250), () async {
      if (!mounted) return;
      try {
        await controller.moveCamera(CameraUpdate.newLatLngBounds(bounds, 48));
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.path;
    final bounds = _bounds();
    return CustomGoogleMap(
      initialPosition: CameraPosition(
        target: bounds == null
            ? _stockholm
            : LatLng(
                (bounds.southwest.latitude + bounds.northeast.latitude) / 2,
                (bounds.southwest.longitude + bounds.northeast.longitude) / 2,
              ),
        zoom: 12,
      ),
      markers: _markers,
      polylines: path == null || path.points.length < 2
          ? const <Polyline>{}
          : DriverRouteStyle.polylines(
              id: 'history-route',
              points: [for (final p in path.points) p.toLatLng()],
              zoom: 12,
            ),
      padding: EdgeInsets.only(top: widget.topInset, bottom: 48),
      myLocationEnabled: false,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: false,
      scrollGesturesEnabled: false,
      zoomGesturesEnabled: false,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      webCameraControlEnabled: false,
      // TestFlight 123: the map built again (day / night with a Map ID).
      onMapGone: () => _controller = null,
      onMapCreated: (controller) {
        _controller = controller;
        _fit();
      },
    );
  }
}
