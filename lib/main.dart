import 'dart:async';

import 'package:movera/presentation/common/chat/trip_call.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:movera/core/safety/kept_ride_checks.dart';
import 'package:movera/core/safety/sos_not_sent_notice.dart';
import 'package:movera/core/session/driver_composition_guard.dart';
import 'package:movera/core/session/driver_route_observer.dart';

import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/logging/global_error_hooks.dart';
import 'package:movera/core/logging/crash_catcher_start.dart';
import 'package:movera/core/logging/crash_reports.dart';
import 'package:movera/core/logging/restart_watch.dart';
import 'package:movera/core/logging/driver_log.dart';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/content/driver_content_gate.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/presentation/driver/content/stale_position_banner.dart';
import 'package:movera/core/l10n/driver_framework_texts.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/phone_country_default.dart';
import 'package:movera/core/auth/secure_token_store.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/auth/session_gate.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/widgets/demo_mode_banner.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:movera/core/admin/driver_home_config_repository.dart';
import 'package:movera/core/dispatch/demo_dispatch_repository.dart';
import 'package:movera/core/dispatch/destination_mode_session.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/live/driver_app_resume.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/reservations_refresh.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/location/driver_start_warmup.dart';
import 'package:movera/widgets/driver_map_web_bridge_stub.dart'
    if (dart.library.js_interop) 'package:movera/widgets/driver_map_web_bridge.dart'
    as map_bridge;
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/prefs_active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/core/ride/open_trip_screens.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:movera/core/privacy/start_clean_up.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/settings/server_settings_sync.dart';
import 'package:movera/core/routing/road_route_service.dart';
import 'package:movera/core/safety/demo_safety_alert_repository.dart';
import 'package:movera/core/safety/live_safety_alert_repository.dart';
import 'package:movera/core/safety/safety_alert_repository.dart';
import 'package:movera/core/safety/ride_check_log.dart';
import 'package:movera/core/safety/ride_check_services.dart';
import 'package:movera/core/session/account_suspension.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/session/driver_session_repository.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/common/chat/local_chat_messages.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:movera/widgets/layout_viewport.dart';
import 'package:movera/core/push/push_platform.dart';
import 'package:movera/core/push/push_registrar.dart';
import 'package:movera/core/push/offer_push.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/sound/offer_sound_sync.dart';
import 'package:movera/presentation/driver/sound/driver_alert_frame.dart';
import 'package:movera/core/phone/phone_checks.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/push/push_explanation.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/platform/safe_area_insets.dart';
import 'package:movera/core/web/web_splash.dart';
import 'package:movera/core/preview/preview_mode.dart';
import 'package:movera/core/movera_scroll_behavior.dart';
import 'package:movera/core/auth/biometric/biometric_platform.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens.dart';
import 'package:movera/core/scheduled/preferred_areas.dart';

Future<void> main() async {
  // TestFlight 124: the boot trace measures everything before runApp.
  DriverAppearance.markBootStart();
  WidgetsFlutterBinding.ensureInitialized();
  PreviewMode.readFromUrl();
  validateDriverComposition(production: driverProductionRequested);
  installGlobalErrorHooks();
  // Owner REMINDERS 144/145: the position read starts with the intro (a
  // signed-in driver whose location is already allowed; never a prompt).
  // Home and the online sender reuse this one read.
  unawaited(
    DriverStartWarmup.start(
      signedIn: _signedInAtStart,
      allowedWithoutAsking: DriverStartWarmup.allowedNow,
      read: const DriverLocationService().getCurrentPosition,
      warmMap: map_bridge.requestMaps,
    ),
  );
  // Round 4: the zone's default language, then the driver's saved choice.
  // A slow or broken store never holds the first frame for long.
  DriverLanguage.applyZone(const DriverHomeAdminContentService().languages);
  // Contract v0.18.2 (owner 2026-10-30): the phone field starts in Sweden
  // or France from what this phone knows, and until a language is picked
  // the app speaks the phone's language ("Phone language (Recommended)").
  try {
    await StartCountryHints.load().timeout(const Duration(seconds: 2));
  } catch (_) {
    // The device region decides.
  }
  DriverLanguage.applyDevice(
    phoneLanguage: deviceLanguage(),
    startCountry: defaultPhoneCountry().iso,
  );
  DriverLanguage.followDevice(deviceLanguage);
  try {
    await DriverLanguage.restore().timeout(const Duration(seconds: 2));
  } catch (_) {
    // The phone's language stays.
  }
  // Dark mode S1: Auto reads the sun at the position the app already has
  // (nothing new saved, no permission asked). With the build flag off
  // (every release until the owner's yes) this does nothing: always light.
  if (DriverAppearance.isOn) {
    await DriverAppearance.boot(
      live: () => LiveDriverServices.instance?.reporter.lastKnownPoint,
    );
  } else {
    // TestFlight 124: no saved look for the phone's start screen (it
    // follows the phone, as before dark mode).
    DriverAppearance.bootOff();
  }
  DriverAppearance.traceBootDone();
  runApp(const MoveraApp());
  // Owner 2026-11-03 (LT-2): index.html shows the Movera loading screen while
  // the app downloads; clear it once Flutter has painted its first frame.
  WidgetsBinding.instance.addPostFrameCallback((_) => dismissWebSplash());
}

