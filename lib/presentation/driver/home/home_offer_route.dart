part of 'home.dart';

// R11-7: a Radar or Exclusive offer on Home shows its whole route, pickup
// to drop-off (no drive to the pickup), fitted between the top island and
// the top of the offer card or deck. The fit follows the card's height.
// A reservation request shows its route the same way, above its sheet,
// with clock times on the pins; so does the Exclusive offer, above the
// same sheet, with minutes on the pins.

/// What the offer route needs to re-fit: the card heights and the points.
class _OfferRouteFrame {
  /// Measured heights of the Radar deck and the Exclusive sheet (its orb
  /// included).
  double? deckHeight;
  double? exclusiveHeight;

  /// Measured height of the reservation sheet, its orb included.
  double? reservationHeight;

  /// Pickup, drop-off, the stops and the road between them.
  List<LatLng> framing = const <LatLng>[];
  Timer? refit;

  /// The pins' chip texts, so the fit leaves room for the chips.
  String? pickupLabel;
  String? dropoffLabel;

  /// The camera this offer's route was last fitted to; null until the
  /// first fit of a new offer (which takes the map over).
  RouteCameraFit? fitted;

  /// The camera stands at [fitted]; false while it is on its way, or when
  /// it was stopped there.
  bool arrived = false;

  /// Pickup, stops and drop-off of the trip on the map.
  List<LatLng> via = const <LatLng>[];

  /// The free side of each pill, and the ones its pin was painted with.
  OfferPillSides sides = OfferPillPlaces.usual;
  OfferPillSides painted = OfferPillPlaces.usual;

  /// R14-2: the road the line motion runs along, and its clock.
  List<GeoPoint> road = const <GeoPoint>[];
  Timer? line;
  final Stopwatch lineClock = Stopwatch();
  OfferLinePhase? linePhase;

  /// The bright band moving along the line; only the map listens to it.
  final ValueNotifier<Set<Polyline>> flowLine = ValueNotifier<Set<Polyline>>(
    const <Polyline>{},
  );

  /// Stops the motion (offer gone, app hidden); the line stays dark.
  void stopLine() {
    line?.cancel();
    line = null;
    lineClock
      ..stop()
      ..reset();
    linePhase = null;
    if (flowLine.value.isNotEmpty) {
      flowLine.value = const <Polyline>{};
    }
  }

  void dispose() {
    refit?.cancel();
    line?.cancel();
    flowLine.dispose();
  }
}

/// The animation's beat: ~30 a second at most (light on web).
const Duration _lineTick = Duration(milliseconds: 33);

/// How far the Home map rises with the sheet, as a part of its way.
const double _homeMapShare = 0.3;

/// Google's logo: about this wide, this far inside the padded corner. Google
/// draws it; it cannot be measured.
const double _logoWidth = 62;
const double _logoInset = 5;
const double _radarGap = 4;

/// Closed Home's logo (phone; Google's free space: 10 around, 5 under it):
/// 19 pt lower than on the other maps (owner 24 Dec), and since the Safety
/// button left its side, 16 pt from the left edge (owner 26 Dec).
const double _logoLower = 19;

/// The camera's own number (MapOverlayInsets.forHome) is 64.
const double _logoMoreLeft = 64 - (HomeIslandLook.side - _logoInset);

/// Web: the logo at the same place, its legal text above the buttons on the
/// right until the sheet takes both along.
const _webHomeLegal = WebMapLegal(
  logoLeft: HomeIslandLook.side,
  textAbove: 36,
  textFloor: HomeMapButtonLayout.reasonBottom,
);

extension _HomeOfferRoute on _DriverHomeState {
  /// R14-1: the pins with their minutes, pickup = the drive there,
  /// drop-off = the trip's own length, and a circle on each stop.
  Future<Set<Marker>> _offerRouteMarkers(_HomeDirectOffer offer) => _routePins(
    offer.pickupPosition,
    offer.dropoffPosition,
    OfferRouteMarks.minutes(offer.pickupMinutes),
    OfferRouteMarks.minutes(offer.tripMinutes),
    stops: [for (final stop in offer.stops) stop.point.toLatLng()],
  );

