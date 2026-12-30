import 'package:movera/core/pull_up_end.dart';
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/zones/zone_clock.dart';
import 'package:movera/core/session/driver_composition_guard.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/home/components/app_update_sheet.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/presentation/driver/sheets/sheet_trace.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/open_trip_screens.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/contracts/trip_transitions.dart';
import 'dart:async';

import 'package:movera/core/navigation/driver_camera_controller.dart';
import 'package:movera/core/navigation/map_preview_generation.dart';
import 'package:movera/core/navigation/coalescing_map_route_refresh.dart';
import 'package:movera/core/navigation/moving_route_refresh.dart';
import 'package:movera/widgets/google_driver_camera_port.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/core/session/driver_route_observer.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart'
    show GestureBinding, PointerDeviceKind, VelocityTracker;
import 'package:movera/core/navigation/route_camera_fit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/admin/driver_home_config_repository.dart';
import 'package:movera/core/admin/trip_rules_admin_config.dart';
import 'package:movera/core/dispatch/claim_lock.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/demo_dispatch_repository.dart';
import 'package:movera/core/dispatch/demo_destination_trips.dart';
import 'package:movera/core/dispatch/trip_occurrence.dart';
import 'package:movera/core/dispatch/destination_filter.dart';
import 'package:movera/core/dispatch/destination_mode_session.dart';
import 'package:movera/core/dispatch/exclusive_reasons.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/dispatch/pickup_pay.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/admin/pickup_pay_config.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/content/driver_content_store.dart';
import 'package:movera/presentation/driver/content/content_card.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';
import 'package:movera/core/scheduled/smart_gap.dart';
import 'package:movera/core/geo/geo_point_maps.dart';
import 'package:movera/core/routing/offer_routes.dart';
import 'package:movera/core/routing/route_maps.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/auth/phone_country_default.dart';
import 'package:movera/core/location/driver_start_centre.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/location/driver_start_warmup.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/routing/road_route_service.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/safety/ride_check_gate.dart';
import 'package:movera/core/session/driving_time_clock.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:movera/presentation/driver/home/components/home_quick_pages.dart';
import 'package:movera/presentation/driver/home/components/offer_feed_down.dart';
import 'package:movera/presentation/driver/home/components/radar_offer_deck.dart';
import 'package:movera/widgets/radar_offer_card.dart';
import 'package:movera/presentation/driver/home/components/driving_time_row.dart';
import 'package:movera/core/waybill/last_trip_tip.dart';
import 'package:movera/core/waybill/last_trip_restore.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/widgets/movera_line_icon.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_picker.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_confirm.dart';
import 'package:movera/presentation/driver/home/components/destination_island.dart';
import 'package:movera/presentation/driver/home/components/reservation_island_face.dart';
import 'package:movera/presentation/driver/home/components/home_map_layers.dart';
import 'package:movera/widgets/movera_destination_marker.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/documents/onboarding_refresh.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/presentation/driver/home/components/home_update_reminder.dart';
import 'package:movera/presentation/driver/home/components/important_reminders.dart';
import 'package:movera/presentation/driver/home/components/home_reason_card.dart';
import 'package:movera/presentation/driver/auth/widgets/slow_server_note.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:geolocator/geolocator.dart'
    show LocationServiceDisabledException;
import 'package:movera/presentation/driver/home/reminder_fix_page.dart';
import 'package:movera/presentation/driver/documents/virtual_session_sheet.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/core/scheduled/hidden_booked_popups.dart';
import 'package:movera/core/scheduled/server_reservations.dart';
import 'package:movera/presentation/driver/account/fleet_invitations.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/presentation/driver/home/components/destination_set_panel.dart';
import 'package:movera/core/history/today_earnings.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/components/island_waiting.dart';
import 'package:movera/core/island/island_waiting_signals.dart';
import 'package:movera/core/surge/surge_map.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/core/sound/online_switch_sound.dart';
import 'package:movera/presentation/driver/home/components/trip_problem_sheet.dart';
import 'package:movera/presentation/driver/home/components/driver_sheet_nav.dart';
import 'package:movera/presentation/driver/home/components/driver_suspended_sheet.dart';
import 'package:movera/presentation/driver/home/components/reservation_request_sheet.dart';
import 'package:movera/presentation/driver/home/components/home_offer_sheet.dart';
import 'package:movera/presentation/driver/home/components/home_place.dart';
import 'package:movera/presentation/driver/home/components/exclusive_request_sheet.dart';
import 'package:movera/presentation/driver/home/components/route_fade.dart';
import 'package:movera/presentation/driver/my%20queue%20position/components/in_airport_queue.dart';
import 'package:movera/presentation/driver/airport_queue/airport_queue_card.dart';
import 'package:movera/core/airport/airport_queue.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/presentation/driver/ride%20requests/ride_requests.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/presentation/driver/home/booked_start_refusal.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/responsive_size.dart';
import 'package:movera/widgets/custom_google_map.dart';
import 'package:movera/widgets/sheet_map_frame.dart';
import 'package:movera/widgets/movera_sheet_metrics.dart';
import 'package:movera/widgets/movera_vehicle_marker.dart';
import 'package:movera/widgets/offer_route_line.dart';
import 'package:movera/widgets/offer_pill_sides.dart';
import 'package:movera/widgets/offer_route_marks.dart';
import 'package:movera/widgets/route_mark_pins.dart';
import 'package:movera/presentation/driver/sheets/movera_snap_sheet_controller.dart';
import 'package:movera/presentation/driver/overlays/map_overlay_insets.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:movera/widgets/large_text.dart';

part 'home_offer_radar.dart';
part 'home_radar_sheet.dart';
part 'home_offer_radar_claims.dart';
part 'home_map_sheet.dart';
part 'home_map_destination.dart';
part 'home_map_island.dart';
part 'home_map_top_island.dart';
part 'home_map_panels.dart';
part 'home_reservation.dart';
part 'home_reservation_live.dart';
part 'home_scheduled.dart';
part 'home_offer_rules.dart';
part 'home_account.dart';
part 'home_exclusive.dart';
part 'home_start_position.dart';
part 'home_offer_route.dart';
part 'home_offer_sound.dart';
part 'home_back.dart';
part 'home_recovery.dart';
part 'home_live.dart';
part 'home_radar_motion.dart';
part 'home_updates.dart';
part 'home_online_gate.dart';
part 'home_offline_hold.dart';
part 'home_accept_net.dart';
part 'home_go_switch.dart';

