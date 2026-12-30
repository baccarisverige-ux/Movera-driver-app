import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show GoogleMapsFlutterPlatform, MapConfiguration, MarkerUpdates;

import '../core/l10n/driver_l10n.dart';
import '../core/navigation/map_camera_report.dart';
import '../core/navigation/map_double_tap_policy.dart';
import '../core/navigation/map_pole_limit.dart';
import '../core/navigation/map_zoom_limit.dart';
import '../styles/movera_map_palette.dart';
import '../styles/movera_map_style.dart';
import '../styles/movera_night_map.dart';
import 'movera_page_style.dart';
import 'movera_vehicle_marker.dart';
import 'web_map_legal.dart';
import 'driver_map_web_bridge_stub.dart'
    if (dart.library.js_interop) 'driver_map_web_bridge.dart'
    as web;

export 'package:movera/widgets/rider_pin_marker.dart';
export 'package:movera/widgets/web_map_legal.dart';

/// Google Cloud Map ID (the owner's styled Movera map) baked into native
/// builds with `--dart-define=MOVERA_GOOGLE_MAP_ID=...` (same define as the
/// rider app). Empty means no Map ID: the map keeps the in-app Movera style.
/// The web build does not use it: there the page's
/// `movera-google-map-id` meta tag and web/driver_map_camera.js set it.
const String moveraGoogleMapId = String.fromEnvironment('MOVERA_GOOGLE_MAP_ID');

class CustomGoogleMap extends StatefulWidget {
  /// Web: Maps JavaScript is installed. Tests replace it.
  @visibleForTesting
  static bool Function() mapsReadyProbe = () => web.ready;

  /// Web: the page's cloud Map ID, or null. Tests replace it.
  @visibleForTesting
  static String? Function() webMapIdProbe = () => web.cloudMapId;

  /// Tests only: a Map ID for every map, as a build with one would have.
  @visibleForTesting
  static String? debugMapId;

  /// Web: asks the page to load Maps JavaScript (owner 2026-11-03, LT-4:
  /// it is no longer loaded with the page). Tests replace it.
  @visibleForTesting
  static void Function() requestMaps = web.requestMaps;

  /// driver-99: how long the map waits for Maps JavaScript before it says
  /// the map is unavailable (a blocker, a rejected key, offline). It still
  /// shows the map if the script arrives later.
  static const Duration mapsUnavailableAfter = Duration(seconds: 12);

  /// Finder C3: while Maps JavaScript is still missing, the page is asked to
  /// load it again this often (a failed load frees the page's loader).
  static const Duration mapsRequestAgainEvery = Duration(seconds: 5);

  final CameraPosition? initialPosition;
  final Set<Marker>? markers;

  /// D-08: one marker that moves often (the own car). Each move goes to the
  /// map as a marker update of its own; the map widget is not rebuilt, so
  /// lines, pins and the rest are not sent again.
  final ValueListenable<Marker?>? liveMarker;

  /// Job 16: more markers that change often (the rider's pin and its wave),
  /// sent the same way.
  final ValueListenable<Set<Marker>>? liveMarkers;
  final Set<Polyline>? polylines;
  final Set<Circle>? circles;
  final Set<Polygon>? polygons;
  final bool myLocationEnabled;
  final bool myLocationButtonEnabled;
  final bool zoomControlsEnabled;
  final bool mapToolbarEnabled;
  final bool compassEnabled;
  final bool buildingsEnabled;
  final bool indoorViewEnabled;
  final bool scrollGesturesEnabled;
  final bool zoomGesturesEnabled;
  final bool rotateGesturesEnabled;
  final bool tiltGesturesEnabled;
  final MapType mapType;
  final void Function(GoogleMapController)? onMapCreated;

  /// TestFlight 123: the map is about to be taken down and built again (a
  /// light / dark change with a Map ID: by day the cloud map, by night the
  /// app's own night style). Whoever kept the controller from
  /// [onMapCreated] drops it here; [onMapCreated] then gives the new one.
  final VoidCallback? onMapGone;
  final void Function(LatLng)? onTap;
  final void Function(LatLng)? onLongPress;
  final void Function(CameraPosition)? onCameraMove;
  final void Function()? onCameraIdle;

  /// Fired only for physical drag/pinch/rotate/tilt/wheel input, never SDK moves.
  final VoidCallback? onUserGesture;