  /// "Pickup" and "Drop-off" pins with [pickupValue] and [dropoffValue]
  /// (clock times or minutes) and a small circle on each of [stops].
  Future<Set<Marker>> _routePins(
    LatLng pickup,
    LatLng dropoff,
    String pickupValue,
    String dropoffValue, {
    List<LatLng> stops = const <LatLng>[],
  }) {
    final sides = _offerRouteFrame.painted = _offerRouteFrame.sides;
    return OfferRouteMarks.markers(
      pickup: pickup,
      dropoff: dropoff,
      pickupValue: pickupValue,
      dropoffValue: dropoffValue,
      stops: stops,
      pickupSide: sides.pickup,
      dropoffSide: sides.dropoff,
    );
  }

  /// The pins again with their pills on the sides that are free now.
  Future<void> _turnPills() async {
    final frame = _offerRouteFrame;
    final sides = frame.sides;
    final (pickup, dropoff) = (frame.pickupLabel, frame.dropoffLabel);
    if (sides == frame.painted ||
        _directOfferRouteMarkers.isEmpty ||
        pickup == null ||
        dropoff == null) {
      return;
    }
    frame.painted = sides;
    final generation = _mapPreviews.current;
    final pins = {
      for (final pin in await _routePins(
        frame.via.first,
        frame.via.last,
        pickup,
        dropoff,
        stops: frame.via.sublist(1, frame.via.length - 1),
      ))
        pin.markerId: pin,
    };
    if (!mounted ||
        !_mapPreviews.owns(generation) ||
        frame.painted != sides ||
        !_isDirectOfferRoutePreview) {
      return;
    }
    _rebuild(() {
      _directOfferRouteMarkers = {
        for (final marker in _directOfferRouteMarkers)
          pins[marker.markerId] ?? marker,
      };
    });
  }

  /// The road pickup → each stop → drop-off, one leg per stop, so the
  /// line passes the stops' circles.
  Future<List<LatLng>> _offerRoad(
    LatLng pickup,
    List<LatLng> stops,
    LatLng dropoff,
  ) async {
    final via = [pickup, ...stops, dropoff];
    final legs = await Future.wait([
      for (var i = 1; i < via.length; i++)
        _roadRouteService.drivingRoute(
          origin: GeoPointMaps.fromLatLng(via[i - 1]),
          destination: GeoPointMaps.fromLatLng(via[i]),
        ),
    ]);
    // route-eta-2026-12-01 (review): any leg without real road geometry
    // (approximate / two points) means no line at all, never the stops
    // joined straight.
    if (legs.any((leg) => leg.approximate || leg.points.length <= 2)) {
      return const <LatLng>[];
    }
    final road = <LatLng>[];
    for (final leg in legs) {
      final points = leg.latLngPoints;
      road.addAll(
        road.isNotEmpty && points.isNotEmpty && points.first == road.last
            ? points.skip(1)
            : points,
      );
    }
    return _offerRoutePoints(pickup, dropoff, road);
  }

  /// The trip's road, pinned to the exact pickup and drop-off.
  List<LatLng> _offerRoutePoints(
    LatLng pickup,
    LatLng dropoff,
    List<LatLng> road,
  ) {
    if (road.isEmpty) {
      return const <LatLng>[];
    }
    return <LatLng>[
      if (road.first != pickup) pickup,
      ...road,
      if (road.last != dropoff) dropoff,
    ];
  }

  /// How much of the map's bottom the offer card or deck covers; null
  /// before it has been measured.
  double? _offerCardObscured() {
    if (_reservation.routeId != null) {
      return _offerRouteFrame.reservationHeight ??
          HomeReservationSheet.usualHeight(context);
    }
    if (_outsideRadarOffer != null) {
      return _offerRouteFrame.exclusiveHeight ??
          ExclusiveRequestSheet.usualHeight(context);
    }
    final deck = _offerRouteFrame.deckHeight;
    if (deck == null || _radarHomeOffers.isEmpty) {
      return null;
    }
    // The front sheet and the edges behind it.
    return deck + RadarOfferDeck.edgesOf(_radarHomeOffers.length);
  }

  EdgeInsets _homeMapPadding(BuildContext context) =>
      _homeMapInsets(context).edgeInsets;

  /// Insets for the Home map; with an offer up the top clears the island.
  MapOverlayInsets _homeMapInsets(BuildContext context) =>
      MapOverlayInsets.forHome(
        safeTop: _homeTop,
        obscuredBottom: _HomeMapSheet(this)._homeMapObscuredBottom(context),
        hasTopBanner:
            _isDirectOfferRoutePreview ||
            _radarHomeOffers.isNotEmpty ||
            _outsideRadarOffer != null,
      );