class DriverHome extends StatefulWidget {
  const DriverHome({
    super.key,
    this.initialOnline = false,
    this.accountPending = false,
    this.locationRepository,
    this.routeRepository,
    this.waybillRepository,
    this.sessionController,
    this.dispatchRepository,
    this.homeConfigRepository,
    this.activeRideRepository,
  });

  final bool initialOnline;
  final bool accountPending;
  final DriverLocationRepository? locationRepository;
  final RouteRepository? routeRepository;
  final WaybillRepository? waybillRepository;
  final DriverSessionController? sessionController;
  final DispatchRepository? dispatchRepository;
  final DriverHomeConfigRepository? homeConfigRepository;
  final ActiveRideRepository? activeRideRepository;

  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome>
    with TickerProviderStateMixin, WidgetsBindingObserver, RouteAware {
  bool _routeVisible = true;
  bool _foreground = true;
  int _locationEpoch = 0;
  bool get _liveVisible => _routeVisible && _foreground;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _HomeAccount(
      this,
    )._refreshLiveBadgesOnce(); // round 4b: the scope is read here, not in initState
    final route = ModalRoute.of(context);
    if (route != null) {
      driverRouteObserver.subscribe(this, route);
      driverRouteObserver.pages.subscribe(_pageCover, route);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _goOnlinePulseController.stop();
      _radarSweepController.stop();
      _radarMotionController.stop();
    }
  }

  late final _pageCover = PageCover(
    covered: () => _HomeRoutes(this)._pageCovered(),
    uncovered: () => _HomeRoutes(this)._pageUncovered(),
  );
  @override
  void didPopNext() {
    _HomeRoutes(this)._backOnTop();
    _HomeAccount(this)._refreshLiveBadgesOnBack();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Inactive is still on screen: a call banner, a system dialog (driver-65).
    _foreground =
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    if (state != AppLifecycleState.resumed) {
      _HomeMapPanels(this)._letGoOfSheet();
    }
    if (state == AppLifecycleState.resumed) {
      _HomeRecovery(this)._rearmWallClockTimers();
      _HomeAccount(this)._refreshLiveBadgesOnResume();
    }
    if (_liveVisible) {
      _HomeUpdates(this)._resumeHomeUpdates();
    } else {
      _HomeUpdates(this)._pauseHomeUpdates();
    }
  }

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// D-11: one Home map (and camera) for the sheet, the Radar list and the destination panel.
  final GlobalKey _homeMapKey = GlobalKey(debugLabel: 'home-map');
  final PanelController _panelController = PanelController();
  final PanelController _destinationPanelController = PanelController();
  late final AnimationController _goOnlinePulseController;
  late final AnimationController _radarSweepController;

  /// R15-4: one 10 s loop for the Radar's soft sweep (5 turns with trips
  /// found, 3 while scanning) and the black MATCH pulse (4 per loop).
  late final AnimationController _radarMotionController;
  final RadarOfferSound _offerSound = _HomeSoundNotice.newOfferSound();
  bool _offerSoundQueued = false;

  Timer? _onlineTransitionTimer;
  final _HomeGateState _gate = _HomeGateState(); // home_online_gate.dart

  /// Puts the top island back on the hidden total after 5 s untouched.
  Timer? _islandIdleTimer;

  /// Top island at launch: 0 small (arrow and menu), 1 grown to full
  /// width, 2 its screen on.
  int _islandWake = 0;
  Timer? _islandWakeTimer;

  /// Ends the "updating" dots once the last trip's money has settled.
  Timer? _lastTripSettleTimer;

  /// Trip whose money is still updating, if any.
  String? _lastTripPendingId;

  /// Message on the island's screen right now; each gets its own number
  /// so the screen plays its switch between two messages too.
  IslandMessage? _islandMessage;
  int _islandMessageSeq = 0;
  Timer? _islandMessageTimer;

  /// R13-1: "Finding trips" and short messages while waiting online.
  late final IslandWaitingController _islandWaiting = IslandWaitingController(
    tips: () => _HomeMapTopIsland(this)._waitingTips(),
  )..addListener(_islandWaitingListener);
  void _islandWaitingListener() {
    if (mounted) {
      setState(() {});
    }
  }

  late final _noFeed = OfferFeedDownWatch.of(_dispatch, _islandWaitingListener);

  void _islandMessagesListener() =>
      _HomeMapSheet(this)._onIslandMessagesChanged();
  void _lastTripListener() => _HomeMapSheet(this)._onLastTripChanged();
  void _rideCheckGateListener() => _HomeOfferRadar(this)._onRideCheckGate();
  Timer? _homeSheetPositionGuardTimer;
  Timer? _offerSimulationTimer;
  Timer? _directOfferTimer;
  Timer? _outsideOfferTimeoutTimer;
  Timer? _expandedDirectOfferTimer;
  Timer? _reservationOfferTimer;
  Timer? _reservationPopupTimer;

  /// The reservation sent to Home: it rises from the dock while online.
  final _HomeReservationState _reservation = _HomeReservationState();

  /// The smart gap before accepted rides, and rides Movera assigns.
  final _HomeScheduledState _scheduled = _HomeScheduledState();
  final _HomeAccountState _account = _HomeAccountState();
  late final _HomeExclusiveState _exclusive = _HomeExclusiveState(this);
  Timer? _radarOfferTwoTimer;
  Timer? _radarOfferThreeTimer;
  Timer? _homeRadarMatchResolutionTimer;
  Timer? _homeRadarNoticeTimer;
  Timer? _homeRadarExternalClaimTimer;
  Timer? _homeRadarExternalClaimCleanupTimer;
  final Map<String, Timer> _homeRadarLostMatchTimers = <String, Timer>{};
  final Map<String, Timer> _radarOfferTimeoutTimers = <String, Timer>{};
  final Map<String, _HomeRadarMatchState> _homeRadarMatchStates =
      <String, _HomeRadarMatchState>{};
  String? _homeRadarMatchingOfferId;

  /// A won offer whose trip opens as soon as Home is on top: a Radar
  /// Match, or an Exclusive Accept won while a screen covered Home.
  _HomeDirectOffer? _claimedHomeOffer;

  /// How [_claimedHomeOffer]'s trip was matched; null for a Radar Match.
  String? _claimedHomeSource;

  /// Decision 3: a rule took the driver offline while a claim was with
  /// dispatch; it applies once the claim is answered.
  bool _offlineHeld = false;
  late final DriverLocationRepository _driverLocationService;
  late final RouteRepository _roadRouteService;
  late final WaybillRepository _waybills;
  late final DispatchRepository _dispatch;
  SurgeMapController? _surgeMap; // home_updates.dart
  Set<Polygon> _surgePolygons = const {};
  StreamSubscription<List<RideOffer>>? _radarSubscription;
  StreamSubscription<OfferWithdrawal>? _withdrawalSubscription;
  List<RideOffer> _latestDispatchOffers = const <RideOffer>[];
  late final bool _ownsDispatch;
  late final DriverHomeAdminConfig _adminHomeConfig;
  bool _updatePromptShown = false;