  /// True while at least one finger (or button) is down on the map, false
  /// once the last one lifts. The camera must not move under a finger:
  /// Maps reports camera idle also while a pinch is held still.
  final ValueChanged<bool>? onTouching;
  final EdgeInsets padding;

  /// Job 18: the padding while a sheet moves over the map. Each change goes
  /// to the map as a message of its own; the map widget is not rebuilt.
  /// Null: [padding] alone. The camera sums keep [padding].
  final ValueListenable<EdgeInsets>? livePadding;

  /// Web: where Google's logo and legal text stand (the web map itself has
  /// no padding), at the height of the bottom padding.
  final WebMapLegal webLegal;

  /// Vertical screen anchor; .75 drives, clamped above sheet overlays.
  final double cameraAnchor;

  /// Web only: Google's camera (zoom / pan) control in the corner.
  final bool webCameraControlEnabled;

  /// Native (Android / iOS) Cloud Map ID. When non-empty the cloud style
  /// draws the map, so no inline JSON style is passed (Google ignores it
  /// alongside a Map ID). Ignored on the web (see [moveraGoogleMapId]).
  final String cloudMapId;

  const CustomGoogleMap({
    super.key,
    this.initialPosition,
    this.markers,
    this.liveMarker,
    this.liveMarkers,
    this.polylines,
    this.circles,
    this.polygons,
    this.myLocationEnabled = true,
    this.myLocationButtonEnabled = false,
    this.zoomControlsEnabled = false,
    this.mapToolbarEnabled = false,
    this.compassEnabled = false,
    this.buildingsEnabled = false,
    this.indoorViewEnabled = false,
    this.scrollGesturesEnabled = true,
    this.zoomGesturesEnabled = true,
    this.rotateGesturesEnabled = true,
    this.tiltGesturesEnabled = false,
    this.mapType = MapType.normal,
    this.onMapCreated,
    this.onMapGone,
    this.onTap,
    this.onLongPress,
    this.onCameraMove,
    this.onCameraIdle,
    this.onUserGesture,
    this.onTouching,
    this.padding = EdgeInsets.zero,
    this.livePadding,
    this.webLegal = const WebMapLegal(),
    this.cameraAnchor = .5,
    this.webCameraControlEnabled = false,
    this.cloudMapId = moveraGoogleMapId,
  });

  @override
  State<CustomGoogleMap> createState() => _CustomGoogleMapState();
}

class _CustomGoogleMapState extends State<CustomGoogleMap> {
  final Map<int, Offset> _pointerOrigins = {};
  bool _gestureReported = false;
  Duration? _lastTapAt;
  Offset? _lastTapPosition;
  bool _doubleTapCandidate = false;

  void _forgetTap() {
    _lastTapAt = null;
    _lastTapPosition = null;
    _doubleTapCandidate = false;
  }

  bool get _cameraGesturesEnabled =>
      widget.scrollGesturesEnabled ||
      widget.zoomGesturesEnabled ||
      widget.rotateGesturesEnabled;

  void _reportGesture() {
    if (!_cameraGesturesEnabled || _gestureReported) {
      return;
    }
    _gestureReported = true;
    widget.onUserGesture?.call();
  }

  GoogleMapController? _mapController;

  /// The Cloud Map ID configured for a native map, or null (web, or none).
  String? get _configuredMapId {
    final id = (CustomGoogleMap.debugMapId ?? widget.cloudMapId).trim();
    return kIsWeb || id.isEmpty ? null : id;
  }

  /// TestFlight 123 (owner, 18:50 UTC): the Map ID this map uses now. By
  /// day the configured one (the usual cloud map); by night none (the app's
  /// own night style, exactly as build 123). Web: as before (the page's Map
  /// ID cannot change; with one, the web map stays as by day).
  String? _nativeMapIdFor(bool dark) => dark ? null : _configuredMapId;

  /// Dark mode G3: a cloud Map ID draws this map with its own (day) style,
  /// natively or on the web page. Then nothing is drawn for a night map.
  bool _cloudStyleFor(String? nativeMapId) =>
      nativeMapId != null ||
      (kIsWeb && CustomGoogleMap.webMapIdProbe() != null);

  /// The Map ID the map on screen was built with ([_builtFor] false: none
  /// built yet). A change builds a new map, once.
  String? _builtMapId;
  bool _builtFor = false;