  /// Job 18 (owner 2026-12-22): the Google logo goes with the sheet. The
  /// same change on top and bottom keeps the map's centre; the camera sums
  /// keep [_homeMapInsets]. An offer's card stands higher than the sheet.
  SheetMapPlace _homeMapPlace() {
    // On the phone, closed Home's logo rests lower and at the left edge
    // ([_logoLower], [_logoMoreLeft]); the same change on both sides keeps
    // the map's centre, and the camera sums keep [_homeMapInsets]. Only
    // where it then still rests beside the radar (Google's free space comes
    // first).
    // The web page keeps its own numbers (_webHomeLegal).
    final insets = _homeMapInsets(context).edgeInsets;
    final screen = MediaQuery.sizeOf(context);
    final pixel = MediaQuery.devicePixelRatioOf(context);
    final web = SheetMapRule.onWebPage;
    double over(double left) => _logoOverRadar(
      screen.width,
      web ? _webHomeLegal.logoLeft - _logoInset : left,
      // Google's web logo, and the free space it asks for.
      logoWidth: web ? 66 : _logoWidth,
      gap: web ? 10 : _radarGap,
    );
    final logoMoved = !web && over(insets.left - _logoMoreLeft) == 0;
    final rest = logoMoved
        ? insets -
              const EdgeInsets.symmetric(
                horizontal: _logoMoreLeft,
                vertical: _logoLower,
              )
        : insets;
    EdgeInsets above(double sheet) =>
        rest +
        EdgeInsets.symmetric(
          vertical:
              (math.max(0.0, sheet - rest.bottom) * pixel).roundToDouble() /
              pixel,
        );
    final low =
        MoveraSheetMetrics.collapsedHeight +
        18 -
        (logoMoved ? _logoLower : 0) +
        over(rest.left);
    if (!SheetMapRule.logoFollowsSheet) return (padding: above(low), lift: 0);
    final way =
        _HomeMapSheet(this)._homeExpandedHeight(context) -
        MoveraSheetMetrics.collapsedHeight;
    final rise = _panelSlidePosition.value * way;
    // The sheet package moves the whole body by this much already.
    final moved = rise * _homeMapShare;
    if (SheetMapRule.onWebPage) {
      // The page moves Google's elements on the map itself: no other lift.
      return (
        padding: above(low + rise - moved).copyWith(top: _homeTop + moved),
        lift: 0,
      );
    }
    final lift = SheetMapRule.lift(
      rise,
      room: screen.height - above(low).vertical,
      share: _homeMapShare,
    );
    return (padding: above(low + rise - lift), lift: lift - moved);
  }

  /// How much higher the logo rests so that it stays [gap] off the
  /// round radar: 0 where the screen has room for it beside the radar.
  static double _logoOverRadar(
    double width,
    double left, {
    required double logoWidth,
    required double gap,
  }) {
    final reach = HomeOfferSheet.orbSize / 2 + gap;
    // The radar's middle over the screen's foot (its slot: 50 under the
    // closed sheet's edge), and the logo's foot at its usual place.
    const middle =
        MoveraSheetMetrics.collapsedHeight - 50 + HomeOfferSheet.orbSize / 2;
    const foot = MoveraSheetMetrics.collapsedHeight + 18 + _logoInset;
    final aside = width / 2 - (left + _logoInset + logoWidth);
    if (aside >= reach) return 0;
    final top = aside <= 0 ? reach : math.sqrt(reach * reach - aside * aside);
    return math.max(0, middle + top - foot);
  }

  Widget _homeMapUnderSheet(SheetMapBuilder map) => SheetMapFrame(
    sheet: _panelSlidePosition,
    place: _homeMapPlace,
    builder: map,
  );

  /// An offer whose route belongs on the map is on screen right now.
  bool get _offerOnScreen =>
      _isDirectOfferRoutePreview &&
      (_outsideRadarOffer != null ||
          _radarHomeOffers.isNotEmpty ||
          _reservation.routeId != null);

  /// The map between the island and the top of the card, sheet or orb.
  Rect _offerFreeArea(Size size, MapOverlayInsets insets) => Rect.fromLTRB(
    16,
    insets.top + 12,
    size.width - 16,
    size.height - insets.bottom - 6,
  );