  GoogleMapController? _mapController;
  final DriverCameraController _camera = DriverCameraController();
  GoogleDriverCameraPort? _cameraPort;
  RoadRoute? _cameraRoute;
  DriverLocation? _cameraLocation;
  StreamSubscription<DriverLocation>? _driverLocationSubscription;
  bool _hasLiveDriverLocation = false;
  bool _didCenterOnLiveLocation = false;
  // Until the arrow is drawn: one transparent pixel, never a Google pin.
  BitmapDescriptor _driverVehicleIcon = MoveraVehicleMarker.placeholder;
  double _driverHeading = 0;
  bool isPanelOpen = false;
  bool _blockMapGestures = false;
  bool _sheetPointerActive = false;
  double _mainPanelPosition = 0;
  final ValueNotifier<double> _panelSlidePosition = ValueNotifier<double>(0);

  /// Dispatch's time to accept an Exclusive offer (15 s by default).
  static Duration get _outsideOfferLifetime =>
      DriverOfferRules.current.exclusiveAcceptTime;

  /// How long a Radar trip can be picked once it shows in the Home list:
  /// Dispatch's time on the radar (15 s by default).
  static Duration get _radarOfferPickWindow =>
      DriverOfferRules.current.radarTime;
  final _HomeDriveMotion _motion = _HomeDriveMotion(); // §3.3 Radar limits
  double _sheetPointerVelocity = 0;
  double _sheetPointerTravel = 0;
  double _sheetPointerStartPos = 0;

  /// The finger that drags the sheet (its dock, its list or the radar).
  int? _sheetFinger;
  bool _sheetFingerTaken = false;
  double _sheetPointerLastY = 0;
  VelocityTracker _sheetVelocity = VelocityTracker.withKind(
    PointerDeviceKind.touch,
  );
  double _lastSnapHapticAt = -1;
  late final MoveraSnapSheetController _snapSheet;
  bool showRideRequests = false;

  /// The Radar list is sending a Match: Back keeps it open until dispatch
  /// answers, so a won trip still opens.
  final ValueNotifier<bool> _radarListClaiming = ValueNotifier<bool>(false);
  final RadarHiddenTrips _radarHidden = RadarHiddenTrips(); // u159
  /// Decision 4: the offer settings are locked while a claim is out.
  void _syncClaimLock() =>
      ClaimLock.set(mounted && _HomeOfferRules(this)._claimInFlight);
  bool isAccountActivated = true;
  bool _activationHold = false;
  late final DriverSessionController _driverSession;
  late final bool _ownsDriverSession;
  bool get _isOnline =>
      _liveVisible && _recoveryResolved && _driverSession.availableForOffers;
  bool get _isGoingOnline => _driverSession.isGoingOnline;
  // Offer orchestration lives in an extension, which cannot call setState.
  void _rebuild(VoidCallback update) {
    setState(update);
    _syncClaimLock();
  }

  void openDestinationPanel() => _HomeMapSheet(this).openDestinationPanel();
  bool _hasRideOffers = false;

  /// Green dot on the scheduled icon: on while any reservation request is
  /// still unanswered.
  bool get _hasScheduledRideOffers =>
      _adminHomeConfig.scheduledRides.hasOpenRequests &&
      ScheduledRideStore.openRequests.value > 0;

  /// What the top island's screen shows; a tap moves to the next face.
  _IslandFace _islandFace = _IslandFace.hidden;
  _HomeDirectOffer? _outsideRadarOffer;

  /// Demo: once an Exclusive offer was accepted, the next one is the cash one.
  bool _exclusiveDemoTaken = false;

  /// Q16: admin direct assigns already shown as Exclusive offers.
  final Set<String> _adminAssignsShown = <String>{};
  final List<_HomeDirectOffer> _radarHomeOffers = <_HomeDirectOffer>[];
  final List<_HomeDirectOffer> _pendingRadarHomeOffers = <_HomeDirectOffer>[];

  /// Radar offer opened in the compact list; null opens the first one.
  String? _radarExpandedOfferId;

  /// Why a Radar offer left the list, when it was not simply taken by
  /// another driver while this driver looked at it.
  final Map<String, _RadarOfferGone> _homeRadarGoneReasons =
      <String, _RadarOfferGone>{};

  /// Radar trips whose pick window ran out: still listed, Match faded.
  final Set<String> _radarOfferExpired = <String>{};

  /// D-04: when each listed Radar trip's pick window ends; a pause keeps it.
  final Map<String, DateTime> _radarOfferDeadlines = <String, DateTime>{};
  bool _destinationModeActive = false;
  bool _soonReservationReady = false;
  String? _destinationAddress;
  LatLng? _destinationPosition;
  DriverDestinationResult? _destinationTrip; // Confirmed distance and time.
  Timer? _destinationLimitTimer; // Admin's time limit (R13-9).
  _HomeDirectOffer? _destinationDemoExclusive; // Demo trip toward it.

  // ignore: prefer_final_fields
  Set<Marker> _markers = {};
  Set<Marker> _directOfferRouteMarkers = {};
  Set<Polyline> _directOfferRoutePolylines = {};
  Set<Marker> _destinationRouteMarkers = {};
  Set<Polyline> _destinationRoutePolylines = {};
  double _routeZoomStep = DriverRouteStyle.defaultZoom;
  bool _isDirectOfferRoutePreview = false;
  final MapPreviewGeneration _mapPreviews = MapPreviewGeneration();
  final _OfferRouteFrame _offerRouteFrame = _OfferRouteFrame();
  // Separate ownership for frequently refreshed GPS-to-destination roads.
  // An old routing response must never replace a route from a newer fix.
  final MapPreviewGeneration _destinationRoadRequests = MapPreviewGeneration();
  final CoalescingMapRouteRefresh _destinationRoadRefresh =
      CoalescingMapRouteRefresh();
  final MovingRouteRefresh _destinationRouteRefetch = MovingRouteRefresh();

  /// The last position the app sent the server, else the fallback, until
  /// this screen's own GPS read lands.
  late LatLng _driverPosition =
      LiveDriverServices.instance?.reporter.lastKnownPoint?.toLatLng() ??
      DriverStartCentre.fromHints().toLatLng();
  bool _startPositionKnown = false, _startLocationFailed = false;

