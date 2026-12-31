import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/styles/movera_map_palette.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/geo/geo_point_maps.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/widgets/route_mark_pins.dart';

/// v0.18.226 P1c (owner 2026-12-16, v5 pictures): the Trip details map card.
/// Pins come from the server's masked places (or its masked /path), never
/// from the list record (owner Q1). Chip top right: the line's source (Q8:
/// driven / planned / unavailable). Band at the bottom: "17 min • 11,1 km",
/// or "Ingen resa" when the pickup never happened (dashed grey line).
class TripDetailsMapCard extends StatelessWidget {
  const TripDetailsMapCard({
    super.key,
    required this.details,
    required this.path,
  });

  final DriverTripDetails details;

  /// The server's /path answer for this trip, once read (null: none).
  final Future<TripPath?> path;

  static const double height = 210;

  /// The band's text, or null when there is nothing to show.
  static String? bandText(DriverTripDetails d) {
    if (!d.pickedUp) return tr.tripDetailsNoRide;
    final parts = [
      if (d.durationSeconds case final s?)
        tr.tripDetailsMinutes((s / 60).round()),
      // The picture's "11,1 km": one decimal, in the driver's language.
      if (d.distanceMeters case final m?)
        '${NumberFormat('0.0', tr.localeName).format(m / 1000)} km',
    ];
    return parts.isEmpty ? null : parts.join('  •  ');
  }

  /// The chip's text for the line's source.
  static String chipText(TripPath? path) => switch (path?.source) {
    TripPathSource.driven => tr.pastRideRouteDriven,
    TripPathSource.planned => tr.pastRidePlannedRoute,
    TripPathSource.pins || null => tr.pastRideRouteUnavailable,
  };

  /// The route source pill ("Route not available", ...).
  Widget _sourcePill(
    BuildContext context,
    TripPath? line, {
    required bool large,
  }) {
    final style = TextStyle(
      color: MoveraTokens.of(context).detailInk,
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
    );
    return Container(
      key: const ValueKey<String>('trip-details-route-source'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: BorderRadius.circular(20),
      ),
      child: large
          ? KeepWordsText(
              chipText(line),
              textAlign: TextAlign.center,
              style: style,
            )
          : Text(chipText(line), style: style),
    );
  }

