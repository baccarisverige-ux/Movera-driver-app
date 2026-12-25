import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/fix_freshness.dart' show FixFreshnessFlags;
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/run_clock.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/push/notification_permission.dart';

class DriverLocationException implements Exception {
  const DriverLocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// driver-u24: location is allowed but only approximately (Android 12+
/// "Approximate", iOS 14+ "Precise Location" off). Every such fix is
/// kilometres wide and fails the 50 m gate, so the driver must be asked to
/// turn precise location on instead of waiting for a fix that never comes.
class PreciseLocationRequiredException extends DriverLocationException {
  const PreciseLocationRequiredException()
    : super('Precise location is turned off.');
}

/// driver-r5-51: the driver did not allow location. [forever]: the
/// device blocks the prompt (Settings is the only way back); otherwise
/// the app asks again only when the driver says so
/// ([DriverLocationService.allowPrompt]).
class LocationPermissionDeniedException extends DriverLocationException {
  const LocationPermissionDeniedException({this.forever = false})
    : super(
        forever
            ? 'Location permission is blocked in device settings.'
            : 'Location permission was denied.',
      );

  final bool forever;
}

class DriverLocationService implements DriverLocationRepository {
  const DriverLocationService();

  /// driver-r5-51: the system prompt now on screen; every caller waits
  /// for its answer instead of asking again (Android has no guard and
  /// would lose the earlier answers).
  static Future<LocationPermission>? _prompt;

  /// The driver answered "Don't allow" this session: no prompt comes
  /// back by itself (on Android a second decline blocks it for good).
  static bool _declined = false;

  /// The driver asked to allow location (a tap, not a resume): the next
  /// check may show the system prompt again.
  static void allowPrompt() => _declined = false;

  /// The offline card's "Turn on" (checker MEDIUM 2): the one shared,
  /// guarded prompt (driver-r5-51), so Android never sees it twice; true
  /// when allowed. A "Don't allow" this session is not asked again.
  /// D14-7: Go online asks Android 13+ once for notifications (the
  /// "Movera is online" notice of the location service).
  static Future<bool> requestNotificationsOnce() =>
      NotificationPermission.instance.requestOnce();