  /// Owner: the very first start (nothing saved, no zone) shows the
  /// locating screen until the position, no made-up city; later starts
  /// open the map at once.
  Timer? _startWait;
  late final HomePlace _place = HomePlace(
    onChanged: () => _HomeStartPosition(this)._placeChanged(),
  );
  late final bool _firstStart =
      !StartCountryHints.knowsPlace &&
      DriverStartPosition.cached == null &&
      LiveDriverServices.instance?.reporter.lastKnownPoint == null;
  // Opens on the area around the driver (~10 km across), nearly flat.
  CameraPosition get _initialPosition => CameraPosition(
    target: _driverPosition,
    zoom: DriverCameraPolicy.exploreZoom,
    tilt: DriverCameraPolicy.tiltForZoom(DriverCameraPolicy.exploreZoom),
  );

  static const _HomeDirectOffer _veryCloseDirectOffer = _HomeDirectOffer(
    id: 'home-direct-close',
    category: 'Comfort',
    reason: ExclusiveReasons.nearby,
    riderName: 'Nils',
    riderTrips: 93,
    fare: '104,80 kr',
    driverEarnings: '78,60 kr', // demo sample, written out
    rating: '4.96',
    pickupMinutes: 3,
    pickupKm: 0.9,
    tripMinutes: 14,
    tripKm: 7.6,
    pickup: 'Kungsgatan 42, Stockholm',
    dropoff: 'Hornstull, Stockholm',
    pickupPosition: LatLng(59.3343, 18.0615),
    dropoffPosition: LatLng(59.3157, 18.0335),
  );

  static const _HomeDirectOffer _expandedDirectOffer = _HomeDirectOffer(
    id: 'home-direct-expanded',
    category: 'Premium',
    reason: ExclusiveReasons.bestMatch,
    riderName: 'Maja',
    riderTrips: 175,
    fare: '176,20 kr',
    driverEarnings: '132,15 kr', // demo sample, written out
    rating: '4.98',
    pickupMinutes: 8,
    pickupKm: 3.3,
    tripMinutes: 21,
    tripKm: 13.8,
    pickup: 'Odengatan 63, Stockholm',
    dropoff: 'Solna centrum, Solna',
    pickupPosition: LatLng(59.3449, 18.0472),
    dropoffPosition: LatLng(59.3603, 18.0009),
    cash: true,
    // A rider promotion: the rider pays 150 of the 176,20 kr fare; the
    // driver's 132,15 kr share means they owe Movera 17,85.
    cashToCollect: '150,00 kr',
  );