  /// Everything of the route the camera must show: the road, the stops'
  /// circles and both pins with their bubbles.
  List<RouteFitPoint> _offerFitPoints(OfferPillSides sides) {
    final frame = _offerRouteFrame;
    final points = frame.framing;
    RouteFitPoint pin(LatLng at, RouteMarkKind kind, String? label) {
      final point = GeoPointMaps.fromLatLng(at);
      if (label == null) {
        return RouteFitPoint(point, left: 17, right: 17, up: 17, down: 17);
      }
      final side = kind == RouteMarkKind.pickup ? sides.pickup : sides.dropoff;
      final size = OfferRouteMarks.pinSize(kind, label, side);
      final anchor = OfferRouteMarks.pinAnchor(kind, label, side);
      return RouteFitPoint(
        point,
        left: size.width * anchor.dx,
        right: size.width * (1 - anchor.dx),
        up: size.height * anchor.dy,
        down: size.height * (1 - anchor.dy),
      );
    }

    return [
      for (var i = 0; i < points.length; i++)
        i == 0
            ? pin(points[0], RouteMarkKind.pickup, frame.pickupLabel)
            : i == 1
            ? pin(points[1], RouteMarkKind.dropoff, frame.dropoffLabel)
            : RouteFitPoint(
                GeoPointMaps.fromLatLng(points[i]),
                left: 12,
                right: 12,
                up: 12,
                down: 12,
              ),
    ];
  }

  /// Fits the whole route (road, stops, pins and chips) into the free map
  /// above the sheet and its orb. The first fit of an offer takes the map
  /// over; later ones (road loaded, sheet measured) only correct it, and
  /// never once the driver moved the map.
  Future<void> _fitOfferRoute() async {
    final frame = _offerRouteFrame;
    // Hidden, the camera does not move: [_resumeHomeUpdates] fits it then.
    if (!mounted ||
        !_liveVisible ||
        !_isDirectOfferRoutePreview ||
        frame.framing.isEmpty) {
      return;
    }
    final size = MediaQuery.sizeOf(context);
    final insets = _homeMapInsets(context);
    RouteCameraFit? fitOf(OfferPillSides sides) => fitRouteCamera(
      points: _offerFitPoints(sides),
      free: _offerFreeArea(size, insets),
      // Web maps ignore padding: the target is the view's middle.
      targetAt: kIsWeb
          ? size.center(Offset.zero)
          : insets.edgeInsets.deflateRect(Offset.zero & size).center,
    );
    if ((frame.pickupLabel, frame.dropoffLabel) case (
      final pickup?,
      final dropoff?,
    ) when frame.via.length >= 2) {
      final via = frame.via.map(GeoPointMaps.fromLatLng).toList();
      frame.sides = OfferPillPlaces.choose(
        now: frame.sides,
        pickup: via.first,
        dropoff: via.last,
        pickupValue: pickup,
        dropoffValue: dropoff,
        road: frame.road,
        stops: via.sublist(1, via.length - 1),
        fitOf: fitOf,
      );
      unawaited(_turnPills());
    }
    final fit = fitOf(frame.sides);
    if (fit == null) {
      return;
    }
    final last = frame.fitted;
    if (last != null &&
        ((frame.arrived && fit.closeTo(last)) ||
            _camera.mode == DriverCameraMode.browsing)) {
      return;
    }
    frame
      ..fitted = fit
      ..arrived = false;
    final arrived = await _camera.previewFit(
      fit,
      points: frame.framing.map(GeoPointMaps.fromLatLng).toList(),
      // The shortest inset until job 18 moved the left one.
      padding: math.min(36, insets.boundsPadding),
      takeOver: last == null,
    );
    // A newer fit answers for itself.
    if (identical(frame.fitted, fit)) frame.arrived = arrived;
  }

  /// Draws [road] with its motion, and fits the map to it.
  Future<void> _drawOfferRoad(List<LatLng> road) async {
    final frame = _offerRouteFrame;
    if (road.length >= 2) {
      _rebuild(() {
        _directOfferRoutePolylines = OfferRouteLine.polylines(road);
      });
      _startRouteLine(road);
      final via = frame.via;
      frame.framing = [
        ...MapPreviewGeneration.framingPoints(via.first, via.last, road),
        ...via.sublist(1, via.length - 1),
      ];
    }
    await _fitOfferRoute();
  }