  static Future<bool> requestPermissionOnce() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && !_declined) {
        final prompt = _prompt ??= Geolocator.requestPermission().whenComplete(
          () => _prompt = null,
        );
        permission = await prompt;
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          _declined = true;
        }
      }
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (error) {
      DriverLog.warn('Location prompt failed: ${error.runtimeType}');
      return false;
    }
  }

  @visibleForTesting
  static void resetForTesting() {
    _prompt = null;
    _declined = false;
    _online = null;
    _reopening = null;
    _iPhoneRead = null;
    _watches.clear();
    clock = DateTime.now;
    appResumed = _bindingResumed;
  }

  /// The longest the one-shot GPS read may take before the last-known
  /// fallback is tried. A caller's own timeout around
  /// [getCurrentPosition] must be longer than this (device run 4).
  static const Duration oneShotLimit = Duration(seconds: 8);

  /// Driver group 3 (live test 2026-10-30, "position sent only once"): a
  /// browser one-shot with `maximumAge: 0` waits for a *new* position, and
  /// a laptop's network location gives a new one only when it moves, so
  /// every read after the first timed out. The browser may answer from
  /// its own fix of the last [webMaximumAge].
  static const Duration webMaximumAge = Duration(seconds: 30);

  LocationSettings get _settings => kIsWeb
      ? WebSettings(
          accuracy: LocationAccuracy.high,
          maximumAge: webMaximumAge,
          timeLimit: oneShotLimit,
        )
      : LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          timeLimit: oneShotLimit,
        );

  /// The app's page in the device settings, where precise location is
  /// turned on.
  static Future<bool> openSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (error) {
      DriverLog.warn('Could not open app settings: $error');
      return false;
    }
  }

  @override
  Future<DriverLocation> getCurrentPosition() => _read(again: _online != null);

  /// Going online: never an old answer when the phone has a new one, though
  /// he is still offline while it is read.
  Future<DriverLocation> getFreshPosition() => _read(again: true);

  static Future<Position>? _iPhoneRead;

  /// One read of the phone. The iPhone plugin holds one answer only: a second
  /// question takes the first one's place, and the first is never answered
  /// (Home and Go online ask together). So on an iPhone they share one read.
  static Future<Position> _ask(LocationSettings settings) {
    Future<Position> read() =>
        Geolocator.getCurrentPosition(locationSettings: settings);
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return read();
    return _iPhoneRead ??= read()
        .timeout(settings.timeLimit ?? oneShotLimit)
        .whenComplete(() => _iPhoneRead = null);
  }

  /// LOC-4: the place he goes online with. Also a rough answer is asked once
  /// more: the running offline stream may answer an iPhone's read with its
  /// own rough place. Nothing better: the first answer goes, with its width.
  Future<DriverLocation> getGoOnlinePosition() =>
      _read(again: true, exact: true);

  /// An answer wider than this, in metres, is rough.
  static const double roughMeters = 50;

  static bool _rough(DriverLocation fix) =>
      (fix.accuracyMeters ?? 0) > roughMeters;

  /// LOC-4: location is switched off or not allowed on the phone. Not "no
  /// signal", and not Precise off, where the phone still gives a place.
  static bool isSwitchedOff(Object error) =>
      error is LocationServiceDisabledException ||
      error is PermissionDeniedException ||
      (error is DriverLocationException &&
          error is! PreciseLocationRequiredException);

  /// [again]: an old answer is asked again. Not while offline (owner
  /// 2026-12-24: offline we do not need his exact place): one read.
  Future<DriverLocation> _read({
    required bool again,
    bool exact = false,
  }) async {
    await _ensurePermission();

    try {
      // driver-18: the plugin's timeLimit alone is not enough. On web,
      // geolocator_web passes it to the browser in the wrong unit (8 s
      // becomes 8,000 s) and adds no timeout of its own, so a browser that
      // never answers would block Home and the trip. Enforce it here too.
      final clock = Stopwatch()..start();
      final position = await _ask(_settings).timeout(oneShotLimit);
      final first = _toDriverLocation(position);
      if (!again) return first;
      return await _askAgain(first, clock.elapsed, exact: exact) ?? first;
    } catch (error, stack) {
      DriverLog.warn('Current GPS failed, trying last known: $error');
      final last = await _lastKnown();
      final fallback = vetCachedFix(
        last == null ? null : _toDriverLocation(last),
        DateTime.now(),
      );
      if (fallback != null) {
        return fallback;
      }
      // No signal, a timeout, location off or not allowed: the phone's
      // normal life, not an app fault, so no crash report (driver group 3:
      // one report a minute while online indoors).
      if (isNormalGpsFailure(error)) {
        DriverLog.warn('No recent accurate GPS fix: ${error.runtimeType}');
      } else {
        DriverLog.error('No recent accurate GPS fix available', error, stack);
      }
      rethrow;
    }
  }

  /// Decision 274: on an iPhone a running position stream answers the first
  /// read with the fix it already had, minutes old when the app was away.
  static const Duration oldAnswer = Duration(seconds: 5);

  /// Both reads end this long before [oneShotLimit], so a caller that waits
  /// just as long still gets the first answer.
  static const Duration askAgainMargin = Duration(seconds: 1);

  /// One more read when an iPhone answered with an old fix, or, with
  /// [exact], when a phone answered with a rough one, in what is left of
  /// [oneShotLimit]. Null: the first answer stands (it was good, or nothing
  /// better came).
  Future<DriverLocation?> _askAgain(
    DriverLocation first,
    Duration used, {
    required bool exact,
  }) async {
    final at = first.measuredAt;
    if (kIsWeb || at == null) return null;
    final old =
        defaultTargetPlatform == TargetPlatform.iOS &&
        DateTime.now().difference(at) > oldAnswer;
    if (!old && !(exact && _rough(first))) return null;
    final left = oneShotLimit - askAgainMargin - used;
    if (left <= Duration.zero) return null;
    try {
      final again = _toDriverLocation(
        await _ask(
          LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            timeLimit: left,
          ),
        ).timeout(left),
      );
      final newAt = again.measuredAt;
      if (newAt == null) return null;
      final better = old
          ? newAt.isAfter(at)
          : !newAt.isBefore(at) &&
                (again.accuracyMeters ?? double.infinity) <
                    first.accuracyMeters!;
      return better ? again : null;
    } catch (error) {
      DriverLog.warn('Second GPS read failed: ${error.runtimeType}');
      return null;
    }
  }

  /// Stale standing fix item 2 (lib/core/live/fix_freshness.dart): one new
  /// fix for a position stream that went quiet. On Android it asks the GPS
  /// provider itself ([recoverySettings]): the fused provider of a still
  /// phone answers from its cache with the old time. Elsewhere it is
  /// [getCurrentPosition]. The last-known fallback applies as there.
  Future<DriverLocation> getRecoveryPosition() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return getCurrentPosition();
    }
    await _ensurePermission();
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: recoverySettings(),
      ).timeout(oneShotLimit);
      return _toDriverLocation(position);
    } catch (error) {
      DriverLog.warn('GPS recovery read failed: ${error.runtimeType}');
      final last = vetCachedFix(switch (await _lastKnown()) {
        final p? => _toDriverLocation(p),
        null => null,
      }, DateTime.now());
      if (last != null) return last;
      rethrow;
    }
  }

  /// The Android recovery read: the GPS provider (LocationManager), not the
  /// fused provider.
  @visibleForTesting
  static AndroidSettings recoverySettings() => AndroidSettings(
    accuracy: LocationAccuracy.high,
    forceLocationManager: true,
    timeLimit: oneShotLimit,
  );

  /// A GPS read that failed the way phones do (timeout, no signal,
  /// location off, not allowed), not through an app fault.
  @visibleForTesting
  static bool isNormalGpsFailure(Object error) =>
      error is TimeoutException ||
      error is PositionUpdateException ||
      error is LocationServiceDisabledException ||
      error is PermissionDeniedException ||
      error is PermissionRequestInProgressException ||
      error is DriverLocationException;

  /// The platform's cached fix, or null where it has none to give: web
  /// (geolocator_web throws UnsupportedError) must not replace the real
  /// GPS error with that one (driver-r4-22).
  static Future<Position?> _lastKnown() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (error) {
      DriverLog.warn('No last known GPS fix: $error');
      return null;
    }
  }

  /// Do not navigate from a stale or inaccurate cached fix when live GPS
  /// times out. Callers handle the original GPS error as unavailable location.
  @visibleForTesting
  static DriverLocation? vetCachedFix(DriverLocation? fix, DateTime now) =>
      fix != null && fix.isUsableAt(now) ? fix : null;

  /// D12-9: the offline Home map on a phone (not online, not navigating):
  /// balanced accuracy, a fix about every 20 s and after 20 m, to save the
  /// battery. An iPhone then answers with about 100 m; Home shows the car
  /// there while offline (HomePlace.near). Online and navigation keep their
  /// own settings.
  @visibleForTesting
  static LocationSettings offlineSettings({required TargetPlatform platform}) {
    const accuracy = LocationAccuracy.medium; // Android: balanced power.
    const distance = 20;
    if (platform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: accuracy,
        distanceFilter: distance,
        intervalDuration: const Duration(seconds: 20),
      );
    }
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return AppleSettings(accuracy: accuracy, distanceFilter: distance);
    }
    return const LocationSettings(accuracy: accuracy, distanceFilter: distance);
  }

  /// D14-17: whether the app is in the foreground. Android 12+ refuses to
  /// start a foreground service from the background
  /// (ForegroundServiceStartNotAllowedException, thrown on the plugin's
  /// platform thread where Dart cannot catch it), so the online settings
  /// (which start the location service) are used only while resumed; a
  /// stream opened in the background waits with the plain settings and is
  /// re-opened by [handleAppLifecycle] on resume. Tests replace it.
  @visibleForTesting
  static bool Function() appResumed = _bindingResumed;

  /// Whether the app is on screen now (no binding: true).
  static bool inFront() => appResumed();

  static bool _bindingResumed() {
    try {
      final state = WidgetsBinding.instance.lifecycleState;
      return state == null || state == AppLifecycleState.resumed;
    } catch (_) {
      return true; // No binding (a plain test or tool): nothing to wait for.
    }
  }

  static _LifecycleObserver? _observer;

  static void _observeLifecycle() {
    if (_observer != null) return;
    try {
      WidgetsBinding.instance.addObserver(_observer = _LifecycleObserver());
    } catch (error) {
      DriverLog.warn('No app lifecycle for the location service: $error');
    }
  }

  /// D14-17: on resume, re-open every stream that is online but was
  /// opened without the location service (it was asked for in the
  /// background).
  /// Decision 274, iPhone: iOS may leave a stream silent after the app was
  /// away. Back in front, a stream with nothing new is opened again; that
  /// alone makes iOS give the phone's place now.
  @visibleForTesting
  static void handleAppLifecycle(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      if (_watches.any((w) => w.isOpen && w.quietFor > quietOnResume)) {
        unawaited(reopenStreams());
      }
      return;
    }
    if (_online == null) return;
    for (final watch in _watches.toList()) {
      if (!watch.foregroundService && watch.isOpen) {
        unawaited(
          watch.pause().then((_) {
            if (_watches.contains(watch)) watch.resume();
          }),
        );
      }
    }
  }

  /// Whether a stream may start the Android location service now: in the
  /// foreground, or when another open stream already runs it (Android
  /// shares one native stream, so no new start).
  static bool _serviceStartAllowed(_PositionWatch self) =>
      kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android ||
      appResumed() ||
      _watches.any((w) => w != self && w.isOpen && w.foregroundService);

  LocationSettings _streamSettings(
    int distanceFilterMeters, [
    _PositionWatch? watch,
  ]) {
    final navigation = distanceFilterMeters == 0;
    final online = _online;
    if (online != null &&
        !kIsWeb &&
        (watch == null || !_serviceStartAllowed(watch))) {
      DriverLog.warn(
        'Location service start deferred until the app is in front.',
      );
      _observeLifecycle();
    } else if (online != null && !kIsWeb) {
      return onlineSettings(
        platform: defaultTargetPlatform,
        notificationTitle: online.title,
        notificationText: online.text,
        navigation: navigation,
      );
    }
    if (kIsWeb) {
      return LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterMeters,
      );
    }
    if (!navigation) return offlineSettings(platform: defaultTargetPlatform);
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
      );
    }
    return LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 0,
    );
  }

  /// The open position streams. Android and iOS share ONE native stream
  /// between all listeners, made with the first listener's settings, so
  /// switching to the online (background) settings must close every
  /// listener before the first opens again ([setOnlineBackground]).
  static final Set<_PositionWatch> _watches = <_PositionWatch>{};

  /// The "Movera is online" notification while online; null offline.
  static ({String title, String text})? _online;

  /// Decision 1: while online every position stream keeps running with
  /// the phone locked (Android foreground service with [notification],
  /// iOS background location); null goes back to foreground only. The web
  /// has no background location; nothing changes there.
  static Future<void> setOnlineBackground(
    ({String title, String text})? notification,
  ) async {
    if (notification == _online) return;
    _online = notification;
    if (kIsWeb) return;
    await reopenStreams();
  }

  /// A stream this quiet is opened again when the app comes back (iPhone).
  static const Duration quietOnResume = Duration(seconds: 10);

  /// The time a stream was last heard. Tests replace it.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  static Future<void>? _reopening;

  /// The longest a stream may take to close. A phone that never answers must
  /// not leave the driver without a position.
  static const Duration closeLimit = Duration(seconds: 2);

  /// Closes every open position stream, then opens them again. All of them:
  /// the phone has one native stream for all listeners, and it only starts
  /// again when none is left (Home or the trip screen kept a silent one
  /// alive). One reopening at a time; the next one runs also after one that
  /// failed, and each ends within [closeLimit].
  static Future<void> reopenStreams() {
    final running = _reopening;
    late final Future<void> mine;
    mine =
        (running == null
                ? _reopenAll()
                : running.then(
                    (_) => _reopenAll(),
                    onError: (_) => _reopenAll(),
                  ))
            .whenComplete(() {
              if (identical(_reopening, mine)) _reopening = null;
            });
    return _reopening = mine;
  }

  static Future<void> _reopenAll() async {
    final open = _watches.toList();
    await Future.wait([for (final watch in open) watch.pause()]);
    for (final watch in open) {
      if (_watches.contains(watch)) watch.resume();
    }
  }

  @visibleForTesting
  static bool get onlineBackground => _online != null;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) {
    late final _PositionWatch watch;
    watch = _PositionWatch(
      () => _streamSettings(distanceFilterMeters, watch),
      _toDriverLocation,
    );
    // Not an async* stream: closing that waits for the permission answer,
    // and then opens a stream nobody hears.
    var closed = false;
    watch.output
      ..onListen = () async {
        try {
          await _ensurePermission();
        } catch (error, stack) {
          if (closed) return;
          watch.output.addError(error, stack);
          unawaited(watch.output.close());
          return;
        }
        if (closed) return;
        _watches.add(watch);
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
          _observeLifecycle();
        }
        watch.resume();
      }
      ..onCancel = () {
        closed = true;
        _watches.remove(watch);
        return watch.pause();
      };
    return watch.output.stream;
  }

  /// D14-18: the monochrome status-bar icon of the "Movera is online"
  /// notification (`res/drawable/ic_stat_online.xml`); without it the
  /// plugin falls back to the full-colour launcher icon, a grey square.
  @visibleForTesting
  static const statusBarIcon = AndroidResource(
    name: 'ic_stat_online',
    defType: 'drawable',
  );

  /// Owner decision 1 (driver group 3): the stream settings while online
  /// for [platform] (null: the web). Android runs geolocator's location
  /// foreground service with the persistent [notificationTitle]
  /// notification ("Movera is online"); iOS keeps the when-in-use session
  /// running in the background (`UIBackgroundModes location`, blue
  /// indicator). A browser has no background mode: Chrome throttles a
  /// hidden tab's timers and its geolocation watch goes quiet without an
  /// error, so `LiveLocationReporter` itself stops sending while the page
  /// is hidden, and the server sets the driver offline after
  /// `autoOffline.noFixMinutes`.
  @visibleForTesting
  static LocationSettings onlineSettings({
    required TargetPlatform? platform,
    required String notificationTitle,
    required String notificationText,
    bool navigation = false,
    bool androidGpsStream = FixFreshnessFlags.androidGpsStream,
  }) {
    if (platform == null) {
      return WebSettings(
        accuracy: LocationAccuracy.high,
        maximumAge: webMaximumAge,
      );
    }
    if (platform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: navigation
            ? LocationAccuracy.bestForNavigation
            : LocationAccuracy.high,
        distanceFilter: 0,
        intervalDuration: Duration(seconds: navigation ? 1 : 5),
        // Stale standing fix: the GPS provider keeps reporting on a still
        // phone where the fused one goes quiet (behind a flag, see
        // FixFreshnessFlags.androidGpsStream). Navigation keeps fused.
        forceLocationManager: androidGpsStream && !navigation,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: notificationTitle,
          notificationText: notificationText,
          notificationChannelName: notificationTitle,
          notificationIcon: statusBarIcon,
          setOngoing: true,
          enableWakeLock: true,
        ),
      );
    }
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return AppleSettings(
        accuracy: navigation
            ? LocationAccuracy.bestForNavigation
            : LocationAccuracy.high,
        distanceFilter: 0,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    return LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 0);
  }

  /// Decision 2: whether the phone's location is off or not allowed, read
  /// without asking (Go online is blocked then); also when it is approximate
  /// only. Null: allowed and on.
  static Future<DriverLocationException?> locationBlock() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const DriverLocationException(
          'Location services are turned off.',
        );
      }
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.deniedForever) {
        return const LocationPermissionDeniedException(forever: true);
      }
      if (permission == LocationPermission.denied && _declined) {
        return const LocationPermissionDeniedException();
      }
      // Approximate only: no such position is good enough for a trip.
      if (!kIsWeb &&
          (permission == LocationPermission.always ||
              permission == LocationPermission.whileInUse) &&
          await Geolocator.getLocationAccuracy() ==
              LocationAccuracyStatus.reduced) {
        return const PreciseLocationRequiredException();
      }
    } catch (error) {
      DriverLog.warn('Location state unknown: ${error.runtimeType}');
    }
    return null;
  }

  /// The phone's location settings (Android, iOS: the app's page when
  /// that is all the platform opens).
  static Future<bool> openLocationSettings() async {
    try {
      if (await Geolocator.isLocationServiceEnabled()) {
        return await Geolocator.openAppSettings();
      }
      return await Geolocator.openLocationSettings();
    } catch (error) {
      DriverLog.warn('Could not open location settings: $error');
      return false;
    }
  }

  DriverLocation _toDriverLocation(Position position) {
    // A place can be old when the phone hands it over (its cache): its age
    // starts with that, read once from the phone's date, then counts on by
    // the running clock.
    final run = RunClock.now();
    final old = DateTime.now().difference(position.timestamp).inMilliseconds;
    return DriverLocation(
      point: GeoPoint(position.latitude, position.longitude),
      headingDegrees: position.heading,
      speedMetersPerSecond: position.speed,
      measuredAt: position.timestamp,
      accuracyMeters: position.accuracy,
      zeroAtRunMs: run == null ? null : run - (old > 0 ? old : 0),
    );
  }

  Future<void> _ensurePermission() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const DriverLocationException('Location services are turned off.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      if (_declined) {
        throw const LocationPermissionDeniedException();
      }
      final prompt = _prompt ??= Geolocator.requestPermission().whenComplete(
        () => _prompt = null,
      );
      permission = await prompt;
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _declined = true;
      }
    }

    if (permission == LocationPermission.denied) {
      throw const LocationPermissionDeniedException();
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationPermissionDeniedException(forever: true);
    }

    // Browsers have no approximate mode and the web plugin cannot tell.
    if (kIsWeb) return;
    LocationAccuracyStatus accuracy;
    try {
      accuracy = await Geolocator.getLocationAccuracy();
    } catch (error) {
      DriverLog.warn('Location accuracy status unknown: $error');
      return;
    }
    if (accuracy == LocationAccuracyStatus.reduced) {
      throw const PreciseLocationRequiredException();
    }
  }
}