  /// A new Map ID for this build: the old map goes, its controller with it
  /// (here and at whoever kept it), before anything can reach it.
  void _noteMapId(String? mapId) {
    if (_builtFor && mapId != _builtMapId) {
      _mapController = null;
      _poleStopSent = null;
      widget.onMapGone?.call();
    }
    _builtFor = true;
    _builtMapId = mapId;
  }

  /// Far / near map style band (parks change green at zoom 12.5). Changes
  /// only when the camera crosses the band, so the map rebuilds rarely.
  /// With a web Map ID the cloud style wins and this style is not applied.
  late MoveraMapStyleBand _styleBand = MoveraMapStyleBand.of(
    widget.initialPosition?.zoom ?? _defaultPosition.zoom,
  );

  void _onCameraMove(CameraPosition position) {
    // Owner N6 (live test 2026-10-26): the web plugin reports zoom 0 and
    // a (0, 0) centre when Maps has none to give; that is no camera frame
    // (see MapCameraReport), and the follow, the route line width and the
    // zoom detector must not take it for one.
    if (!MapCameraReport.isFrame(position)) return;
    final band = _styleBand.at(position.zoom);
    if (band != _styleBand && mounted) setState(() => _styleBand = band);
    _followCamera(position);
    _lastCamera = position;
    _keepInsideWorld(position);
    widget.onCameraMove?.call(position);
  }

  void _onCameraIdle() {
    final camera = _lastCamera;
    if (camera != null) _keepInsideWorld(camera);
    widget.onCameraIdle?.call();
  }

  /// The camera as Maps last reported it.
  CameraPosition? _lastCamera;

  /// The pole stop last sent, so the echo of it is not sent again.
  CameraPosition? _poleStopSent;

  /// Owner 2026-11-17 ("When slide map must stop with the arctic and
  /// antarctic"): the view never goes past the top or bottom of the world
  /// (no grey band). Phones: when a pan or zoom-out takes the view's top
  /// edge above 85.05° N (or its bottom below 85.05° S), the camera is put
  /// back on the edge at once, so the map stops there under the finger.
  /// Web: Maps JavaScript stops it itself (the world restriction set in
  /// the web map camera script).
  void _keepInsideWorld(CameraPosition camera) {
    if (kIsWeb) return;
    final controller = _mapController;
    final size = context.size;
    if (controller == null || size == null) return;
    final stop = MapPoleLimit.clamp(camera, size, padding: _paddingNow);
    if (stop == null) {
      _poleStopSent = null;
      return;
    }
    if (stop == _poleStopSent) return;
    _poleStopSent = stop;
    unawaited(controller.moveCamera(CameraUpdate.newCameraPosition(stop)));
  }

  /// The camera the own position arrow was last drawn for (phones; web
  /// draws its own in web/driver_map_camera.js).
  late double _vehicleBearing = widget.initialPosition?.bearing ?? 0;
  late double _vehicleTilt = widget.initialPosition?.tilt ?? 0;

  static bool _isOwnVehicle(Marker marker) =>
      marker.markerId.value == 'driver' ||
      marker.markerId.value == 'driver_location';

  Marker? get _ownVehicle {
    for (final marker in _allMarkers) {
      if (_isOwnVehicle(marker)) return marker;
    }
    return null;
  }

  /// The own position arrow keeps pointing along its heading as the camera
  /// turns and lies in perspective as it tilts. Only a new arrow picture
  /// (a 2° / 3° bucket) redraws, so a following camera does not churn the
  /// markers. The halo is one screen-facing picture: zoom and tilt never
  /// change it.
  void _followCamera(CameraPosition camera) {
    if (kIsWeb || !mounted) return;
    final own = _ownVehicle;
    if (own == null) return;
    final shown = _arrowView(own, _vehicleBearing, _vehicleTilt);
    final wanted = _arrowView(own, camera.bearing, camera.tilt);
    if (shown != wanted) {
      setState(() {
        _vehicleBearing = camera.bearing;
        _vehicleTilt = camera.tilt;
      });
    }
  }

  static PositionArrowView _arrowView(
    Marker own,
    double bearing,
    double tilt,
  ) => MoveraVehicleMarker.view(
    heading: own.rotation,
    bearing: bearing,
    tilt: tilt,
  );