  /// The dispatch list changed. An offer on the map that came without its
  /// road gets it when a newer one brings it; nothing is asked for.
  void _offerRoadCame() {
    final via = _offerRouteFrame.via;
    if (!mounted ||
        !_isDirectOfferRoutePreview ||
        _directOfferRoutePolylines.isNotEmpty ||
        via.length < 2) {
      return;
    }
    for (var i = 1; i < via.length; i++) {
      if (OfferRoutes.leg(
            GeoPointMaps.fromLatLng(via[i - 1]),
            GeoPointMaps.fromLatLng(via[i]),
          ) ==
          null) {
        return;
      }
    }
    final generation = _mapPreviews.current;
    unawaited(
      _offerRoad(via.first, via.sublist(1, via.length - 1), via.last).then((
        road,
      ) async {
        if (mounted &&
            _mapPreviews.owns(generation) &&
            _isDirectOfferRoutePreview) {
          await _drawOfferRoad(road);
        }
      }),
    );
  }

  /// R14-2: the black-and-white line animation along [road] (see
  /// [OfferRouteLine]), again and again while the offer is up. None with
  /// reduced motion or while Home is hidden: the line stays black.
  void _startRouteLine(List<LatLng> road) {
    final frame = _offerRouteFrame..stopLine();
    if (road.length >= 2) {
      frame.road = road.map(GeoPointMaps.fromLatLng).toList();
    }
    _resumeRouteLine();
  }

  /// Runs the line animation again (Home shown again) when an offer's
  /// road is on the map.
  void _resumeRouteLine() {
    final frame = _offerRouteFrame;
    if (!mounted ||
        frame.line != null ||
        frame.road.length < 2 ||
        !_liveVisible ||
        !_offerOnScreen ||
        _directOfferRoutePolylines.isEmpty ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    frame.lineClock.start();
    void tick() {
      if (!mounted ||
          !_offerOnScreen ||
          !_liveVisible ||
          _directOfferRoutePolylines.isEmpty ||
          MediaQuery.disableAnimationsOf(context)) {
        frame.stopLine();
        return;
      }
      final phase = OfferRouteLine.phaseAt(frame.lineClock.elapsed);
      final last = frame.linePhase;
      // Resting (or unchanged): nothing to send to the map.
      if (last != null && (phase == last || (phase.resting && last.resting))) {
        return;
      }
      frame
        ..linePhase = phase
        ..flowLine.value = OfferRouteLine.flow(
          frame.road,
          phase,
          zoom: _routeZoomStep,
        );
    }

    frame.line = Timer.periodic(_lineTick, (_) => tick());
    tick();
  }

  /// The deck, the Exclusive card or the reservation sheet changed
  /// height: re-fit the route to the new free space once it settles.
  void _offerCardMeasured({
    double? deck,
    double? exclusive,
    double? reservation,
  }) {
    if (!mounted) {
      return;
    }
    final frame = _offerRouteFrame;
    final old = deck != null
        ? frame.deckHeight
        : exclusive != null
        ? frame.exclusiveHeight
        : frame.reservationHeight;
    final next = deck ?? exclusive ?? reservation!;
    // No real change, or a request sheet is down (nothing laid out).
    if ((old != null && (old - next).abs() < 2) ||
        (deck == null && next <= 0)) {
      return;
    }
    if (deck != null) {
      frame.deckHeight = deck;
    } else if (exclusive != null) {
      frame.exclusiveHeight = exclusive;
    } else {
      frame.reservationHeight = reservation;
    }
    if (!_isDirectOfferRoutePreview) {
      return;
    }
    frame.refit?.cancel();
    frame.refit = Timer(const Duration(milliseconds: 220), () {
      if (!mounted || !_isDirectOfferRoutePreview) {
        return;
      }
      // The map's padding follows the new height first.
      _rebuild(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_fitOfferRoute());
      });
    });
  }

  /// Reports [child]'s height after layout to [onHeight].
  Widget _measureOfferCard(Widget child, ValueChanged<double> onHeight) =>
      _OfferCardSize(onHeight: onHeight, child: child);
}

class _OfferCardSize extends SingleChildRenderObjectWidget {
  const _OfferCardSize({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOfferCardSize(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOfferCardSize renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderOfferCardSize extends RenderProxyBox {
  _RenderOfferCardSize(this.onHeight);

  ValueChanged<double> onHeight;
  double? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _reported) {
      return;
    }
    _reported = height;
    final report = onHeight;
    WidgetsBinding.instance.addPostFrameCallback((_) => report(height));
  }
}