  @override
  Widget build(BuildContext context) {
    final band = bandText(details);
    return ClipRRect(
      key: const ValueKey<String>('trip-details-map'),
      // The new design (wall3 13): the map from edge to edge.
      borderRadius: BorderRadius.zero,
      child: Container(
        height: height,
        width: double.infinity,
        // The card's colour until the map tiles are drawn (dark mode G7:
        // the night map's land, as G3).
        color: Theme.of(context).brightness == Brightness.dark
            ? MoveraMapPalette.nightLand
            : const Color(0xFFECEEEA),
        child: FutureBuilder<TripPath?>(
          future: path,
          builder: (context, snapshot) {
            final line = snapshot.data;
            return Stack(
              children: [
                Positioned.fill(
                  child: _TripDetailsMap(
                    details: details,
                    path: line,
                    dashed: !details.pickedUp,
                  ),
                ),
                if (snapshot.connectionState == ConnectionState.done)
                  // Job 35 (H2): from text 1.6 the pill keeps inside the map,
                  // 12 from both sides, and its words wrap whole.
                  isLargeText(context)
                      ? Positioned(
                          left: 12,
                          right: 12,
                          top: 12,
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: _sourcePill(context, line, large: true),
                          ),
                        )
                      : Positioned(
                          right: 12,
                          top: 12,
                          child: _sourcePill(context, line, large: false),
                        ),
                if (band != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                        // Job 35: from text 1.6 the band grows with its
                        // words.
                        child: Container(
                          height: isLargeText(context) ? null : 36,
                          constraints: isLargeText(context)
                              ? const BoxConstraints(minHeight: 36)
                              : null,
                          color: MoveraTokens.of(
                            context,
                          ).surfaceRaised.withValues(alpha: 0.72),
                          alignment: Alignment.center,
                          child: KeepWordsText(
                            band,
                            textAlign: TextAlign.center,
                            textKey: const ValueKey<String>(
                              'trip-details-band',
                            ),
                            style: TextStyle(
                              color: MoveraTokens.of(context).detailInk,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The map: fixed (no finger moves it), fitted to the line and the pins.
class _TripDetailsMap extends StatefulWidget {
  const _TripDetailsMap({
    required this.details,
    required this.path,
    required this.dashed,
  });

  final DriverTripDetails details;
  final TripPath? path;
  final bool dashed;

  @override
  State<_TripDetailsMap> createState() => _TripDetailsMapState();
}

class _TripDetailsMapState extends State<_TripDetailsMap> {
  static const LatLng _stockholm = LatLng(59.3293, 18.0686);
  GoogleMapController? _controller;
  Set<Marker> _markers = const {};
  Timer? _fitTimer;
  int _generation = 0;

  /// The pins: the masked /path pins, else the masked places of the page.
  GeoPoint? get _pickup => widget.path?.pickup ?? widget.details.pickup.point;
  GeoPoint? get _dropoff =>
      widget.path?.dropoff ?? widget.details.dropoff.point;

  List<GeoPoint> get _extent => [
    ?_pickup,
    for (final s in widget.details.stops) ?s.point,
    ...?widget.path?.points,
    ?_dropoff,
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_buildMarkers());
  }

  @override
  void didUpdateWidget(covariant _TripDetailsMap oldWidget) {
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
      );
    }

    final markers = <Marker>{
      if (_pickup case final p?)
        await pin('trip-details-pickup', p, RouteMarkKind.pickup),
      if (_dropoff case final p?)
        await pin('trip-details-dropoff', p, RouteMarkKind.dropoff),
    };
    if (mounted && generation == _generation) {
      setState(() => _markers = markers);
    }
  }

  LatLngBounds? _bounds() {
    final points = _extent;
    if (points.isEmpty) return null;
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final p in points) {
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
    }
    // L-RIDES-CARD-MAP-TOO-CLOSE (as the rider's Activity map): the same
    // address at both ends made a box of a few metres, and the fit zoomed
    // in until the map was one grey band. The box is at least
    // [tripMapMinSpanMetres] each way, around its own centre.
    const metresPerDegree = 111320.0;
    final midLat = (south + north) / 2;
    final minLat = tripMapMinSpanMetres / metresPerDegree;
    final cos = math.cos(midLat * math.pi / 180).abs();
    final minLng =
        tripMapMinSpanMetres / (metresPerDegree * math.max(cos, 0.01));
    if (north - south < minLat) {
      south = midLat - minLat / 2;
      north = midLat + minLat / 2;
    }
    if (east - west < minLng) {
      final midLng = (west + east) / 2;
      west = midLng - minLng / 2;
      east = midLng + minLng / 2;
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
    _fitTimer?.cancel();
    _fitTimer = Timer(const Duration(milliseconds: 250), () async {
      if (!mounted) return;
      try {
        await controller.moveCamera(CameraUpdate.newLatLngBounds(bounds, 40));
      } catch (_) {}
    });
  }

  Set<Polyline> _lines() {
    final points = widget.path?.points ?? const <GeoPoint>[];
    if (points.length < 2) return const <Polyline>{};
    final latLngs = [for (final p in points) p.toLatLng()];
    if (widget.dashed) {
      return {
        Polyline(
          polylineId: const PolylineId('trip-details-route'),
          points: latLngs,
          color: const Color(0xFF9AA1A6),
          width: 4,
          patterns: [PatternItem.dash(12), PatternItem.gap(8)],
        ),
      };
    }
    return DriverRouteStyle.polylines(
      id: 'trip-details-route',
      points: latLngs,
      zoom: 12,
    );
  }

  @override
  Widget build(BuildContext context) {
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
      polylines: _lines(),
      padding: const EdgeInsets.only(top: 40, bottom: 36),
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

/// The trip page map's lowest width, each way (L-RIDES-CARD-MAP-TOO-CLOSE):
/// a street or two around the address of a very short ride.
const double tripMapMinSpanMetres = 300;