  /// The own vehicle as the map gets it: the arrow picture for the camera,
  /// centred on the position; flat (turned by the heading) on a map seen
  /// from above, else a screen-facing picture drawn in perspective.
  ///
  /// While a tilted picture is still being drawn, the flat arrow stands in
  /// (a flat marker turned by the heading, which Maps lays on the tilted
  /// road): it never points the wrong way. The pictures around the one
  /// shown are drawn ahead, so a twisting or tilting camera finds them.
  Marker _ownArrow(Marker marker) {
    var view = _arrowView(marker, _vehicleBearing, _vehicleTilt);
    var icon = MoveraVehicleMarker.iconFor(view);
    if (icon == null) {
      unawaited(
        MoveraVehicleMarker.makeIcon(view).then((made) {
          if (made == null || !mounted) return;
          setState(() {});
        }),
      );
      view = MoveraVehicleMarker.view(
        heading: marker.rotation,
        bearing: 0,
        tilt: 0,
      );
      icon = MoveraVehicleMarker.icon ?? marker.icon;
    }
    MoveraVehicleMarker.prefetchAround(
      _arrowView(marker, _vehicleBearing, _vehicleTilt),
    );
    return marker.copyWith(
      iconParam: icon,
      flatParam: view.flat,
      rotationParam: view.markerRotation,
      anchorParam: MoveraVehicleMarker.anchor,
    );
  }

  /// Phones: the halo under the own position, a screen-facing picture
  /// ([MoveraVehicleMarker.haloRadius] pt on screen at every zoom and
  /// tilt), under the arrow and not tappable. Web draws its own in
  /// web/driver_map_camera.js.
  Marker? _halo(Marker own) {
    final icon = MoveraVehicleMarker.haloIcon;
    // Its place is old (alpha below 1): no halo, that is the live car's.
    if (kIsWeb || icon == null || !own.visible || own.alpha < 1) return null;
    return Marker(
      markerId: const MarkerId(MoveraVehicleMarker.haloId),
      position: own.position,
      icon: icon,
      anchor: const Offset(.5, .5),
      // 0: under every trip pin (pickup/drop-off 8, destination 6), so the
      // grey disc never covers them and they keep their own taps.
      zIndexInt: 0,
      // Taps on it do nothing (no bubble, no camera move).
      consumeTapEvents: true,
    );
  }

  /// Every marker, the live one included.
  Iterable<Marker> get _allMarkers => [...?widget.markers, ..._live];

  /// The markers that go to the map on their own.
  Iterable<Marker> get _live => [
    ?widget.liveMarker?.value,
    ...?widget.liveMarkers?.value,
  ];

  Set<Marker> get _mapMarkers => _shown(_allMarkers);

  /// What [GoogleMap] gets: every marker, and the live one as sent now.
  Set<Marker> get _mapMarkersSent {
    _liveShown = _liveNow;
    return _mapMarkers;
  }

  /// The live marker as last given to the map.
  Set<Marker> _liveShown = const <Marker>{};

  /// With [CustomGoogleMap.livePadding]: the padding the map was made with.
  EdgeInsets? _bornPadding;

  /// The padding the map has now.
  EdgeInsets get _paddingNow => widget.livePadding?.value ?? widget.padding;

  Set<Marker> get _liveNow => _shown(_live);

  void _onLivePadding() {
    final padding = widget.livePadding?.value;
    final controller = _mapController;
    // No map yet: it gets the value of now once it is there.
    if (!mounted || padding == null || controller == null) return;
    _placeWebLegal(controller.mapId);
    if (kIsWeb) return; // The plugin has no padding there.
    unawaited(
      GoogleMapsFlutterPlatform.instance.updateMapConfiguration(
        MapConfiguration(padding: padding),
        mapId: controller.mapId,
      ),
    );
  }

  void _placeWebLegal(int mapId) {
    final padding = _paddingNow;
    web.legal(
      mapId,
      widget.webLegal,
      up: padding.bottom > 0 ? padding.bottom + WebMapLegal.inset : 0,
      top: padding.top,
    );
  }

  bool _livePushQueued = false;