/// One listener of [DriverLocationService.watchPosition]: its own output,
/// fed by the platform stream, which [pause] closes and [resume] opens
/// again with the settings of that moment.
class _PositionWatch {
  _PositionWatch(this._settings, this._map);

  final LocationSettings Function() _settings;
  final DriverLocation Function(Position) _map;
  final StreamController<DriverLocation> output =
      StreamController<DriverLocation>();
  StreamSubscription<Position>? _inner;

  /// Whether the open stream runs the Android location service.
  bool foregroundService = false;

  bool get isOpen => _inner != null;

  /// Since the last fix, or since it was opened.
  Duration get quietFor =>
      DriverLocationService.clock().difference(_heardAt).abs();
  DateTime _heardAt = DriverLocationService.clock();

  void resume() {
    if (_inner != null || output.isClosed) return;
    _heardAt = DriverLocationService.clock();
    final settings = _settings();
    foregroundService =
        settings is AndroidSettings &&
        settings.foregroundNotificationConfig != null;
    try {
      _inner = Geolocator.getPositionStream(locationSettings: settings).listen(
        (position) {
          _heardAt = DriverLocationService.clock();
          output.add(_map(position));
        },
        onError: (Object error, StackTrace stack) {
          // D14-17: a refused service start must never crash the app.
          if (foregroundService) {
            DriverLog.warn('Location service stream failed: $error');
          }
          output.addError(error, stack);
        },
      );
    } catch (error, stack) {
      DriverLog.warn('Location stream could not start: $error');
      foregroundService = false;
      output.addError(error, stack);
    }
  }

  Future<void> pause() async {
    final inner = _inner;
    _inner = null;
    foregroundService = false;
    if (inner == null) return;
    // From here on [inner] gives nothing more, closed in time or not.
    try {
      await inner.cancel().timeout(DriverLocationService.closeLimit);
    } catch (error) {
      DriverLog.warn('Location stream not closed: ${error.runtimeType}');
    }
  }
}

class _LifecycleObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      DriverLocationService.handleAppLifecycle(state);
}