/// A kept session (or the demo, which has none), outside an admin preview.
Future<bool> _signedInAtStart() async {
  if (PreviewMode.current.active) return false;
  if (!DriverRuntimeConfig.current.authRequired) return true;
  final access = await SecureTokenStore().readAccess();
  return access != null && access.isNotEmpty;
}

/// App composition root.
///
/// Long-lived frontend dependencies are created here and injected down into
/// feature screens. When backend adapters replace the current frontend
/// implementations, screen code does not need to change.
class MoveraApp extends StatefulWidget {
  const MoveraApp({
    super.key,
    this.locationRepository,
    this.tokenStore,
    this.httpClient,
  });

  /// Defaults to the device GPS. Tests inject a scripted source so the app
  /// root never depends on host location services.
  final DriverLocationRepository? locationRepository;

  /// Round 4 sign-in: where the session's tokens live. Defaults to the
  /// secure store (Keychain/Keystore, web localStorage); tests inject a
  /// memory store.
  final TokenStore? tokenStore;

  /// The HTTP client the API calls go through. Tests inject a fake.
  final http.Client? httpClient;

  @override
  State<MoveraApp> createState() => _MoveraAppState();
}

class _MoveraAppState extends State<MoveraApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final DriverSessionRepository _sessionStore;
  late final DriverSessionController _session;
  late final WaybillRepository _waybills;
  late final DriverLocationRepository _location;
  late final RoadRouteService _routing;
  late final DispatchRepository _dispatch;
  late final DriverHomeConfigRepository _homeConfig;
  late ActiveRideRepository _activeRide;
  late final SafetyAlertRepository _safetyAlerts;
  late final RideCheckServices _rideCheck;
  late final TokenStore _tokens;
  late final http.Client _http;
  late final ApiClient _api;
  late final AuthController _auth;
  late final DriverAccountSession _account;

  /// Live builds only (MOVERA_AUTH_REQUIRED): dispatch, availability,
  /// location and trip steps through movera-server. Null in the demo.
  LiveDriverServices? _live;
  PushRegistrar? _push;

  /// G4-E6: tells the web push whether offer pushes may vibrate.
  VoidCallback? _offerAlertsToPush;
  ReservationsRefresh? _reservationsRefresh;

  /// Live builds: tells [LiveDriverServices] when the app is back on screen.
  AppLifecycleListener? _lifecycle;

  /// Live builds: crash and error reports to movera-server.
  CrashReportSink? _crashReports;

  @override
  void initState() {
    super.initState();
    validateDriverComposition(production: driverProductionRequested);
    // v0.18.154 P16c review S-D5: a live release build knows its version.
    validateDriverAppVersion(
      releaseBuild: kReleaseMode,
      liveBuild: DriverRuntimeConfig.current.authRequired,
      version: driverAppVersion,
    );
    // Round 4 sign-in: the real API, with the session's tokens. With
    // MOVERA_AUTH_REQUIRED off (the demo) nothing here is called until a
    // logout, which then only clears a session that was never there.
    // Contract v0.18.25: an admin preview runs on its read-only token only.
    final preview = PreviewMode.current;
    _tokens = preview.active
        ? PreviewTokenStore(preview.token!)
        : widget.tokenStore ?? SecureTokenStore();
    _http = widget.httpClient ?? http.Client();
    _api = ApiClient(
      client: _http,
      baseUri: DriverRuntimeConfig.current.apiBaseUri,
      tokens: _tokens,
      onSessionExpired: _sessionExpired,
    );
    // v0.18.189 (contract.json#biometricSignIn): Face ID sign-in on a live
    // iPhone / Android build (never the web, the demo or an admin preview).
    if (DriverRuntimeConfig.current.authRequired &&
        !preview.active &&
        !kIsWeb) {
      BiometricSignIn.instance ??= BiometricSignIn(
        api: _api,
        device: LocalAuthDevice(),
        // Fable review 2026-12-02 (A1): Android behind a per-use Keystore key.
        vault: defaultTargetPlatform == TargetPlatform.android
            ? AndroidKeystoreVault()
            : SecureBiometricVault(),
        prefs: SecureBiometricPrefs(),
        accessToken: _tokens.readAccess,
        // Fable review 2026-12-02 (A6): the masked number on every enrol.
        currentPhone: () async {
          final phone = (await _api.get('/api/v1/driver/profile'))['phone'];
          return phone is String ? phone : null;
        },
      );
      // The install id goes on the next SMS / Apple / Google sign-in (S1).
      unawaited(BiometricSignIn.instance!.installId());
      if (defaultTargetPlatform == TargetPlatform.android) {
        unawaited(
          BiometricSignIn.instance!.migrateVault(
            dropLegacy: AndroidKeystoreVault.dropLegacy,
          ),
        );
      }
    }
    // Contract v0.16.0 (owner 2026-10-29, "Add automatic and add this in
    // term and condition"): a live build sends crashes and reported errors
    // on its own, scrubbed, with the driver's token when signed in. The
    // demo has no server to send them to.
    if (DriverRuntimeConfig.current.authRequired) {
      final version = CrashReports.splitVersion(driverAppVersion);
      final reports = _crashReports = CrashReportSink(
        baseUri: DriverRuntimeConfig.current.apiBaseUri,
        client: _http,
        accessToken: _tokens.readAccess,
        appVersion: version.version,
        build: version.build,
        platform: CrashReports.platformName(),
        next: DriverLog.sink,
      );
      DriverLog.sink = reports.call;
      // v0.18.158 (owner 2026-11-24 "Add to admin all kind of crash"): the
      // last run's unclean end, the running marker, the freeze watch, the
      // main isolate's errors and the unsent reports.
      unawaited(startDriverCrashCatcher(reports));
      // Owner 2026-11-07 ("5. Mouchard redémarrage"): proof of a page
      // that iOS restarts from zero (live web builds only).
      RestartWatch.instance = startRestartWatch(
        report: (message) => reports.report(
          message,
          StackTrace.empty,
          kind: CrashReports.kindError,
        ),
      );
    }
    _auth = AuthController(
      repository: AuthRepository(api: _api, tokens: _tokens),
      // Contract v0.18.2 `auth.beforeSignIn`: the signed-in calls start
      // after the sign-in, not on the sign-in screen.
      onSignedIn: _signedIn,
      onSignedOut: () => _live?.signedOut(),
    );
    _account = DriverAccountSession(repository: DriverAccountRepository(_api));
    // G9 live 2026-11-02: a language pick is saved to the account (live).
    DriverLanguage.saveToAccount = DriverRuntimeConfig.current.authRequired
        ? _account.saveLanguage
        : null;
    _sessionStore = MemoryDriverSessionRepository();
    _session = DriverSessionController(repository: _sessionStore);
    followAccountStatus(_account, _session);
    _api.onAccountSuspended = _session.suspend;
    _waybills = InMemoryWaybillRepository.instance;
    _location = widget.locationRepository ?? const DriverLocationService();
    // Live builds take driving routes from movera-server (owner decision
    // 2026-10-27); the demo keeps asking the OSRM host directly.
    _routing = RoadRouteService(
      api: DriverRuntimeConfig.current.authRequired ? _api : null,
    );
    // A live build takes its offers from the server and tells it when the
    // driver goes online, where the car is and each trip step; the demo
    // keeps its in-process dispatch.
    if (DriverRuntimeConfig.current.authRequired) {
      final live = _live = LiveDriverServices(
        client: _http,
        origin: DriverRuntimeConfig.current.apiBaseUri,
        tokens: _tokens,
        api: _api,
        location: _location,
      );
      LiveDriverServices.instance = live;
      // Audit 2026-11-20 item 1: an SOS not confirmed before the app
      // stopped is sent again now.
      unawaited(DriverSos(api: live.api).retryPending());
      // The same for Ride check reports Movera has not confirmed.
      unawaited(KeptRideChecks(api: live.api).retryPending());
      // Owner 2026-11-20 "Show 'SOS not sent'": a dialog until OK, also
      // after a lock, the background or a restart.
      SosNotSentNotice.instance.attach(() => _navigatorKey.currentContext);
      DriverSos.onExpired = () => unawaited(SosNotSentNotice.instance.raise());
      // v0.18.38 §62 (fix job 8, owner G15 "Both rider and driver"): the
      // rider's in-app call rings here: the call screen with Answer /
      // Decline opens over whatever screen is up.
      live.calls.onIncoming = (session) {
        final context = _navigatorKey.currentContext;
        if (context != null && context.mounted) {
          unawaited(openIncomingCall(context, session));
        }
      };
      // BASE B13 (contract v0.18.26 §47): Ride preferences and Emergency
      // contacts are kept on the server too.
      SettingsRepository.remote = ServerSettingsSync(
        api: _api,
        signedIn: () async => (await _tokens.readAccess())?.isNotEmpty == true,
      );
      // G3-D2: a live build never shows the demo's sample performance.
      DriverPerformanceConfig.liveBuild = true;
      // G3-D1: one real notification list (the server's), no demo list.
      DriverNotificationFeed.instance.useLive();
      // Contract v0.18.3 R7: push after sign-in (web build; see docs/push.md).
      final pushPlatform = createPushPlatform();
      final push = _push = PushRegistrar(
        platform: pushPlatform,
        api: ApiPushApi(
          _api,
          app: 'driver',
          appVersion: CrashReports.splitVersion(driverAppVersion).version,
          locale: () => DriverLanguage.current.value,
        ),
        store: PrefsPushStore(),
        explain: _explainPush,
      );
      pushPlatform.onOpen(_openPush);
      // G4-E6: offer pushes vibrate only while the driver's own Vibrate
      // setting is on; the web service worker reads it from here.
      void offerAlertsToPush() => pushPlatform.setOfferAlerts(
        vibrate: OfferAlertSettings.vibrate.value,
      );
      _offerAlertsToPush = offerAlertsToPush;
      OfferAlertSettings.vibrate.addListener(offerAlertsToPush);
      offerAlertsToPush();
      // The offline card's "Turn on" notifications registers push too.
      DevicePhoneChecks.notificationsAllowed = () => unawaited(push.signedIn());
      // A set-up that had no network is tried again when he goes online.
      live.presence.onOnline = () => unawaited(push.wentOnline());
      // L-a Q7 "Live push" (contract v0.18.45 §68): the booked rides are
      // read at sign-in, on each stream reconnect and on each
      // driver_reservations_changed, at most once every 2 s.
      final reservationsRefresh = _reservationsRefresh = ReservationsRefresh(
        read: () => ScheduledRideStore.syncFromServer(live.reservations),
      );
      live.onReservationsStale = reservationsRefresh.request;
      ForegroundNotices.instance.onBookedRides = reservationsRefresh.request;
      live.afterSignedIn = () {
        // No demo or earlier driver's rides survive a sign-in.
        ScheduledRideStore.clearRides();
        reservationsRefresh.request();
        unawaited(
          push.signedIn().then((_) {
            final launch = pushPlatform.takeLaunchOpen();
            if (launch != null) _openPush(launch);
          }),
        );
      };
      live.attach(_session);
      // Contract v0.18.5 `legal` (G1-B2): the country's terms and privacy
      // policy (no token) on start and each time the app comes back.
      final legal = DriverLegal.instance..api = _api;
      unawaited(legal.start(country: defaultPhoneCountry().iso));
      _lifecycle = AppLifecycleListener(
        onResume: () => driverAppResumed(live: live, legal: legal),
      );
      _dispatch = live.dispatch;
    } else {
      _dispatch = DemoDispatchRepository();
    }
    _homeConfig = const LocalDriverHomeConfigRepository();
    _activeRide = PrefsActiveRideRepository();
    // Ride check answers (contract v0.12.0 §22): a live build reports them
    // to movera-server; the demo keeps its in-memory outbox.
    final liveServices = _live;
    _safetyAlerts = liveServices != null
        ? LiveSafetyAlertRepository(
            api: _api,
            fix: () => DriverSos.lastPlaceOf(liveServices),
          )
        : DemoSafetyAlertRepository();
    _rideCheck = RideCheckServices(
      alerts: _safetyAlerts,
      log: PrefsRideCheckLog(),
    );
    // A session kept from an earlier start: the local data must be his
    // before anything reads it (the restores below, the gate's Home).
    // The demo has no session and never touches the token store.
    _startClaim = DriverRuntimeConfig.current.authRequired
        ? _claimKeptSession()
        : Future<void>.value();
    _startCleanUp = StartCleanUp(_startClaim);
    unawaited(
      _startClaim.then((_) {
        if (!mounted) return;
        unawaited(_session.restore());
        // G4-E6: the driver's Vibrate setting for offers, from the first
        // frame.
        unawaited(
          OfferAlertSettings.restore().then((_) => OfferSoundSync.signedIn()),
        );
        // Offers follow the saved Ride-preferences choice from the first
        // frame.
        unawaited(DriverCategoryChoice.restore());
      }),
    );
    DriverLanguage.current.addListener(_languageChanged);
  }

  /// A new language: the app's texts are read in `build`, so every screen
  /// builds again in place (trip and offer state stay as they are).
  void _languageChanged() {
    if (!mounted) return;
    setState(() {});
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  void dispose() {
    DriverLanguage.current.removeListener(_languageChanged);
    _reservationsRefresh?.dispose();
    final offerAlerts = _offerAlertsToPush;
    if (offerAlerts != null) {
      OfferAlertSettings.vibrate.removeListener(offerAlerts);
    }
    _session.dispose();
    _routing.dispose();
    final dispatch = _dispatch;
    if (dispatch is DemoDispatchRepository) {
      dispatch.dispose();
    }
    _lifecycle?.dispose();
    final reports = _crashReports;
    if (reports != null) {
      if (reports.next != null) DriverLog.sink = reports.next!;
      reports.dispose();
    }
    final live = _live;
    if (live != null) {
      unawaited(live.dispose());
      if (identical(LiveDriverServices.instance, live)) {
        LiveDriverServices.instance = null;
      }
    }
    if (_safetyAlerts case final DemoSafetyAlertRepository demo) demo.dispose();
    if (widget.httpClient == null) _http.close();
    super.dispose();
  }

  /// The refresh was refused: the tokens are gone (ApiClient cleared them).
  /// A build that requires a session goes back to Sign in; the demo path
  /// never gets here.
  Future<void> _sessionExpired() async {
    if (!DriverRuntimeConfig.current.authRequired) return;
    _live?.signedOut();
    _push?.sessionOver();
    // A refused session (401): a kept SOS is told as not sent and dropped,
    // so it never goes with whoever signs in next.
    unawaited(DriverSos.signedOut());
    unawaited(KeptRideChecks.signedOut());
    // Checker blocker 1 / HIGH 2: no terms screen over Sign in.
    unawaited(DriverLegal.instance.signedOut());
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    showDriverSignIn(navigator, _signIn);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutViewport(
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        splitScreenMode: true,
        useInheritedMediaQuery: true,
        // Dark mode S1: with the build flag off (the web; owner 2026-12-31:
        // on in the iOS and Android builds) the app is always light and none
        // of this is built.
        builder: (_, __) => DriverAppearance.isOn
            ? ValueListenableBuilder<ThemeMode>(
                valueListenable: DriverAppearance.themeMode,
                builder: (_, themeMode, __) => _app(themeMode),
              )
            : _app(ThemeMode.light),
      ),
    );
  }

  Widget _app(ThemeMode themeMode) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      navigatorObservers: [driverRouteObserver],
      title: 'Movera Driver',
      debugShowCheckedModeBanner: false,
      // Owner 2026-11-24: nothing bounces past its edge on iOS.
      scrollBehavior: const MoveraScrollBehavior(),
      locale: Locale(DriverLanguage.current.value),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // en, fr and sv only: the web build carries no other language.
        ...driverFrameworkTexts,
      ],
      // G3-D7: dialogs in Movera black/green, never default purple
      // (moveraLightTheme keeps that exactly). Dark mode S1: the dark
      // theme, used only with the build flag on.
      theme: moveraLightTheme(),
      darkTheme: DriverAppearance.isOn ? moveraDarkTheme() : null,
      themeMode: themeMode,
      builder: (context, child) {
        return RideCheckScope(
          services: _rideCheck,
          child: DriverRuntimeScope(
            session: _session,
            homeBuilder: _home,
            logout: _logout,
            auth: _auth,
            signInBuilder: _signIn,
            account: DriverRuntimeConfig.current.authRequired ? _account : null,
            child: DriverContentGate(
              session: _session,
              navigatorKey: _navigatorKey,
              // Owner 2026-10-31 "Go back to before": the layout
              // before "Map under the strip". SafeAreaFromPage stays:
              // without viewport-fit=cover the page's insets are 0.
              child: SafeAreaFromPage(
                child: LayoutViewport(
                  // A live build (round 4) has an account: no demo
                  // banner. Owner 2026-11-27: a black strip with white
                  // icons, and "Du är online" under the clock while
                  // online. Owner 2026-12-23: not on Home.
                  // SOUND-VOICE: the low battery banner on top (the
                  // pages below it) and the flash over everything.
                  child: DriverAlertFrame(
                    child:
                        DriverRuntimeConfig.current.authRequired &&
                            !PreviewMode.current.active
                        ? DriverTopFrame(
                            session: _session,
                            navigatorKey: _navigatorKey,
                            child: child ?? const SizedBox.shrink(),
                          )
                        : Column(
                            children: [
                              if (PreviewMode.current.active)
                                const PreviewBanner()
                              else
                                const DemoModeBanner(),
                              // Stale standing fix: "Your position is
                              // old".
                              if (DriverRuntimeConfig.current.authRequired)
                                const StalePositionBanner(),
                              // The banner took the status-bar inset: the
                              // screens below must not pad for it again.
                              Expanded(
                                child: Builder(
                                  builder: (viewport) =>
                                      MediaQuery.removePadding(
                                        context: viewport,
                                        removeTop: true,
                                        child: child ?? const SizedBox.shrink(),
                                      ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      home: _root(),
    );
  }

  /// The first route: Home in the demo (MOVERA_AUTH_REQUIRED off, as the
  /// GitHub Pages build runs); with a session required, Sign in until the
  /// token store holds one.
  Widget _root() => DriverRuntimeConfig.current.authRequired
      ? DriverSessionGate(
          auth: _auth,
          ready: _startClaim,
          homeBuilder: _home,
          signInBuilder: _signIn,
          account: _account,
        )
      : _home();

  // v0.18.189 (contract.json#biometricSignIn.apps.open): with a kept
  // biometric token the phone's scan starts at once; else the SMS sign-in.
  Widget _signIn() => BiometricUnlockGate(
    auth: _auth,
    signIn: (quick) => DriverSignIn(controller: _auth, quick: quick),
  );

  /// Contract v0.18.3 R7: the explanation before the system asks, once the
  /// app has a screen to show it on.
  Future<bool> _explainPush() async {
    for (var i = 0; i < 50; i++) {
      final context = _navigatorKey.currentContext;
      if (context != null && context.mounted) {
        return showPushExplanation(context);
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    return false;
  }

  /// A tap on a push: the bell list, which opens the notice's deep link.
  /// G4 decision 1: a new-offer push is not a bell notice: it opens Home,
  /// where the offer card shows while it is still open ([openOfferPush]).
  void _openPush(PushOpen open) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    if (open.offerId != null) {
      openOfferPush(
        navigator,
        availableForOffers: _session.availableForOffers,
        dispatch: _dispatch,
      );
      return;
    }
    // A trip push (route change, Ride Check, not heading to the rider): the
    // trip screen comes back on top (menu pages over it close) and reads
    // the trip again; restored by Home on a cold start. A bell notice
    // about another trip (pay changed, « Course annulée ») opens the bell
    // list on it (S6 I-1, S8 R2).
    // v0.18.56 §78 (owner Q79): an incoming-call push is a trip push.
    if ((open.routeChangeTripId ?? open.callTripId) case final tripId?
        when openTripPush(tripId, activeTripId: _session.activeTripId)) {
      return;
    }
    // v0.18.195 (owner 2026-12-02): the one-time Face ID push opens the
    // Face ID choice screen.
    if (open.faceIdInvite) {
      unawaited(openBiometricChoiceFromPush(navigator.context));
      return;
    }
    // Contract v0.18.53 §75 (owner Q39): a support answer push opens the
    // ticket itself (Support list under it), not the bell list.
    if (open.supportTicketId case final ticketId?) {
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => supportScreen(openTicketId: ticketId),
          ),
        ),
      );
      return;
    }
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => notificationsScreen(
            account: _account,
            openNotificationId: open.notificationId,
          ),
        ),
      ),
    );
  }

  /// Done when the local data belongs to the kept session's driver (or
  /// there is no session); the restores and the gate wait for it.
  late final Future<void> _startClaim;

  /// N1: the start clean-up's limit and its re-run at the next sign-in.
  late final StartCleanUp _startCleanUp;

  /// Post-merge S1 round 2 (SF1): another driver's sign-in saves his
  /// tokens before the last driver's data is cleared. An app killed in
  /// that clean-up starts again with his session next to what is left,
  /// the last driver still recorded. The clean-up is finished here, before
  /// anything reads local data; one that cannot finish ends that session
  /// (tokens first) and Sign in shows. The same driver, nobody recorded
  /// or no session: nothing to do (the driver is recorded when nobody is).
  Future<void> _claimKeptSession() => claimKeptSession(
    cleanUp: () => _startCleanUp,
    readAccess: _tokens.readAccess,
    claim: (session, clear, guard) =>
        claimLocalData(tokenDriver(session), clear, guard),
    // N1: a sign-in overtook this clean-up: hands off its data.
    clear: (guard) async {
      _account.clear();
      await _clearLocal(guard: guard);
    },
    endSession: (session) => _auth.endSessionHereFirst(session: session),
    signedOut: () => _live?.signedOut(),
  );

  /// A sign-in. A refused session ([_sessionExpired]) keeps the local data
  /// for the same driver; another driver's sign-in clears it first, and
  /// without that there is no session.
  Future<void> _signedIn() async {
    String? session;
    try {
      // N1: a start clean-up still running (past the limit) is abandoned
      // and everything is cleared first.
      await _startCleanUp.beforeSignIn(() async {
        _account.clear();
        await _clearLocal();
        await forgetLocalDataOwner();
      });
      session = await _tokens.readAccess();
      await claimLocalData(tokenDriver(session), () {
        _account.clear();
        return _clearLocal();
      });
    } catch (_) {
      // Round 2 (SF1): the phone's tokens FIRST, then the server ends the
      // session it just opened.
      await _auth.endSessionHereFirst(session: session);
      rethrow;
    }
    _live?.signedIn(_auth.signInCount);
    // The saved Ride preferences (server copy) after every sign-in, not
    // only at app start: logout reset them to all on.
    unawaited(DriverCategoryChoice.restore());
    // Contract 0.18.346: the driver's offer sound from the server.
    unawaited(OfferSoundSync.signedIn());
  }

  Future<void> _logout() async {
    // Round 4: the server's session first, while the token is still there;
    // the tokens go whatever it answers. The demo (no session required,
    // none possible) keeps its logout as it was and never touches the
    // token store.
    if (DriverRuntimeConfig.current.authRequired) {
      // Review #683 (SHOULD): the details screen stops waiting after 8 s;
      // a sign-in that came meanwhile must keep its session and data.
      final signIns = _auth.signInCount;
      // Offline on the server while the token is still there (never on a
      // trip: that would set "offline after the trip").
      if (_session.activeTripId == null) {
        await _live?.presence.goOffline().timeout(
          const Duration(seconds: 5),
          onTimeout: () => null,
        );
      }
      // v0.18.49 §71 (owner Q8, S8 R4): the server's sign-out BEFORE push
      // or local data; refused for a current trip ([SignOutOnTrip], thrown
      // to the caller), nothing here changes. It removes the session's
      // push devices itself.
      await _auth.signOut();
      if (_auth.signInCount != signIns) return;
      await _push?.signingOut(server: false);
      if (_auth.signInCount != signIns) return;
      _account.clear();
      try {
        await _clearLocal(
          guard: () {
            if (_auth.signInCount != signIns) throw const _SignInOvertook();
          },
        );
      } on _SignInOvertook {
        // The newer driver's data stays.
      }
      return;
    }
    await _clearLocal();
  }

  /// Everything one driver left on this phone, in storage and in memory.
  /// [guard] (the start clean-up's, N1) runs before each destructive step
  /// and throws once a sign-in overtook it, so nothing of the new driver
  /// is deleted or reset.
  Future<void> _clearLocal({void Function()? guard}) async {
    await PrefsActiveRideRepository.settle();
    await CompletionJournal.settle();
    await SettingsRepository.settle();
    // The owner key stays until the in-memory resets below are done too
    // (post-merge 2026-11-15d S1).
    await clearLocalUserData(keepOwner: true, guard: guard);
    guard?.call();
    // The language stays: a device setting (clearLocalUserData keeps it).
    // The saved category choice is gone with the settings (driver-82).
    DriverCategoryChoice.reset();
    // The Vibrate setting is a kept device setting (local_data.dart
    // keptDeviceSettingKeys): read again, not reset.
    unawaited(OfferAlertSettings.restore());
    _activeRide = PrefsActiveRideRepository();
    _waybills.reset();
    final dispatch = _dispatch;
    if (dispatch is DemoDispatchRepository) {
      dispatch.reset();
    }
    if (_safetyAlerts case final DemoSafetyAlertRepository demo) demo.reset();
    ScheduledRideStore.reset();
    // Job 40 (owner 2026-12-22): nor the last driver's preferred areas.
    PreferredAreasStore.reset();
    // Per-driver state kept in memory: the next driver must not see these
    // notifications (rider pickup addresses) or documents in review.
    DriverNotificationFeed.instance.reset();
    DriverRemindersStore.instance.clear();
    OnboardingSettingsStore.instance.clear();
    LocalChatMessages.reset();
    // Nor the trip chats read from the server.
    _live?.chat.reset();
    // And today's destinations (driver-r4-11).
    DestinationModeSession.instance = DestinationModeSession();
    _session.reset();
    // Last: the resets above can make the old Home, still mounted under
    // Profile, post notices (driver-r5-27).
    IslandMessages.clear();
    // Only now: a clean-up that stopped above keeps the last driver
    // recorded, so the next driver's sign-in runs it again.
    guard?.call();
    await forgetLocalDataOwner();
  }

  // Round 4 (live): the hold is the server's account state; the demo
  // keeps its hold with "Skip demo".
  Widget _home() => DriverHome(
    accountPending:
        !DriverRuntimeConfig.current.authRequired || _account.onHold,
    sessionController: _session,
    waybillRepository: _waybills,
    locationRepository: _location,
    routeRepository: _routing,
    dispatchRepository: _dispatch,
    homeConfigRepository: _homeConfig,
    activeRideRepository: _activeRide,
  );
}

/// Review #683: a sign-in came while a late sign-out was still clearing.
class _SignInOvertook implements Exception {
  const _SignInOvertook();
}