  late final SheetTrace _sheetTrace = SheetTrace(
    'home',
    () => _panelController.isAttached ? _panelController.panelPosition : 0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    isAccountActivated =
        DriverRuntimeConfig.current.skipAccountActivation ||
        !widget.accountPending;
    _ownsDriverSession = widget.sessionController == null;
    _driverSession =
        widget.sessionController ??
        DriverSessionController(initialOnline: widget.initialOnline);
    _driverSession.addListener(_onDriverSessionChanged);
    _radarListClaiming.addListener(_syncClaimLock);
    DrivingTimeClock.instance.sync(online: _driverSession.isOnline);
    _driverLocationService =
        widget.locationRepository ?? const DriverLocationService();
    _roadRouteService =
        widget.routeRepository ??
        RoadRouteService(api: LiveDriverServices.instance?.api);
    _waybills = widget.waybillRepository ?? InMemoryWaybillRepository.instance;
    _ownsDispatch = widget.dispatchRepository == null;
    _dispatch = widget.dispatchRepository ?? DemoDispatchRepository();
    _HomeUpdates(this)._startSurgeMap();
    if (widget.sessionController != null && widget.initialOnline) {
      _driverSession.setOnline(true);
    }
    _settleServerAfterStart();
    _adminHomeConfig =
        (widget.homeConfigRepository ?? const LocalDriverHomeConfigRepository())
            .load();
    if (_adminHomeConfig.destinationMode case final rules?) {
      DestinationModeRules.current = rules;
    }
    if (_adminHomeConfig.nextTrips case final rules?) {
      NextTripRules.current = rules;
    }
    ScheduledRideStore.applyAdmin(_adminHomeConfig.scheduledRides);
    ScheduledRideStore.openRequests.addListener(_onScheduledRequests);
    _HomeAccount(this)._startAccount();
    _HomeOnlineGate(this)._startOnlineGate();
    _goOnlinePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _radarSweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _radarMotionController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    );
    _HomeRadarMotion(this)._syncRadarAnimation(checkMotion: false);
    _snapSheet = MoveraSnapSheetController(
      panel: _panelController,
      vsync: this,
      reduceMotion: () => mounted && MediaQuery.disableAnimationsOf(context),
      panelShown: () => mounted && !showRideRequests && !hideMainPanel,
    );
    _HomeStartPosition(this)._restoreStartPosition();
    _HomeMapSheet(this)._prepareDriverVehicleMarker();
    _HomeMapSheet(this)._startDriverLocation();
    _HomeMapSheet(this)._startIslandWake();
    _waybills.lastListenable.addListener(_lastTripListener);
    IslandMessages.changes.addListener(_islandMessagesListener);
    RideCheckGate.listenable.addListener(_rideCheckGateListener);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_restoreActiveRideIfNeeded());
      _HomeAcceptNet(this)._startAcceptNet();
      _HomeMapSheet(this)._maybeShowAppUpdatePrompt();
      _HomeMapSheet(this)._showNextIslandMessage();
      _HomeReservation(this)._scheduleReservationPopup();
      _HomeScheduled(this)._startScheduled();
    });
  }

  bool _didAttemptActiveRideRestore = false;
  bool _recoveryResolved = false;

  Future<void> _restoreActiveRideIfNeeded({bool askServer = true}) async {
    if (_didAttemptActiveRideRestore) {
      return;
    }
    _didAttemptActiveRideRestore = true;
    _HomeLive(this)._tripCheckAsked(); // v0.18.154 P16c S-D6
    final repo = widget.activeRideRepository;
    if (repo == null) {
      if (mounted) {
        setState(() => _recoveryResolved = true);
        MinAppVersion.tripChecked.value = true; // v0.18.154 P16c: no repo
      }
      return;
    }
    PersistedActiveRide? snapshot;
    try {
      final journal = await CompletionJournal(active: repo).reconcile();
      if (mounted && journal == JournalReplayOutcome.quarantinedConflict) {
        IslandMessages.show(HomeIslandNotices.newerTripKept);
      } else if (mounted &&
          journal == JournalReplayOutcome.quarantinedCorrupt) {
        IslandMessages.show(HomeIslandNotices.recordSetAside);
      }
      snapshot =
          await _HomeLive(this)._savedTripUnlessOver(repo) ??
          (askServer ? await _HomeLive(this)._serverActiveTrip() : null);
    } on ActiveRideStorageUnavailable {
      // driver-u112: blocked storage holds no trip; Retry reads it again.
      _didAttemptActiveRideRestore = false;
      if (!mounted) {
        return;
      }
      setState(() => _recoveryResolved = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr.tripStorageUnavailable),
          persist: false,
          duration: _HomeRoutes.storageRetryShown,
          action: SnackBarAction(
            label: tr.retry,
            onPressed: () => _HomeRoutes(this)._retryActiveRideRestore(),
          ),
        ),
      ); // driver-r5-37
      return;
    } on ActiveRideUnreadable {
      _didAttemptActiveRideRestore = false;
      if (mounted) {
        await _offerUnreadableTripClosure(repo);
      }
      return;
    } catch (_) {
      _didAttemptActiveRideRestore = false;
      if (mounted) {
        _HomeMapSheet(this)._tripProblem(
          HomeIslandNotices.recoveryFailed,
          tr.savedTripCouldNotBeOpened,
        );
      }
      return;
    }
    if (!mounted) {
      return;
    }
    if (snapshot == null) {
      setState(() => _recoveryResolved = true);
      _HomeLive(this)._tripCheckAnswered(askServer); // v0.18.154 P16c
      return;
    }

    if (!snapshot.isFresh || !snapshot.hasVerifiedEndpoints) {
      final resume = await _HomeBack(this)._askUnresolvedTrip(snapshot);
      if (!mounted) {
        return;
      }
      if (resume != true) {
        return _HomeRecovery(this)._closeSavedTrip(repo, snapshot);
      }
    }

    setState(() => _recoveryResolved = true);
    _openRestoredRide(repo, snapshot);
  }

  void _openRestoredRide(
    ActiveRideRepository? repo,
    PersistedActiveRide snapshot,
  ) {
    DriverLog.info(
      'Restoring active ride ${snapshot.tripId} at ${snapshot.stage.name}',
    );
    _waybills.beginCurrent(_waybillFromSnapshot(snapshot));
    final next = snapshot.next;
    if (next != null) {
      _waybills.secureNext(_waybillFromQueued(next));
    }

    final page = pushSingle<void>(
      context,
      BottomToTopTransition(
        tripScreenFor(
          snapshot,
          start: TripScreenStart.saved,
          waybillRepository: _waybills,
          sessionController: _driverSession,
          locationRepository: _driverLocationService,
          routeRepository: _roadRouteService,
          activeRideRepository: repo,
          dispatchRepository: _dispatch,
          bookedStart: _scheduled.startedByTime == snapshot.tripId,
        ),
      ),
    );
    _HomeRecovery(this)._rideOpens(page);
  }

  /// Unreadable data never decodes on retry; offer an explicit closure that
  /// keeps the raw record in quarantine instead of a dead-end Retry loop.
  Future<void> _offerUnreadableTripClosure(ActiveRideRepository repo) async {
    final close = await askCloseUnreadableTrip(context);
    if (!mounted) {
      return;
    }
    if (close != true || repo is! UnreadableRideRecovery) {
      _HomeMapSheet(this)._tripProblem(
        HomeIslandNotices.unreadableTripOpen,
        tr.savedTripCouldNotBeRead,
        action: tr.review,
      );
      return;
    }
    try {
      await (repo as UnreadableRideRecovery).quarantineUnreadable();
    } catch (_) {
      if (mounted) {
        _HomeMapSheet(this)._tripProblem(
          HomeIslandNotices.unreadableTripNotClosed,
          tr.unreadableTripCouldNotBeClosed,
        );
      }
      return;
    }
    await _restoreActiveRideIfNeeded();
  }

  WaybillRecord _waybillFromSnapshot(PersistedActiveRide snapshot) {
    return WaybillRecord(
      tripId: snapshot.tripId,
      statusLabel: WaybillRecord.currentTrip,
      issuedAt:
          snapshot.acceptedAt ??
          snapshot.savedAt ??
          DateTime.now(), // driver-u114
      fare: snapshot.fare ?? '—',
      riderFare: snapshot.riderFare,
      driverBonus: WaybillRecord.bonusLabel(snapshot.driverBonus),
      pickupPay: WaybillRecord.bonusLabel(snapshot.pickupPay),
      service: snapshot.category ?? 'Movera',
      riderName: snapshot.riderName ?? WaybillRecord.riderUnavailable,
      pickup: snapshot.pickupAddress ?? '',
      dropoff: snapshot.waybillDropoff,
      source: snapshot.matchedVia ?? WaybillRecord.moveraRadarSource,
      driverName:
          WaybillRecord.moveraDriverName, // driver-r5-38: as a live trip
      vehicle: WaybillRecord.vehicleUnavailable,
      licensePlate: WaybillRecord.plateUnavailable,
      passengerCapacity: 4,
      paidByCash: snapshot.paidByCash,
    );
  }

  /// BQ-F1d: the server's saved total and lines, never a phone sum.
  WaybillRecord _waybillFromQueued(PersistedQueuedTrip next) =>
      next.securedWaybill();

  void _onDriverSessionChanged() {
    DrivingTimeClock.instance.sync(online: _driverSession.isOnline);
    _HomeUpdates(this)._syncSurgeMap();
    _HomeAccount(this)._syncDrivingLimit();
    if (!mounted) {
      return;
    }
    _HomeRadarMotion(this)._syncRadarAnimation();
    _HomeMapIsland(this)._dropUntrueOnlineWords();
    _HomeOfferRules(
      this,
    )._releaseHeldOffline(); // Decision 3: a won trip began.
    _HomeScheduled(this)._recheckLateScheduled();
    _HomeAccount(this)._followSuspension();
    if (_driverSession.activeTripId != null && _radarHomeOffers.isNotEmpty) {
      _HomeOfferRadar(this)._cancelAllOfferTimers();
      _HomeOfferRadar(this)._clearHomeOffersAfterFrame();
    } // u116
    if (_driverSession.consumeResumeHomeAfterTrip()) {
      setState(() {
        showRideRequests = false;
      });
      return;
    }
    setState(() {});
  }

  bool hideMainPanel = false;
  Timer? _destinationOpenTimer;

  @override
  Widget build(BuildContext context) {
    _syncOfferSound();
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _HomeSoundNotice(this)._homeTapped(),
      child: HomeEdgeFrame(
        map: _mapOnScreen,
        // UI-03: Back closes the overlay on top before it leaves Home.
        child: _HomeBack(this)._backScope(
          Scaffold(
            key: _scaffoldKey,
            onDrawerChanged: (open) =>
                _HomeExclusive(this)._drawerChanged(open),
            drawer: DriverSideMenu(
              isOnline: _isOnline,
              accountActive: isAccountActivated,
              dispatchRepository: _dispatch,
            ),
            body: showRideRequests
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      AbsorbPointer(
                        child: _HomeMapSheet(this)._buildRadarMapBackdrop(),
                      ),
                      ClipRect(
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 9.5, sigmaY: 9.5),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  const Color(
                                    0xFF172027,
                                  ).withValues(alpha: 0.46),
                                  const Color(
                                    0xFF6F7D80,
                                  ).withValues(alpha: 0.16),
                                  const Color(
                                    0xFFF4F7F8,
                                  ).withValues(alpha: 0.24),
                                ],
                                stops: const [0.0, 0.45, 1.0],
                              ),
                            ),
                          ),
                        ),
                      ),
                      PointerInterceptor(child: const SizedBox.expand()),
                      RideRequests(
                        destinationModeActive: _destinationModeActive,
                        destinationAddress: _destinationAddress,
                        destinationPosition: _destinationPosition,
                        sessionController: _driverSession,
                        waybillRepository: _waybills,
                        locationRepository: _driverLocationService,
                        routeRepository: _roadRouteService,
                        dispatchRepository: _dispatch,
                        activeRideRepository: widget.activeRideRepository,
                        offerFilter: _HomeOfferRules(this)._rideAllowed,
                        followsDestination: (o) => _HomeOfferRadar(
                          this,
                        )._followsDestination(o.dropoffPosition.toLatLng()),
                        towardPickupTime: _HomeScheduled(
                          this,
                        )._towardPickupTime,
                        claimPending: _radarListClaiming,
                        hiddenTrips: _radarHidden,
                        onCloseRides: (hasOffers) {
                          setState(() {
                            showRideRequests = false;
                            _hasRideOffers =
                                hasOffers || _radarHomeOffers.isNotEmpty;
                          });
                        },
                      ),
                    ],
                  )
                : hideMainPanel
                ? DestinationSetPanel(
                    key: const ValueKey<String>('destination-set-panel'),
                    address: _destinationAddress?.trim() ?? '',
                    controller: _destinationPanelController,
                    onClose: () {
                      setState(() {
                        hideMainPanel = false;
                      });
                    },
                    body: _HomeMapSheet(this).body(isDestinationPanel: true),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      SlidingUpPanel(
                        color: Colors.transparent,
                        backdropColor: Colors.transparent,
                        backdropOpacity: 0,
                        backdropEnabled: false,
                        backdropTapClosesPanel: false,
                        controller: _panelController,
                        margin: EdgeInsets.all(0),
                        minHeight: MoveraSheetMetrics.collapsedHeight,
                        padding: EdgeInsets.zero,
                        boxShadow: [],
                        isDraggable: _outsideRadarOffer == null,
                        // Our spring settles the sheet (see _snapHomeSheet): closed or
                        // open, never in between.
                        panelSnapping: false,
                        defaultPanelState: PanelState.CLOSED,
                        maxHeight: _HomeMapSheet(
                          this,
                        )._homeExpandedHeight(context),
                        // The map rises with the sheet, about a third as far, on the
                        // same spring.
                        parallaxEnabled: true,
                        parallaxOffset: _homeMapShare,
                        onPanelSlide: (double pos) {
                          _mainPanelPosition = pos;
                          _panelSlidePosition.value = pos;
                          if (!_sheetPointerActive) {
                            _HomeMapSheet(
                              this,
                            )._scheduleHomeSheetPositionGuard();
                          }
                          if (pos > 0.04) {
                            _HomeMapSheet(
                              this,
                            )._closeHomeFloatingPopupsForSheet();
                          }
                          final nextPanelOpen = pos > 0.3;
                          // A settled sheet covers only its own region. The exposed map
                          // remains pinchable; block input only during a sheet drag.
                          final nextBlockMap = _sheetPointerActive;
                          if (isPanelOpen != nextPanelOpen ||
                              _blockMapGestures != nextBlockMap) {
                            setState(() {
                              isPanelOpen = nextPanelOpen;
                              _blockMapGestures = nextBlockMap;
                            });
                          }
                        },
                        onPanelOpened: () {
                          _homeSheetPositionGuardTimer?.cancel();
                          _mainPanelPosition = 1;
                          _panelSlidePosition.value = 1;
                          _HomeMapSheet(
                            this,
                          )._closeHomeFloatingPopupsForSheet();
                          _HomeMapSheet(
                            this,
                          )._setMapGesturesBlocked(_sheetPointerActive);
                        },
                        onPanelClosed: () {
                          _homeSheetPositionGuardTimer?.cancel();
                          _mainPanelPosition = 0;
                          _panelSlidePosition.value = 0;
                          _sheetPointerActive = false;
                          if (isPanelOpen) {
                            setState(() {
                              isPanelOpen = false;
                            });
                          }
                          _HomeMapSheet(this)._setMapGesturesBlocked(false);
                        },
                        // The dock is the sheet's own bottom: it never moves or fades.
                        footer: _HomeMapSheet(this)._homeDockFooter(),

                        panelBuilder: (ScrollController sc) =>
                            _HomeMapPanels(this)._sheetPointer(
                              _activationHold && !isAccountActivated
                                  ? _HomeMapSheet(this)._inactiveSheetFace()
                                  : _HomeMapSheet(this).panelColumn(sc),
                            ),
                        body: Stack(
                          fit: StackFit.expand,
                          children: [
                            AbsorbPointer(
                              absorbing: _blockMapGestures,
                              child: _HomeMapSheet(this).body(),
                            ),
                            _HomeMapTopIsland(this)._homeMapDim(),
                          ],
                        ),
                      ),
                      _HomeMapTopIsland(this)._sheetEdgeLayer(),
                      _HomeMapPanels(this)._sheetDeadZoneLayer(),
                      _HomeOnlineGate(this)._reasonLayer(), // over radar
                      _HomeMapTopIsland(this)._homeRadarLayer(),
                      // Radar trips: their sheet over the dock.
                      _HomeRadarSheet(this)._radarSheetLayer(),
                      // A reservation request: its sheet over the dock, its orb on top.
                      _HomeReservation(this)._reservationLayer(),
                      // An Exclusive offer: the same sheet, its grey orb on top.
                      _HomeExclusive(this)._exclusiveLayer(),
                      _HomeSoundNotice(this)._soundNoticeLayer(), // G4 d.2
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  void _goOnline() {
    TraceLog.instance.online('go_online_tap', 'tap'); // v0.18.193
    if (_driverSession.isSuspended) {
      IslandMessages.show(HomeIslandNotices.accountOnHold);
      unawaited(showDriverSuspendedSheet(context, session: _driverSession));
      return;
    }
    if (!_recoveryResolved) {
      _HomeMapSheet(this)._tripProblem(
        HomeIslandNotices.recoveryPending,
        tr.finishOrCloseSavedTripBefore,
        action: tr.openSavedTrip,
      );
      return;
    }
    if (!isAccountActivated) {
      setState(() => _activationHold = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_panelController.isAttached) {
          return;
        }
        unawaited(_snapSheet.springTo(_HomeMapSheet(this)._inactiveSheetStop));
      });
      return;
    }
    if (_HomeAccount(this)._blocksGoingOnline()) {
      return;
    }
    if (_HomeOnlineGate(this)._blocksOnline()) {
      return;
    }
    if (_HomeRecovery(this)._heldTripBlocksOnline()) return;
    _onlineTransitionTimer?.cancel();
    _offerSimulationTimer?.cancel();
    _directOfferTimer?.cancel();
    _HomeOfferRadar(this)._cancelAllOfferTimers();
    _expandedDirectOfferTimer?.cancel();
    _radarOfferTwoTimer?.cancel();
    _radarOfferThreeTimer?.cancel();
    // New Year design 25: the slow low thump at the tap.
    unawaited(OnlineSwitchSound.tapped());

    setState(() {
      _HomeGoSwitch(this)._goSwitchReset();
      _driverSession.beginGoingOnline();
      _hasRideOffers = false;
      _islandFace = _IslandFace.hidden;
      _outsideRadarOffer = null;
      _radarHomeOffers.clear();
      _pendingRadarHomeOffers.clear();
      _soonReservationReady = false;
    });
    _HomeOfferRadar(this)._clearDirectOfferRoute();
    unawaited(_HomeMapSheet(this)._startDriverLocation(moveCamera: true));
    IslandMessages.show(HomeIslandNotices.online);
    // Owner 2026-11-26: an open sheet comes down on going online too.
    unawaited(_HomeMapSheet(this)._radarSheetDown());
    // A live build asks the server while the switch animates.
    final serverAnswer = _HomeLive(this)._askServerOnline();

    _onlineTransitionTimer = Timer(
      const Duration(milliseconds: 1400),
      () async {
        if (!mounted) {
          return;
        }
        if (serverAnswer != null &&
            !await _HomeLive(this)._serverAgreed(serverAnswer)) {
          return;
        }
        setState(() {
          _driverSession.completeGoingOnline();
        });
        // Owner 2026-11-26; New Year design 27: the online sound starts
        // the moment "ON" shows up (HomeGoButton.onOnShown).
        _HomeOfferRadar(this)._scheduleVisibleOffers();
      },
    );
  }

  /// [sheetDown] false: the red button's going-offline look brings the
  /// sheet down when it ends (home_go_switch.dart).
  Future<void> _goOffline({bool notice = true, bool sheetDown = true}) async {
    final radarListOpen = showRideRequests; // driver-u118: it closes too.
    _HomeGoSwitch(this)._goOnlineSoundCancel();
    _destinationOpenTimer?.cancel();
    if (notice) {
      IslandMessages.show(HomeIslandNotices.offline);
    }
    _HomeLive(this)._tellServerOffline();
    hideMainPanel = false;
    unawaited(_radarSubscription?.cancel() ?? Future<void>.value());
    _radarSubscription = null;
    unawaited(_withdrawalSubscription?.cancel());
    _latestDispatchOffers = const <RideOffer>[];
    _onlineTransitionTimer?.cancel();
    _offerSimulationTimer?.cancel();
    _directOfferTimer?.cancel();
    _HomeOfferRadar(this)._cancelAllOfferTimers();
    _expandedDirectOfferTimer?.cancel();
    _radarOfferTwoTimer?.cancel();
    _radarOfferThreeTimer?.cancel();
    _offlineHeld = false;

    setState(() {
      _driverSession.setOnline(false);
      _hasRideOffers = false;
      _outsideRadarOffer = null;
      _radarHomeOffers.clear();
      _pendingRadarHomeOffers.clear();
      _destinationModeActive = false;
      _destinationAddress = null;
      _destinationPosition = null;
      _destinationRouteMarkers = {};
      _destinationRoutePolylines = {};
      _soonReservationReady = false;
      showRideRequests = false;
    });
    _destinationLimitTimer?.cancel();
    DestinationModeSession.instance.ended();
    _HomeMapSheet(this)._clearDemoDestinationTrips();
    _HomeOfferRadar(this)._clearDirectOfferRoute();
    if (!radarListOpen && sheetDown) {
      await _HomeMapSheet(this)._radarSheetDown();
    } // Its sheet is not mounted.
  }

  void _openRideOffers() {
    if (!_HomeOfferRadar(this)._radarListMayOpen()) return;
    if (_mainPanelPosition > 0.04 || isPanelOpen) return;
    _HomeMapPanels(this)._stopSheetForList();
    setState(() {
      showRideRequests = true;
      _hasRideOffers = _radarHomeOffers.isNotEmpty;
    });
  }

  void _onScheduledRequests() {
    if (mounted) {
      _HomeReservation(this)._onScheduledRequestsChanged();
    }
  }

  void _openScheduledRides() {
    pushSingle(
      context,
      MaterialPageRoute(
        builder: (_) => ScheduledRidesScreen(dispatchRepository: _dispatch),
      ),
    );
  }

  /// T18 (owner approved 27 Dec): Home's blue button. ONE tap on "Go" goes
  /// online (the same call as before; the face charges while it runs).
  /// Online with the sheet down it says "ON" and a tap does nothing; with
  /// the sheet up "OFF" and a stop hand, and ONE tap goes offline (no hold,
  /// no ring). Today's other states keep their behaviour and their word.
  /// One button the whole time: a thin ring fills (1.6 s) going online
  /// and empties back (1.6 s) going offline; no glow, no flash.
  Widget _goButton({required bool sheetUp}) {
    return AnimatedBuilder(
      animation: _goOnlinePulseController,
      builder: (context, _) {
        final HomeGoFace face;
        final VoidCallback? onTap;
        final String label;
        if (_isOnline) {
          face = sheetUp
              ? HomeGoStatus(tr.orbGoOff, hand: true)
              : HomeGoStatus(tr.orbGoOn);
          // A Match or Accept already sent is answered first, as before
          // (_confirmGoOffline). Sheet down a tap does nothing, except
          // with trips waiting: then it opens the Radar list as today,
          // the one way back to them (Boss, 27 Dec); the face stays "ON".
          onTap = sheetUp
              ? () => unawaited(_confirmGoOffline(redButton: true))
              : _HomeMapPanels(this)._radarTripsFound
              ? () => unawaited(_HomeMapPanels(this)._openTripsFromSheet())
              : null;
          label = sheetUp ? tr.tapToGoOffline : tr.orbGoOn;
        } else if (_HomeGoSwitch(this)._goStopping) {
          // New Year designs 22 + 25: the red button goes offline.
          face = const HomeGoStopping();
          onTap = null;
          label = tr.fleetOffline;
        } else if (_isGoingOnline) {
          face = const HomeGoCharge();
          // As before: a tap while it starts stops looking.
          onTap = _HomeOnlineGate(this)._stopLooking;
          label = tr.connecting;
        } else {
          final suspended = _driverSession.isSuspended;
          // Q25/Q26: resting after the driving limit, or an expired
          // document. Their word stays; only plain offline says "Go".
          final hold = suspended ? null : _HomeAccount(this)._onlineHold();
          face = suspended
              ? HomeGoStatus(tr.orbPaused)
              : hold != null
              ? HomeGoStatus(hold.status)
              : _activationHold
              ? HomeGoStatus(tr.statusHold)
              : HomeGoWord(tr.orbGo);
          onTap = _goOnline;
          label = suspended
              ? tr.tapForDetails
              : hold?.subtitle ??
                    (_activationHold ? tr.notActive : tr.tapToScan);
        }
        return GestureDetector(
          // The radar's old tap key: the same place to tap, so every flow
          // that taps it (go online, the hold sheet) stays the same.
          key: const ValueKey<String>('trip-radar-touch-target'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: HomeGoButton(
            key: const ValueKey<String>('home-go'),
            face: face,
            light: _isOnline,
            online: _driverSession.availableForOffers,
            semanticsLabel: label,
            onOnShown: _HomeGoSwitch(this)._goOnShown,
            onStopVanishing: _HomeGoSwitch(this)._goStopVanishing,
            onStopped: () => unawaited(_HomeGoSwitch(this)._goStopped()),
          ),
        );
      },
    );
  }

  /// T18 / DESIGN 28: the bar's right icon: the Menu's four rows in a glass
  /// pop-up in the middle of the screen, the same pages and the same badge
  /// as the Menu.
  void _openQuickPages() {
    final session = accountSessionOf(context);
    void open(Widget page) =>
        pushSingle(context, MaterialPageRoute<void>(builder: (_) => page));
    unawaited(
      HomeQuickPages.show(
        context,
        pages: [
          HomeQuickPage(
            key: 'home-quick-wallet',
            icon: MoveraIcon.wallet,
            label: tr.wallet,
            onOpen: () => open(walletScreen()),
          ),
          HomeQuickPage(
            key: 'home-quick-history',
            icon: MoveraIcon.history,
            label: tr.quickHistory,
            onOpen: () => open(rideHistoryScreen()),
          ),
          HomeQuickPage(
            key: 'home-quick-notifications',
            icon: MoveraIcon.bell,
            label: tr.notifications,
            badge: () => driverUnreadBadge(session),
            badgeChanges: session?.unreadNotifications,
            onOpen: () => open(
              session != null
                  ? notificationsScreen(account: session)
                  : notificationsScreen(dispatchRepository: _dispatch),
            ),
          ),
          HomeQuickPage(
            key: 'home-quick-scheduled',
            icon: MoveraIcon.calendar,
            label: tr.scheduled,
            onOpen: _openScheduledRides,
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _startWait?.cancel();
    _place.dispose();
    _camera.dispose();
    final ownedRouting = _roadRouteService;
    if (widget.routeRepository == null && ownedRouting is RoadRouteService) {
      ownedRouting.dispose();
    }
    ScheduledRideStore.openRequests.removeListener(_onScheduledRequests);
    _locationEpoch++;
    _reservationPopupTimer?.cancel();
    _offerRouteFrame.dispose();
    _destinationLimitTimer?.cancel();
    _reservation.release?.cancel();
    _reservation.fade.cancel();
    _scheduled.dispose();
    _HomeAccount(this)._stopAccount();
    _HomeOnlineGate(this)._stopOnlineGate();
    _HomeAcceptNet(this)._stopAcceptNet();
    WidgetsBinding.instance.removeObserver(this);
    driverRouteObserver.unsubscribe(this);
    driverRouteObserver.pages.unsubscribe(_pageCover);
    _sheetTrace.dispose();
    _destinationOpenTimer?.cancel();
    _radarSubscription?.cancel();
    _withdrawalSubscription?.cancel();
    _homeSheetPositionGuardTimer?.cancel();
    _goOnlinePulseController.dispose();
    _surgeMap?.dispose();
    _onlineTransitionTimer?.cancel();
    _HomeGoSwitch(this)._disposeGoSwitch();
    _islandIdleTimer?.cancel();
    _islandWakeTimer?.cancel();
    _lastTripSettleTimer?.cancel();
    _waybills.lastListenable.removeListener(_lastTripListener);
    IslandMessages.changes.removeListener(_islandMessagesListener);
    RideCheckGate.listenable.removeListener(_rideCheckGateListener);
    _islandMessageTimer?.cancel();
    _islandWaiting.dispose();
    _noFeed.dispose();
    _radarListClaiming.removeListener(_syncClaimLock);
    _radarListClaiming.dispose();
    ClaimLock.set(false);
    _offerSimulationTimer?.cancel();
    _directOfferTimer?.cancel();
    _HomeOfferRadar(this)._cancelAllOfferTimers();
    _expandedDirectOfferTimer?.cancel();
    _radarOfferTwoTimer?.cancel();
    _radarOfferThreeTimer?.cancel();
    _homeRadarMatchResolutionTimer?.cancel();
    _homeRadarNoticeTimer?.cancel();
    _homeRadarExternalClaimTimer?.cancel();
    _homeRadarExternalClaimCleanupTimer?.cancel();
    _driverLocationSubscription?.cancel();
    _radarSweepController.dispose();
    _radarMotionController.dispose();
    _HomeSoundNotice(this)._disposeSound();
    _panelSlidePosition.dispose();
    _snapSheet.dispose();
    _exclusive.dispose();
    _mapController = null;
    _driverSession.removeListener(_onDriverSessionChanged);
    if (_ownsDriverSession) {
      _driverSession.dispose();
    }
    final dispatch = _dispatch;
    if (_ownsDispatch && dispatch is DemoDispatchRepository) {
      dispatch.dispose();
    }
    super.dispose();
  }
}