  /// At most one live-marker update a frame, as a rebuild would be.
  void _onLiveMarker() {
    if (!mounted || _livePushQueued) return;
    _livePushQueued = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      // After the messages of this frame's build (they leave in a microtask),
      // or a change could reach the phone before its marker does.
      scheduleMicrotask(() {
        _livePushQueued = false;
        _pushLiveMarker();
      });
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  void _pushLiveMarker() {
    if (!mounted) return;
    final controller = _mapController;
    if (controller == null || !_mapsReady) {
      setState(() {});
      return;
    }
    final next = _liveNow;
    final updates = MarkerUpdates.from(_liveShown, next);
    // Only [GoogleMap] itself adds and removes: it keeps its own list, and
    // the phone draws an id added twice as two markers, the first one never
    // to be removed. What is sent here only changes markers it knows.
    if (updates.markersToAdd.isNotEmpty ||
        updates.markerIdsToRemove.isNotEmpty) {
      setState(() {});
      return;
    }
    _liveShown = next;
    if (updates.markersToChange.isEmpty) return;
    unawaited(
      GoogleMapsFlutterPlatform.instance.updateMarkers(
        updates,
        mapId: controller.mapId,
      ),
    );
    _updateWebVehicle(controller.mapId);
  }

  /// The markers as the map gets them: the own vehicle (its rotation a
  /// compass heading) as the position arrow for the camera ([_ownArrow]).
  /// Web: as given; web/driver_map_camera.js draws the arrow.
  Set<Marker> _shown(Iterable<Marker> markers) {
    if (kIsWeb) return markers.toSet();
    return {
      for (final marker in markers)
        if (_isOwnVehicle(marker)) ...[
          _ownArrow(marker),
          ?_halo(marker),
        ] else
          marker,
    };
  }

  /// Web: Maps JavaScript (and its camera adapter) can arrive after the
  /// first frame, e.g. with async loading or a slow network. Building
  /// [GoogleMap] before then throws on every rebuild; the framework swaps
  /// the rebuilding Home subtree (popup, offer cards) for an [ErrorWidget]
  /// while the map platform view stays on screen. Wait for it instead.
  bool _mapsReady = CustomGoogleMap.mapsReadyProbe();
  bool _mapsUnavailable = false;
  Timer? _mapsReadyPoll;

  @override
  void initState() {
    super.initState();
    widget.liveMarker?.addListener(_onLiveMarker);
    widget.livePadding?.addListener(_onLivePadding);
    _bornPadding = widget.livePadding?.value;
    widget.liveMarkers?.addListener(_onLiveMarker);
    if (!kIsWeb && MoveraVehicleMarker.haloIcon == null) {
      unawaited(
        MoveraVehicleMarker.createHaloIcon().then((_) {
          if (mounted) setState(() {});
        }),
      );
    }
    if (_mapsReady) return;
    CustomGoogleMap.requestMaps();
    const poll = Duration(milliseconds: 50);
    _mapsReadyPoll = Timer.periodic(poll, (timer) {
      if (!CustomGoogleMap.mapsReadyProbe()) {
        if ((poll * timer.tick).inMilliseconds %
                CustomGoogleMap.mapsRequestAgainEvery.inMilliseconds ==
            0) {
          CustomGoogleMap.requestMaps();
        }
        if (!_mapsUnavailable &&
            poll * timer.tick >= CustomGoogleMap.mapsUnavailableAfter &&
            mounted) {
          setState(() => _mapsUnavailable = true);
        }
        return;
      }
      timer.cancel();
      if (mounted) {
        setState(() {
          _mapsReady = true;
          _mapsUnavailable = false;
        });
      }
    });
  }

  void Function()? _removeWebGesture;

  @override
  void didUpdateWidget(CustomGoogleMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.livePadding, widget.livePadding)) {
      oldWidget.livePadding?.removeListener(_onLivePadding);
      widget.livePadding?.addListener(_onLivePadding);
      _bornPadding = widget.livePadding?.value;
    }
    if (!identical(oldWidget.liveMarkers, widget.liveMarkers)) {
      oldWidget.liveMarkers?.removeListener(_onLiveMarker);
      widget.liveMarkers?.addListener(_onLiveMarker);
    }
    if (!identical(oldWidget.liveMarker, widget.liveMarker)) {
      oldWidget.liveMarker?.removeListener(_onLiveMarker);
      widget.liveMarker?.addListener(_onLiveMarker);
      if (!kIsWeb && MoveraVehicleMarker.haloIcon == null) {
        unawaited(
          MoveraVehicleMarker.createHaloIcon().then((_) {
            if (mounted) setState(() {});
          }),
        );
      }
    }
    if (oldWidget.scrollGesturesEnabled != widget.scrollGesturesEnabled ||
        oldWidget.zoomGesturesEnabled != widget.zoomGesturesEnabled ||
        oldWidget.rotateGesturesEnabled != widget.rotateGesturesEnabled ||
        oldWidget.tiltGesturesEnabled != widget.tiltGesturesEnabled) {
      // The ride sheet can lock/unlock map gestures while a finger remains
      // down. Flutter may not send its original pointer-up through the newly
      // blocked platform view. Do not let that stale finger become a phantom
      // second pointer, or an earlier tap become a new double-tap zoom.
      if (_pointerOrigins.isNotEmpty) widget.onTouching?.call(false);
      _pointerOrigins.clear();
      _gestureReported = false;
      _forgetTap();
    }
    final controller = _mapController;
    if (controller != null) {
      web.configure(
        controller.mapId,
        widget.padding.top,
        widget.padding.bottom,
        widget.cameraAnchor,
      );
      _placeWebLegal(controller.mapId);
      _updateWebVehicle(controller.mapId);
      web.gestures(controller.mapId, _cameraGesturesEnabled);
    }
  }

  void _updateWebVehicle(int mapId) {
    for (final marker in _allMarkers) {
      if (_isOwnVehicle(marker)) {
        web.vehicle(mapId, marker.rotation);
      }
    }
  }

  // Default location - central Stockholm, the app's operating city.
  static const CameraPosition _defaultPosition = CameraPosition(
    target: LatLng(59.3293, 18.0686),
    zoom: 13.0,
  );

  @override
  Widget build(BuildContext context) {
    // Dark mode G3: the night map follows the app's mode (Auto too), only
    // where the app's own style draws the map (no cloud Map ID).
    final appDark = Theme.of(context).brightness == Brightness.dark;
    final nativeMapId = _nativeMapIdFor(appDark);
    _noteMapId(nativeMapId);
    final night = appDark && !_cloudStyleFor(nativeMapId);
    return Listener(
      // Platform map views may expose no Flutter hit-test child (notably
      // headless tests and some web platform-view frames). Still observe
      // genuine input over the full map surface without blocking the map.
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (_pointerOrigins.isEmpty) {
          _gestureReported = false;
          final at = _lastTapAt;
          final point = _lastTapPosition;
          _doubleTapCandidate =
              widget.zoomGesturesEnabled &&
              MapDoubleTapPolicy.isSecondTap(
                previousAt: at,
                previousPosition: point,
                currentAt: event.timeStamp,
                currentPosition: event.position,
              );
        }
        _pointerOrigins[event.pointer] = event.position;
        if (_pointerOrigins.length == 1) widget.onTouching?.call(true);
        // A marker tap stays in Follow. A second simultaneous pointer
        // signals pinch/rotate, even if neither finger has moved yet.
        if (_pointerOrigins.length > 1) {
          _forgetTap();
          _reportGesture();
        }
      },
      onPointerMove: (event) {
        final origin = _pointerOrigins[event.pointer];
        if (origin != null && (event.position - origin).distance >= 6) {
          _forgetTap();
          _reportGesture();
        }
      },
      onPointerUp: (event) {
        final origin = _pointerOrigins.remove(event.pointer);
        if (origin == null || _pointerOrigins.isNotEmpty) return;
        widget.onTouching?.call(false);
        if (_gestureReported || (event.position - origin).distance >= 6) {
          _forgetTap();
          return;
        }
        if (_doubleTapCandidate) {
          // Native Maps can zoom on two stationary taps. Unlike a pan or
          // pinch, this has no pointer-move signal; yield Follow ownership
          // before its zoom animation is undone by the next GPS frame.
          _forgetTap();
          _reportGesture();
        } else {
          _lastTapAt = event.timeStamp;
          _lastTapPosition = event.position;
          _doubleTapCandidate = false;
        }
      },
      onPointerCancel: (event) {
        if (_pointerOrigins.remove(event.pointer) != null &&
            _pointerOrigins.isEmpty) {
          widget.onTouching?.call(false);
        }
        _forgetTap();
      },
      onPointerSignal: (_) {
        _gestureReported = false;
        _reportGesture();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_mapsReady)
            ColoredBox(
              color: night ? MoveraMapPalette.nightLand : MoveraMapPalette.land,
              child: !_mapsUnavailable
                  ? null
                  : Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          tr.mapUnavailable,
                          key: const ValueKey<String>('map-unavailable'),
                          textAlign: TextAlign.center,
                          // G7: readable on the night ground too.
                          style: TextStyle(
                            color: night
                                ? MoveraTokens.dark.mapWords
                                : MoveraTokens.light.mapWords,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
            )
          else
            GoogleMap(
              // TestFlight 123: a new Map ID (day <-> night with one) is a
              // new map; nothing else (zoom, rebuilds) changes this key.
              key: ValueKey<String>('movera-map-${nativeMapId ?? 'own'}'),
              // A map built again opens where the last one was.
              initialCameraPosition:
                  _lastCamera ?? widget.initialPosition ?? _defaultPosition,
              markers: _mapMarkersSent,
              // Dark mode G3: by night the route's dark end turns light.
              polylines: night
                  ? MoveraNightMap.lines(widget.polylines ?? const {})
                  : widget.polylines ?? {},
              circles: widget.circles ?? {},
              polygons: widget.polygons ?? {},
              myLocationEnabled: widget.myLocationEnabled,
              myLocationButtonEnabled: widget.myLocationButtonEnabled,
              zoomControlsEnabled: widget.zoomControlsEnabled,
              mapToolbarEnabled: widget.mapToolbarEnabled,
              compassEnabled: widget.compassEnabled,
              // Owner (live test 2026-10-26, N5): no Google traffic layer
              // on any driver map; only the Movera map style draws the roads.
              trafficEnabled: false,
              minMaxZoomPreference: kMapZoomPreference,
              buildingsEnabled: widget.buildingsEnabled,
              indoorViewEnabled: widget.indoorViewEnabled,
              scrollGesturesEnabled: widget.scrollGesturesEnabled,
              zoomGesturesEnabled: widget.zoomGesturesEnabled,
              rotateGesturesEnabled: widget.rotateGesturesEnabled,
              // Owner 2026-12-14: flat map, never a tilt gesture.
              tiltGesturesEnabled: false,
              mapType: widget.mapType,
              // Live: only [_onLivePadding] changes it, never a rebuild too.
              padding: _bornPadding ?? widget.padding,
              gestureRecognizers: {
                Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                ),
              },
              webGestureHandling: WebGestureHandling.greedy,
              webCameraControlEnabled: widget.webCameraControlEnabled,
              cloudMapId: nativeMapId,
              // Dark mode G3: the same map, only its style changes (no
              // reload, markers and lines stay). A Map ID's cloud style is
              // not switched here (night is false with a Map ID).
              style: nativeMapId == null
                  ? _styleBand.styleFor(night: night)
                  : null,
              onMapCreated: (GoogleMapController controller) {
                _mapController = controller;
                if (mounted) {
                  setState(() {});
                }
                web.configure(
                  controller.mapId,
                  widget.padding.top,
                  widget.padding.bottom,
                  widget.cameraAnchor,
                );
                _removeWebGesture = web.listen(controller.mapId, () {
                  if (mounted) {
                    widget.onUserGesture?.call();
                  }
                });
                _placeWebLegal(controller.mapId);
                _updateWebVehicle(controller.mapId);
                web.gestures(controller.mapId, _cameraGesturesEnabled);
                if (_paddingNow != (_bornPadding ?? widget.padding)) {
                  _onLivePadding();
                }
                // Call the provided onMapCreated callback
                if (widget.onMapCreated != null) {
                  widget.onMapCreated!(controller);
                }
              },
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onCameraMove: _onCameraMove,
              onCameraIdle: _onCameraIdle,
            ),
        ],
      ),
    );
  }

  // Getter to access the map controller from outside
  GoogleMapController? get mapController => _mapController;

  @override
  void dispose() {
    widget.liveMarker?.removeListener(_onLiveMarker);
    widget.livePadding?.removeListener(_onLivePadding);
    widget.liveMarkers?.removeListener(_onLiveMarker);
    _mapsReadyPoll?.cancel();
    _removeWebGesture?.call();
    // A map replaced under a finger must not leave the camera held.
    if (_pointerOrigins.isNotEmpty) widget.onTouching?.call(false);
    // GoogleMap owns its platform controller. Avoid a second web disposal.
    _mapController = null;
    super.dispose();
  }
}
