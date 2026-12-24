import 'package:movera/core/calls/trip_calls_on.dart';
import 'package:movera/core/airport/airport_queue.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/admin/trip_rules_admin_config.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/zones/position_zone_hold.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:http/http.dart' as http;
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/history/today_earnings.dart';
import 'package:movera/core/live/api_driver_realtime.dart';
import 'package:movera/core/live/live_active_trip.dart';
import 'package:movera/core/live/live_driver_config.dart';
import 'package:movera/core/live/one_stream.dart';
import 'package:movera/core/live/live_address_lookup.dart';
import 'package:movera/core/live/live_driver_content.dart';
import 'package:movera/core/live/live_driver_zones.dart';
import 'package:movera/core/content/driver_content_store.dart';
import 'package:movera/core/live/live_bonuses.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/live_income_statement.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/live/live_error_message.dart';
import 'package:movera/core/live/live_trip_calls.dart';
import 'package:movera/core/live/live_trip_chat.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/next_trips_switch.dart';
import 'package:movera/core/live/offline_after_trips.dart';
import 'package:movera/core/live/page_visibility.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/surge/api_surge_map.dart';
import 'package:movera/core/events/driver_events.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/payments/paid_in_app.dart';

export 'package:movera/core/live/live_address_lookup.dart';
export 'package:movera/core/live/live_trip_money.dart' show LiveTripMoney;
export 'package:movera/core/live/reopen_resume.dart';

/// A live build's link to movera-server (`MOVERA_AUTH_REQUIRED=true`):
/// dispatch over the offer endpoints, the driver's availability and
/// location, and the trip's commands and live events. The app root
/// creates it and sets [instance]; the demo (GitHub Pages) never does, so
/// every screen keeps its in-process demo there.
class LiveDriverServices {
  LiveDriverServices({
    required http.Client client,
    required Uri origin,
    required TokenStore tokens,
    required ApiClient api,
    required DriverLocationRepository location,
    Duration locationEvery = LiveLocationReporter.defaultEvery,
    @visibleForTesting DateTime Function()? now,
  }) : _client = client,
       _tokens = tokens,
       _api = api,
       apiBase = _withPrefix(origin),
       _positionZone = PositionZoneHold(now: now) {
    reporter = LiveLocationReporter(
      api: api,
      location: location,
      every: locationEvery,
      // Decision 1: while sending, the phone keeps sending when locked.
      onRunning: location is DriverLocationService
          ? (running) => unawaited(
              DriverLocationService.setOnlineBackground(
                running
                    ? (
                        title: tr.backgroundLocationTitle,
                        text: tr.backgroundLocationBody,
                      )
                    : null,
              ),
            )
          : null,
    );
    chat = LiveTripChat(api: api);
    // v0.18.38 §62 (fix job 8): in-app calls with the rider.
    calls = LiveTripCalls(api: api);
    trips = LiveTripCommands(
      api: api,
      lastFix: () => reporter.lastFix,
      newestFix: () => reporter.newestFix,
      freshFix: reporter.freshFix,
      onEnded: chat.markClosed,
      // G17: a trip in another zone reads that zone's settings.
      onObserved: () => unawaited(config.zoneChanged()),
    );
    places = LiveAddressLookup(api: api);
    activeTrip = LiveActiveTrip(api: api);
    // v0.18.17 Book later: Scheduled rides from the server; a started ride
    // becomes the current trip like an accepted offer.
    reservations = LiveReservations(api: api, onStarted: trips.observe);
    earnings = LiveEarnings(api: api);
    // D18 (contract v0.18.124 C10): the ride history from the server.
    tripHistory = LiveTripHistory(api: api);
    incomeStatement = LiveIncomeStatement(api: api);
    bonuses = LiveBonuses(api: api);
    surgeMap = ApiSurgeMapSource(api: api);
    dispatch = ApiDispatchRepository(
      client: client,
      baseUri: apiBase,
      accessToken: tokens.readAccess,
      renewSession: api.renewAccess,
      onAccepted: trips.observe,
      now: now,
    );
    presence = LivePresence(
      api: api,
      dispatch: dispatch,
      reporter: reporter,
      // Live test 2026-10-30: the phone's own location state, not only
      // the server's last fix, decides whether the driver may go online.
      locationBlock: location is DriverLocationService
          ? DriverLocationService.locationBlock
          : null,
    );
    content = LiveDriverContent(api: api, zoneId: () => config.current?.zoneId);
    zones = LiveDriverZones(api: api, now: now)
      // G17: with the zone list the position's zone is known.
      ..addListener(_onMoved);
    reporter.onSent = _onMoved;
    DriverStartPosition.onMoved = _onMoved;
    events = LiveDriverEvents(api: api, now: now);
    config = LiveDriverConfig(
      client: client,
      apiBase: apiBase,
      accessToken: tokens.readAccess,
      renewSession: api.renewAccess,
      onContentPublished: () => unawaited(content.refresh()),
      onZonesPublished: () => unawaited(zones.refresh()),
      onEventsPublished: () => unawaited(events.refresh()),
      onReservationsChanged: () => onReservationsStale?.call(),
      // v0.18.145 (`loadCut.airportQueueLive`): the queue card's read.
      onAirportQueueChanged: AirportQueue.instance.hint,
      // G17: the settings follow the zone the driver is in.
      zoneId: zoneNow,
      onZoneChanged: () => unawaited(content.refresh()),
      now: now,
    );
    // L20 stream (contract v0.18.122): one live connection per driver phone
    // while the zone's realtime.oneStream is on (one_stream.dart).
    linkOneStream(dispatch: dispatch, config: config);
  }

  /// F2: the zone of the position, held before it is used.
  final PositionZoneHold _positionZone;

  /// A new position (or the zone list): one update for the hold.
  void _onMoved() {
    _positionZone.observe(_zoneAtPosition());
    unawaited(config.zoneChanged());
  }

  /// The open zone around the current position, unheld.
  String? _zoneAtPosition() {
    final point =
        (reporter.running ? reporter.lastKnownPoint : null) ??
        DriverStartPosition.cached ??
        reporter.lastKnownPoint;
    if (point == null) return null;
    return DriverZones.zoneAt(point.latitude, point.longitude)?.id;
  }

  /// G17 (owner 2026-11-12), contract v0.18.72 §89 `driverConfigZone.app`:
  /// the zone named on `GET /driver/config` and its stream: the active
  /// trip's `TripProjection.zoneId` ([LiveTripCommands.activeZoneId]),
  /// else the open zone of `GET /driver/zones` whose outline holds the
  /// current position ([DriverZones.zoneAt]; the position sent while
  /// online, else the one Home last saw). `DriverLocationAck` carries no
  /// zone. Null with neither: no zoneId, the server picks. A position's
  /// zone is held first (F2, [PositionZoneHold]); a trip's applies at once.
  String? zoneNow() {
    final trip = trips.activeZoneId;
    if (trip != null) return trip;
    // F2: a position's zone after the hold ([PositionZoneHold]); the
    // first one known applies at once.
    if (_positionZone.known) return _positionZone.zone;
    return _positionZone.observe(_zoneAtPosition());
  }

  /// Set by the app root (L-a Q7, contract v0.18.45 §68): the booked rides
  /// must be read again (a `driver_reservations_changed` hint, or the
  /// settings stream opened again).
  void Function()? onReservationsStale;

  /// Set by the app root in a live build; null in the demo.
  static LiveDriverServices? instance;

  /// True in a live build.
  static bool get active => instance != null;

  final http.Client _client;
  final TokenStore _tokens;
  final ApiClient _api;

  /// The signed API client (driving routes go through it).
  ApiClient get api => _api;

  /// The origin plus `/api/v1` (contract `servers`).
  final Uri apiBase;

  late final LiveLocationReporter reporter;
  late final LiveTripCommands trips;

  /// The trip's chat with the rider (messages and unread count per trip).
  late final LiveTripChat chat;

  /// v0.18.38 §62: the in-app call with the trip's rider.
  late final LiveTripCalls calls;

  /// Addresses for points the offer came without (owner N11).
  late final LiveAddressLookup places;

  /// The trip the server holds for this driver (D-3).
  late final LiveActiveTrip activeTrip;

  /// Contract v0.18.17: the driver's booked rides on the server.
  late final LiveReservations reservations;

  /// Today's earnings from the server (audit R3).
  late final LiveEarnings earnings;

  /// D18: `GET /driver/trips`, the driver's ride history from the server
  /// (the phone copy only for offline).
  late final LiveTripHistory tripHistory;

  /// v0.18.153 P29: `GET /driver/income-statement`, the Year statement
  /// (what Movera reports to the tax office, DAC7).
  late final LiveIncomeStatement incomeStatement;

  /// BQ-V44: the driver's bonus campaigns (Campaigns screen, NEW badge).
  late final LiveBonuses bonuses;

  /// The coloured surge zones of Home's map (contract v0.7.2 §17).
  late final ApiSurgeMapSource surgeMap;
  late final ApiDispatchRepository dispatch;
  late final LivePresence presence;

  /// The published DriverAppConfig (owner 2026-10-27): read on start, again
  /// on each config_published, put in use at once; last good kept.
  late final LiveDriverConfig config;

  /// The Content page's texts, terms and app versions (contract §19).
  late final LiveDriverContent content;

  /// The open zones with outline and names (contract v0.11.0 §21): read on
  /// start, again on config_published doc zones; last answer kept.
  late final LiveDriverZones zones;

  /// The events of the driver's country for the Home map (contract
  /// v0.18.6 §32, G4-F6): read on start, on coming back to the front and
  /// on config_published doc events.
  late final LiveDriverEvents events;

  static Uri _withPrefix(Uri origin) => origin.replace(
    path: '${origin.path.replaceFirst(RegExp(r'/$'), '')}/api/v1',
  );

  /// A trip screen's live events (it disposes the transport it gets).
  DriverRealtime realtime() => ApiDriverRealtime(
    client: _client,
    apiBase: apiBase,
    accessToken: _tokens.readAccess,
    renewSession: _api.renewAccess,
    trips: trips,
    chat: chat,
    calls: calls,
  );

  /// Contract `autoOffline`: the offer event's `driverOffline: true`
  /// (the server's run of missed offers) sets [session] offline, and the
  /// offline card says why (owner 2026-10-31).
  static void Function() missedOffersOffline(DriverSessionController session) =>
      () {
        final wasOnline = session.isOnline;
        session.setOnline(false);
        if (wasOnline) {
          DriverSetOfflineNotice.instance.show(
            reason: DriverOfflineReason.missedOffers,
            count: DriverOfferRules.current.autoOfflineAfter,
          );
        }
      };

  /// Follows the app's availability: the feed and location run while the
  /// driver is online or on a trip, and the server hears an offline that
  /// did not come from Home's switch (after a trip, a hold, sign-out).
  void attach(DriverSessionController session) {
    presence.attach(session);
    dispatch.onDriverOffline = missedOffersOffline(session);
    // Contract v0.18.2 `auth.beforeSignIn` (owner 2026-10-30, "Yes, stop
    // it"): the settings, their stream, the zones and the content need the
    // driver's session. Without one nothing is asked; [signedIn] starts
    // them right after the sign-in.
    unawaited(
      _tokens.readAccess().then((access) {
        if (access != null && access.isNotEmpty) signedIn();
      }, onError: (Object _) {}),
    );
  }

  bool _signedInStarted = false;

  /// Set by the app root: runs once per session start (push, R7).
  void Function()? afterSignedIn;

  /// The driver has a session (a sign-in, or one kept from before): the
  /// zones, the settings with their stream and the content are read now.
  /// Once per session.
  void signedIn() {
    if (_signedInStarted) return;
    _signedInStarted = true;
    // Contract v0.18.3 R7: push is set up once there is a session.
    afterSignedIn?.call();
    unawaited(zones.start());
    // Owner 2026-11-10 (§21): and again when the app comes back.
    zones.watchResume();
    unawaited(events.refresh());
    unawaited(
      config.start().then((_) {
        unawaited(content.start());
        return config.watch();
      }),
    );
  }

  /// The session ended (sign-out, or refused by the server): the settings
  /// stream stops until the next [signedIn].
  void signedOut() {
    // v0.18.154 P16c review S-D2: the next account starts unknown.
    MinAppVersion.signedOut();
    _signedInStarted = false;
    config.stop();
    events.events.clear();
    presence.signedOut();
    // D-B (2026-12-12): presence keeps the reporter during a trip, but with
    // the session gone every position post is refused (401) every 10 s.
    reporter.stop();
    // Owner 2026-11-15: the next driver on this phone gets his own offer
    // feed, Cash rides switch and TODAY.
    dispatch.forget();
    DriverOfferPreferences.reset();
    TodayEarnings.reset();
    // v0.18.229 (P2 K4): the next driver starts with no paid-in-app trips.
    PaidInApp.reset();
    TripCallsOn.reset();
  }

  /// The app is on screen again ([LivePresence.resumed]); the events are
  /// read again (G4-F6).
  void resumed() {
    presence.resumed();
    if (_signedInStarted) {
      // D12-5: not again when read in the last minute.
      unawaited(events.refreshIfStale());
      // Job 3 / L19: settings changed while the app was away apply now.
      unawaited(config.resumed());
    }
  }

  Future<void> dispose() async {
    if (DriverStartPosition.onMoved == _onMoved) {
      DriverStartPosition.onMoved = null;
    }
    presence.detach();
    reporter.stop();
    config.dispose();
    await dispatch.dispose();
  }
}

/// `POST /driver/availability` (contract §3.3) with the profile's
/// `expectedVersion`, and the offer feed and location that go with it.
class LivePresence {
  LivePresence({
    required ApiClient api,
    required ApiDispatchRepository dispatch,
    required LiveLocationReporter reporter,
    Future<Object?> Function()? locationBlock,
  }) : _api = api,
       _dispatch = dispatch,
       _reporter = reporter,
       _locationBlock = locationBlock;

  final ApiClient _api;
  final ApiDispatchRepository _dispatch;
  final LiveLocationReporter _reporter;

  /// Decision 2 (live test 2026-10-30: a driver with location blocked went
  /// online because the server still had a fix under 2 min old): the
  /// phone's location off or not allowed, read without asking; null when
  /// it is on and allowed (or the platform cannot tell).
  final Future<Object?> Function()? _locationBlock;

  static const profilePath = '/api/v1/driver/profile';
  static const availabilityPath = '/api/v1/driver/availability';

  DriverSessionController? _session;
  Future<void> _queue = Future<void>.value();

  /// What the driver last asked for; the server follows it in order.
  bool _wantOnline = false;

  /// What the server last said (online or on a trip).
  bool serverOnline = false;

  /// v0.18.37 §61: the session is on a trip (Go offline = after it).
  bool get onTrip => _session?.status == DriverOnlineStatus.onTrip;

  /// v0.18.37 §61: Undo of "Going offline after this trip" (online while
  /// on the trip keeps him on it and clears the plan).
  Future<String?> undoGoOffline() => _serial(() async {
    final failed = await OfflineAfterTrips.request(_api, offline: false);
    // Owner phone test 2026-11-11: the app follows the server's plan.
    if (failed == null && onTrip) {
      _session?.setOnline(true);
      // v0.18.181 (owner 2026-11-28): Ångra on a trip = holding the trip
      // radar again; the server cleared next trips off with the plan.
      NextTripsSwitch.off.value = false;
    }
    return failed;
  });

  /// v0.18.65 §86: the trip sheet's radar stops (or starts) next-trip
  /// offers on the server too ([NextTripsSwitch]). In order of the taps,
  /// in a queue of its own: it never waits behind going online.
  ///
  /// v0.18.181 (`contract.json#nextTripsSwitch.tripRadarHold`, owner
  /// 2026-11-28): on a trip, off also means offline after this trip and on
  /// cancels that plan (whatever set it). The app shows it at once (the
  /// banner, the session's trip end) and follows the server's answer; if
  /// the server did not hear it, the plan goes back to what it was.
  Future<String?> setNextTrips({required bool on}) {
    final tripNow = onTrip;
    final pendingBefore = OfflineAfterTrips.pending.value;
    final availableBefore = _session?.availableAfterTrip;
    if (tripNow) {
      OfflineAfterTrips.pending.value = !on;
      _session?.setOnline(on);
    }
    Future<String?> send() async {
      final failed = await NextTripsSwitch.request(_api, on: on);
      if (!tripNow || !onTrip) return failed;
      if (failed != null) {
        OfflineAfterTrips.pending.value = pendingBefore;
        if (availableBefore != null) _session?.setOnline(availableBefore);
      } else {
        _session?.setOnline(!OfflineAfterTrips.pending.value);
      }
      return failed;
    }

    final before = _nextTrips;
    final result = before == null ? send() : before.then((_) => send());
    _nextTrips = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void>? _nextTrips;

  void attach(DriverSessionController session) {
    detach();
    OfflineAfterTrips.undoAction = undoGoOffline;
    OfflineAfterTrips.pending.addListener(_onPending);
    _session = session..addListener(_onSession);
    _onPending();
  }

  void detach() {
    OfflineAfterTrips.pending.removeListener(_onPending);
    _session?.removeListener(_onSession);
    _session = null;
  }

  /// Owner phone test 2026-11-11 ("when trip done the app still online"):
  /// the server held the plan (`Driver.offlineAfterTrip`) but the app's
  /// session never heard it, so its trip end went back online. Once the
  /// server says he goes offline after the trip (the trip sheet's row, or
  /// the profile after a restart), the session records it too, and its
  /// trip end is offline. Only a true is followed: a false also comes when
  /// the trip ends on the server first, and the Undo clears it itself.
  void _onPending() {
    if (OfflineAfterTrips.pending.value && onTrip) _session?.setOnline(false);
  }

  /// W2: the session's last status, to tell a trip that just ended.
  DriverOnlineStatus? _lastStatus;

  void _onSession() {
    final session = _session;
    if (session == null) return;
    final was = _lastStatus;
    _lastStatus = session.status;
    switch (session.status) {
      case DriverOnlineStatus.onTrip:
        // A trip (also one restored after a restart) sends its fixes: the
        // server checks the pickup and the drop-off from them.
        _reporter.start();
      case DriverOnlineStatus.online:
        // v0.18.65 §86: the server cleared next trips off with the trip.
        if (was == DriverOnlineStatus.onTrip) NextTripsSwitch.off.value = false;
        if (serverOnline) _startOnline();
      case DriverOnlineStatus.offline || DriverOnlineStatus.suspended:
        OfflineAfterTrips.pending.value = false;
        NextTripsSwitch.off.value = false;
        // §74 (owner Q14, 2026-11-09): the trip's sender stops the moment a
        // trip ends with the app offline. Before, the sender started by the
        // trip kept posting every 10 s with the driver "offline" (U17).
        if (was == DriverOnlineStatus.onTrip && !_wantOnline) _reporter.stop();
        // Offline after a trip, on hold, the driving limit…: the server
        // hears it too. Home's own switch already asked ([goOffline]).
        if (_wantOnline) {
          unawaited(goOffline());
        } else if (was == DriverOnlineStatus.onTrip && !serverOnline) {
          // W2 (real-screen run 2026-11-07, 3-cancel 047/192): a trip
          // restored after a restart ended and the app is back offline
          // (D11: a restart is offline), while the server put the driver
          // `online` again at the trip's end: dispatch offered him trips
          // his app never showed (Radar AV / Pausad). The server is set
          // offline too, as at the start ([settleAfterStart]).
          // L-RADAR-STUCK (owner 2026-12-24): unless nobody asked for
          // offline and the server says `resumeOnline`, as at the start.
          unawaited(_settleAfterTrip(session.offlineAfterTripUnasked));
        }
      case DriverOnlineStatus.goingOnline:
        break;
    }
  }

  Future<T> _serial<T>(Future<T> Function() run) {
    final result = _queue.then((_) => run());
    _queue = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  /// Goes online on the server. Null when done; else what to tell the
  /// driver (no car, fleet not approved, no connection…).
  Future<String?> goOnline() {
    final resuming = _resumePending;
    final answer = _goOnline();
    if (!resuming) return answer;
    // v0.18.198 (Fable NO-GO 2026-12-03): the Go online a quick reopen
    // started was refused (no fix, location off, terms, no answer): the
    // server still holds him online from before and [goOffline] sends
    // nothing (serverOnline was never set), so offline + the restart card
    // here, as decision 3.
    return answer.then((failed) async {
      _resumePending = false;
      if (failed != null) await settleOfflineNow();
      return failed;
    });
  }

  /// v0.18.198: [settleAfterStart] offered a resume and its Go online has
  /// not answered yet.
  bool _resumePending = false;

  Future<String?> _goOnline() {
    _wantOnline = true;
    // Contract §19: until the new terms are accepted the driver cannot go
    // online (the server refuses too); the terms screen shows again.
    final terms = DriverContentStore.instance;
    if (terms.blocksOnline) {
      _wantOnline = false;
      terms.askTerms();
      return Future<String?>.value(tr.contentTermsBlockOnline);
    }
    // Contract v0.18.5 `legal.accept` (G1-B2): the same for a new version
    // of the country's terms (`GET /legal/{country}` with reaccept).
    final legal = DriverLegal.instance;
    if (legal.due) {
      _wantOnline = false;
      unawaited(legal.askAgain());
      return Future<String?>.value(tr.contentTermsBlockOnline);
    }
    return _serial(() async {
      if (!_wantOnline) return null;
      try {
        // Decision 2: location off or not allowed on the phone keeps the
        // driver offline, and the server is not asked at all.
        final block = await _locationBlock?.call();
        if (block != null) {
          _wantOnline = false;
          return tr.locationRequired;
        }
        final fix = await _reporter.freshFix(goingOnline: true);
        // G3 live check (after 03c): going online without a position is
        // always refused (409 location_required), so it is not sent at all
        // (a long press, a reload while the GPS was still waking up).
        if (fix == null) {
          _wantOnline = false;
          return tr.locationRequired;
        }
        // v0.18.4 `auth.slowStart` covers going online: a sleeping server
        // answers after about 50 s, so wait up to 60 s.
        var profile = await _api.get(
          profilePath,
          timeout: ApiClient.signInTimeout,
        );
        for (var attempt = 0; attempt < 3; attempt++) {
          final status = profile['onlineStatus'];
          if (status == 'online' || status == 'on_trip') break;
          try {
            profile = await _api.post(
              availabilityPath,
              body: {
                'expectedVersion': profile['version'],
                'onlineStatus': 'online',
                'location': fix,
              },
              timeout: ApiClient.signInTimeout,
            );
          } on ApiError catch (error) {
            final current = error.projection;
            if (error.code != 'version_mismatch' || current == null) rethrow;
            profile = current;
          }
        }
        final status = profile['onlineStatus'];
        if (status != 'online' && status != 'on_trip') {
          _wantOnline = false;
          return tr.liveOnlineFailed;
        }
        serverOnline = true;
        // Live test 2026-10-30: an old "set offline" the feed replays must
        // not undo this Go online a second later.
        _dispatch.markOnline();
        final version = profile['version'];
        _onlineVersion = version is num ? version.toInt() : null;
        DriverSetOfflineNotice.instance.clear();
        // G3-R2: online, but outside his zones the popup says so.
        DriverAreaWatch.instance.observe(profile);
        _startOnline(first: fix);
        return null;
      } catch (error) {
        _wantOnline = false;
        DriverLog.warn('online refused: ${_detail(error)}', name: 'live');
        if (error is ApiError && error.detail == 'terms_not_accepted') {
          unawaited(DriverLegal.instance.askAgain());
        }
        return liveAvailabilityErrorMessage(error, online: true);
      }
    });
  }

  /// The Driver.version of the going-online answer.
  int? _onlineVersion;

  /// G3-R1: a profile read after going online says the server set the
  /// driver offline (no position for `autoOffline.noFixMinutes`).
  bool serverSetOffline({required String? onlineStatus, required int version}) {
    final since = _onlineVersion;
    return serverOnline &&
        _wantOnline &&
        since != null &&
        version > since &&
        onlineStatus == 'offline';
  }

  bool _settled = false;

  /// D11: the app starts offline after a restart (a reload of the web
  /// build, a crash, a cold start), but the server may still hold the
  /// driver `online` from before: it kept offering trips, and the admin
  /// saw the driver online, while the app showed the radar off with no
  /// feed and no location. Once per start, before the driver goes online,
  /// such a server state is turned offline. A trip under way (`on_trip`)
  /// is left alone.
  ///
  /// v0.18.198 (`contract.json#reopenGrace`, owner 2026-12-03 "Stay online
  /// if quick", decision 3 amended): when the server says
  /// `resumeOnline` (he was heard within the zone's reopenGraceSeconds, the
  /// server's clock), nothing is sent and true is returned: Home resumes
  /// online (the feed and location start again); if Home cannot, it calls
  /// [settleOfflineNow]. False: nothing to resume (offline was sent, or
  /// nothing was needed).
  Future<bool> settleAfterStart() {
    if (_settled) return Future<bool>.value(false);
    _settled = true;
    return _serial(() => _settleOffline(resume: true));
  }

  /// L-RADAR-STUCK: Home's way online after a restart, asked again when the
  /// trip that restart opened has ended.
  VoidCallback? onResumeAfterTrip;

  Future<void> _settleAfterTrip(bool mayResume) async {
    final resume = onResumeAfterTrip;
    final online = await _serial(
      () => _settleOffline(resume: mayResume && resume != null),
    );
    if (online) resume!();
  }

  /// v0.18.198: the resume [settleAfterStart] offered could not be done on
  /// the phone (location off, terms, a saved trip): offline + the restart
  /// card, as decision 3.
  Future<void> settleOfflineNow() {
    _resumePending = false;
    return _serial(() => _settleOffline(resume: false));
  }

  /// D11 / W2: a server that still holds this driver `online` while the
  /// app is offline (and was not asked online) is set offline; with
  /// [resume], a server that says `resumeOnline` is left online (true).
  Future<bool> _settleOffline({bool resume = false}) async {
    if (_wantOnline || serverOnline) return false;
    try {
      var profile = await _api.get(profilePath);
      if (resume &&
          !_wantOnline &&
          profile['onlineStatus'] == 'online' &&
          profile['resumeOnline'] == true) {
        DriverLog.info(
          'reopened within the grace: resume online',
          name: 'live',
        );
        _resumePending = true;
        return true;
      }
      for (var attempt = 0; attempt < 3; attempt++) {
        if (_wantOnline || profile['onlineStatus'] != 'online') return false;
        try {
          profile = await _api.post(
            availabilityPath,
            body: {
              'expectedVersion': profile['version'],
              'onlineStatus': 'offline',
            },
          );
          // Decision 3: the offline card says the app was restarted.
          if (profile['onlineStatus'] == 'offline') {
            DriverSetOfflineNotice.instance.show(
              reason: DriverOfflineReason.appRestart,
            );
          }
        } on ApiError catch (error) {
          final current = error.projection;
          if (error.code != 'version_mismatch' || current == null) rethrow;
          profile = current;
        }
      }
    } catch (error) {
      DriverLog.warn('start offline refused: ${_detail(error)}', name: 'live');
    }
    return false;
  }

  /// Goes offline on the server; the feed and location stop at once.
  /// Null when done; else what to tell the driver.
  Future<String?> goOffline() {
    // v0.18.37 §61: on a trip, Go offline = offline after all his trips;
    // the trip and its location go on, the server stops his offers.
    if (_session?.status == DriverOnlineStatus.onTrip) {
      return _serial(() async {
        final failed = await OfflineAfterTrips.request(_api, offline: true);
        // The session's trip end follows the server's plan (offline).
        if (failed == null && onTrip) _session?.setOnline(false);
        return failed;
      });
    }
    _wantOnline = false;
    _onlineVersion = null;
    DriverAreaWatch.instance.reset();
    _stopOnline();
    return _serial(() async {
      if (_wantOnline || !serverOnline) return null;
      try {
        var profile = await _api.get(profilePath);
        for (var attempt = 0; attempt < 3; attempt++) {
          if (profile['onlineStatus'] == 'offline') break;
          try {
            profile = await _api.post(
              availabilityPath,
              body: {
                'expectedVersion': profile['version'],
                'onlineStatus': 'offline',
              },
            );
          } on ApiError catch (error) {
            final current = error.projection;
            if (error.code != 'version_mismatch' || current == null) rethrow;
            profile = current;
          }
        }
        serverOnline = profile['onlineStatus'] != 'offline';
        return serverOnline ? tr.liveOfflineFailed : null;
      } catch (error) {
        DriverLog.warn('offline refused: ${_detail(error)}', name: 'live');
        return liveAvailabilityErrorMessage(error, online: false);
      }
    });
  }

  /// The session ended, also refused while online with no Go offline:
  /// nothing stays online for the next driver (the last driver's feed
  /// closes, Home shows offline, and the next Home sets the server offline
  /// as after a restart). The server is not asked: there is no session. A
  /// trip under way is left as it is.
  void signedOut() {
    if (onTrip) return;
    _wantOnline = false;
    serverOnline = false;
    _settled = false;
    _stopOnline();
    if (_session?.status == DriverOnlineStatus.online) {
      _session?.setOnline(false);
    }
  }

  /// The feed is open (or reconnecting by itself) until [_stopOnline].
  bool _feedOpen = false;

  void _startOnline({LiveFix? first}) {
    _reporter.start(first: first);
    if (_feedOpen) return;
    _feedOpen = true;
    unawaited(_dispatch.connect());
    _dispatch.refreshOffers();
  }

  /// Back on screen (owner, live test 2026-10-26: "driver don't receive
  /// offers"). A locked phone may have lost the offer feed without it
  /// closing and sent no position for minutes, so the server stopped
  /// choosing the driver. While online the feed is opened again from its
  /// last sequence, the open offers are read, and a fix goes out now
  /// rather than at the next tick.
  void resumed() {
    if (!_feedOpen) return;
    unawaited(_reporter.sendNow());
    // D12-5: a feed that sent a line (heartbeat) in the last 20 s is
    // alive and missed nothing: keep it, no new feed, no new read.
    if (_dispatch.feedFresh) return;
    unawaited(_dispatch.connect());
    _dispatch.refreshOffers();
  }

  void _stopOnline() {
    if (_session?.status != DriverOnlineStatus.onTrip) _reporter.stop();
    _feedOpen = false;
    unawaited(_dispatch.disconnect());
  }

  static String _detail(Object error) =>
      error is ApiError ? error.detail : error.runtimeType.toString();
}

/// Location batches while online (`POST /driver/location`, contract §3.3):
/// one fix every [every]. Dispatch only offers to a driver whose last fix
/// arrived in the last 120 s.
class LiveLocationReporter {
  LiveLocationReporter({
    required ApiClient api,
    required DriverLocationRepository location,
    this.every = defaultEvery,
    DateTime Function()? now,
    bool? restampHeldFix,
    PageVisibility? visibility,
    this.onRunning,
    FixTelemetry? telemetry,
    StalePositionWarning? warning,
    bool? markResent,
    bool Function()? inFront,
    Future<DriverLocation> Function()? recoveryRead,
    Future<void> Function()? reopenStreams,
    int? Function()? staleFixMaxMinutes,
    bool Function()? riderOnBoard,
  }) : _api = api,
       _location = location,
       _now = now ?? DateTime.now,
       _restamp = restampHeldFix ?? kIsWeb,
       _visibility = visibility ?? PageVisibility.platform(),
       _telemetry = telemetry ?? FixTelemetry(now: now),
       _warning = warning ?? StalePositionWarning.instance,
       _markResent = markResent ?? FixFreshnessFlags.markResent,
       _inFront = inFront ?? DriverLocationService.inFront,
       _recoveryRead =
           recoveryRead ??
           (location is DriverLocationService
               ? location.getRecoveryPosition
               : location.getCurrentPosition),
       _freshRead = location is DriverLocationService
           ? location.getFreshPosition
           : location.getCurrentPosition,
       _goOnlineRead = location is DriverLocationService
           ? location.getGoOnlinePosition
           : location.getCurrentPosition,
       _reopenStreams =
           reopenStreams ??
           (location is DriverLocationService
               ? DriverLocationService.reopenStreams
               : null),
       _recovery = FixRecovery(now: now),
       _staleFixMaxMinutes =
           staleFixMaxMinutes ??
           (() =>
               LiveDriverServices.instance?.config.current?.staleFixMaxMinutes),
       _riderOnBoard =
           riderOnBoard ??
           (() => LiveDriverServices.instance?.trips.riderOnBoard ?? false);

  /// Contract v0.18.233 (`onTrip.rideCheck.detection.long_stop`): with the
  /// rider on board the last position of a standing car is sent again for as
  /// long as the phone has no new one; the server counts it as standing
  /// time only (never as online, never for dispatch).
  final bool Function() _riderOnBoard;

  /// The server's `staleFixMaxMinutes` (country setting), null when unsent.
  final int? Function() _staleFixMaxMinutes;

  // Stale standing fix (lib/core/live/fix_freshness.dart).
  final FixTelemetry _telemetry;
  final StalePositionWarning _warning;
  final bool _markResent;
  final bool Function() _inFront;
  final Future<DriverLocation> Function() _recoveryRead;
  final Future<DriverLocation> Function() _freshRead;
  final Future<DriverLocation> Function() _goOnlineRead;
  final FixRecovery _recovery;

  /// Restarts the phone's one native stream for every listener.
  final Future<void> Function()? _reopenStreams;

  /// When the position stream was last (re)opened.
  DateTime? _watchOpenedAt;

  /// When sending started (the warning's clock before any fix went out).
  DateTime? _startedAt;

  /// Where this tick's fix came from (telemetry).
  FixSource _source = FixSource.none;

  static const defaultEvery = Duration(seconds: 10);

  /// A fix from the position stream younger than this goes out as it is.
  static const heldFresh = Duration(seconds: 20);

  /// Driver group 3 (live test 2026-10-30: one position after going
  /// online, then "No recent accurate GPS fix" every tick): the reporter
  /// no longer asks for a brand-new one-shot fix every 10 s, which a
  /// browser (and a phone indoors) cannot give in time. It keeps the
  /// position stream open while running and sends its latest fix.
  /// A browser's stream reports only when the position changes, so a
  /// laptop standing still sends no new fix. On the web ([_restamp]) the
  /// last real fix is sent again stamped now while the page is visible
  /// ([_visibility]). G5 live re-test round 2 (coordinator 2026-11-01):
  /// the PR #412 limit of `autoOffline.noFixMinutes` after the real fix is
  /// gone; a still laptop's Chromium gives no new fix and was set offline.
  /// A hidden tab sends nothing at all: Chrome throttles its timer and its
  /// geolocation watch goes quiet without an error, so re-sending there
  /// would keep a driver who left the laptop online forever and defeat
  /// G3-R1 (offline after `noFixMinutes` without a position). When the tab
  /// shows again a fresh fix is asked for at once.
  ///
  /// Trade-off: the contract's GeoFix has one timestamp (`measuredAt`) and
  /// no field for "re-sent", so a re-sent fix carries the send time, up to
  /// `noFixMinutes` later than the real measurement. This is accepted only
  /// for a visible, stationary tab, where the driver is still at that
  /// point; after the limit only real measurements (a one-shot read with
  /// its own time) go out, so the server's auto-offline still works.
  final bool _restamp;

  /// The page's visibility on the web; null elsewhere (always visible).
  final PageVisibility? _visibility;

  StreamSubscription<bool>? _visibilityWatch;

  bool get _pageVisible => _visibility?.visible ?? true;

  /// Called with true when sending starts and false when it stops
  /// (decision 1: the background location mode follows it).
  final void Function(bool running)? onRunning;

  /// G17: told after each position the server took ([lastFix] is new).
  void Function()? onSent;

  StreamSubscription<DriverLocation>? _watch;
  DriverLocation? _held;
  static const locationPath = '/api/v1/driver/location';

  /// The longest one GPS read may take.
  ///
  /// Device run 4 (2026-11-12, Go online refused with "Turn on location"
  /// before any server call while Home had a position): this was 8 s, the
  /// same as [DriverLocationService.oneShotLimit], so it always fired
  /// first (the permission checks come before the one-shot) and the
  /// service's last-known fallback (at most 30 s old, 50 m) never answered
  /// Go online. It is now the one-shot limit plus [readFallbackMargin] for
  /// the permission checks and the last-known read. The web is unchanged:
  /// its one-shot ends at the same limit and has no last-known fix, so the
  /// read still fails then and the held fix rules below apply as before.
  static const readTimeout = Duration(seconds: 12);

  /// Time [readTimeout] leaves after the one-shot limit.
  static const readFallbackMargin = Duration(seconds: 4);

  final ApiClient _api;
  final DriverLocationRepository _location;
  final DateTime Function() _now;
  final Duration every;

  Timer? _timer;
  bool _sending = false;

  /// D12-8: after a 429/503 with Retry-After nothing is sent before this.
  DateTime? _pausedUntil;

  /// The longest Retry-After the sender honours.
  static const maxRetryAfter = Duration(seconds: 60);

  /// The last fix sent, as the contract's `GeoFix`.
  LiveFix? lastFix;

  /// Audit 2026-11-20 item 4: the fixes not sent during a network drop,
  /// oldest first, sent with the next fix (contract `LocationBatch`, at
  /// most 50); only the newest [maxQueued] are kept.
  final List<LiveFix> _unsent = <LiveFix>[];
  static const maxQueued = 30;

  @visibleForTesting
  List<LiveFix> get unsent => List.unmodifiable(_unsent);

  void _keepUnsent(LiveFix fix) {
    final at = fix['measuredAt'];
    if (_unsent.any((f) => f['measuredAt'] == at)) return;
    _unsent.add(fix);
    if (_unsent.length > maxQueued) {
      _unsent.removeRange(0, _unsent.length - maxQueued);
    }
  }

  /// The kept fixes the server still takes (younger than [maxResendAge]),
  /// then [fix]; the same fix is not sent twice.
  List<LiveFix> _batchWith(LiveFix fix) {
    final at = fix['measuredAt'];
    return [
      for (final kept in _unsent)
        if (kept['measuredAt'] != at && _youngEnough(kept)) kept,
      fix,
    ];
  }

  bool _youngEnough(LiveFix fix) {
    final at = DateTime.tryParse('${fix['measuredAt']}');
    return at != null && _now().difference(at) <= maxResendAge;
  }

  /// LOC-4: the newest place the phone gave, sent or not.
  DriverLocation? _newest;

  /// The newest place known, with its own width and time: what Arrived, SOS
  /// and a ride check send. Not [lastFix]: that one is up to a tick old, and
  /// older still when the last send failed. The server judges the width.
  LiveFix? get newestFix {
    final read = _newest?.measuredAt == null ? null : _wire(_newest!);
    final at = _measuredAt(read), sentAt = _measuredAt(lastFix);
    return at != null && (sentAt == null || at.isAfter(sentAt))
        ? read
        : lastFix;
  }

  /// LOC-4: location is switched off, or not allowed, on the phone. Until it
  /// gives a place again the last one is not sent again, and the driver sees
  /// the notice of an old position at once.
  bool _locationOff = false;

  void _noteOff(Object error) {
    if (_restamp || !DriverLocationService.isSwitchedOff(error)) return;
    _locationOff = true;
    if (running) _warning.update(true, inFront: _inFront());
  }

  void _noteRead(DriverLocation location) {
    _locationOff = false;
    final at = location.measuredAt, newest = _newest?.measuredAt;
    if (newest == null || at != null && at.isAfter(newest)) _newest = location;
  }

  /// Where the phone last was, from [lastFix]: a screen that opens before its
  /// own GPS read lands (the trip screen right after an accept) starts the
  /// car here instead of at a fixed point in Stockholm.
  GeoPoint? get lastKnownPoint {
    final fix = lastFix;
    final lat = fix?['lat'];
    final lng = fix?['lng'];
    if (lat is! num || lng is! num) return null;
    final point = GeoPoint(lat.toDouble(), lng.toDouble());
    return point.isValid ? point : null;
  }

  bool get running => _timer != null;

  /// [first]: the fix the server just took with Go online (G5 live test:
  /// an emulator standing still answered no one-shot read and the server
  /// got no `POST /driver/location` for minutes). It goes out at once, so
  /// the position never waits for the GPS to move; the ticks follow every
  /// [every] whether the position changed or not.
  void start({LiveFix? first}) {
    if (_timer != null) return;
    _startedAt = _now();
    _timer = Timer.periodic(every, (_) => unawaited(sendNow()));
    onRunning?.call(true);
    _openWatch();
    _visibilityWatch = _visibility?.changes.listen((visible) {
      // Back on screen: ask for a fresh fix now, not the held one.
      if (visible && running) unawaited(sendNow(fresh: true));
    });
    unawaited(sendNow(first: first));
  }

  void stop() {
    if (_timer == null) return;
    _timer?.cancel();
    _timer = null;
    unawaited(_watch?.cancel());
    _watch = null;
    unawaited(_visibilityWatch?.cancel());
    _visibilityWatch = null;
    // G5 live re-test round 2: the web keeps its last real position, so a
    // Go online from a still laptop (Chromium gives nothing new) takes it.
    if (!_restamp) _forgetHeld();
    _locationOff = false;
    _startedAt = null;
    _telemetry.reset();
    _recovery.reset();
    _warning.clear();
    onRunning?.call(false);
  }

  void _openWatch() {
    _watchOpenedAt = _now();
    _watch = _location
        .watchPosition(distanceFilterMeters: 0)
        .listen(
          _hold,
          // No signal or no permission: the next tick reads once instead.
          onError: (Object error) {
            // Chromium's watch reports timeouts for a position that does
            // not change: on the web the held fix stays (G5 re-test). A
            // revoked permission, location off or any other error clears
            // it (checker).
            if (_restamp && error is TimeoutException) return;
            _forgetHeld();
            _noteOff(error);
          },
          cancelOnError: false,
        );
  }

  void _hold(DriverLocation location) {
    _noteRead(location);
    _held = location;
    _heldAt = location.measuredAt ?? _now();
    _recovery.reset();
  }

  void _forgetHeld() {
    _held = null;
    _heldAt = null;
  }

  /// When the held fix was really measured (or received, if undated).
  DateTime? _heldAt;

  /// Checker on G5 re-test round 2: a visible web tab re-sends its held
  /// fix stamped now for at most this long after the real measurement, so
  /// a dead GPS never looks fresh to dispatch forever.
  static const restampLimit = Duration(minutes: 30);

  /// Go online on the web takes the held fix (stamped now) only when it
  /// was really measured within this time (never yesterday's position).
  static const onlineHeldLimit = Duration(minutes: 10);

  bool _heldWithin(Duration limit) {
    final since = _heldAt;
    return since != null && _now().difference(since) < limit;
  }

  /// The stream's latest fix when it can go out now, else null.
  LiveFix? _heldFix() {
    final held = _held;
    if (held == null) return null;
    final at = held.measuredAt;
    final age = at == null ? null : _now().difference(at);
    if (age != null && age <= heldFresh && age >= -gpsClockSkewTolerance) {
      _source = FixSource.fresh;
      return _wire(held);
    }
    if (!_restamp || !_pageVisible || !_heldWithin(restampLimit)) {
      return null;
    }
    _source = FixSource.resent;
    // G5 live re-test round 2: a visible tab keeps sending its held fix
    // stamped now on every tick for [restampLimit] after the real fix
    // (the old noFixMinutes limit set a still laptop offline at 5 min).
    // A hidden tab still sends nothing.
    return _wire(held, measuredAt: _now());
  }

  /// A fix read now, or null when the phone has none (no permission, no
  /// signal) within [readTimeout].
  ///
  /// G3 live check (after 03c, "after a reload Go online is refused"): a
  /// browser answers this one-shot from its own fix of the last 30 s, but
  /// may stamp it with the time it first had it — before the reload — and
  /// the server refuses a fix older than 2 minutes. In the browser
  /// ([_restamp]) the answer to "where am I now" is stamped now; the old
  /// held fix of the stream is never used for going online.
  /// [goingOnline]: a rough answer is asked once more
  /// ([DriverLocationService.getGoOnlinePosition]).
  Future<LiveFix?> freshFix({bool goingOnline = false}) async {
    final read = await _readOnce(goingOnline: goingOnline);
    if (read == null) {
      // Web, G5 re-test round 2: no answer for a still position; the last
      // real position, stamped now, while the tab is visible.
      final held = _held;
      if (!_restamp ||
          !_pageVisible ||
          held == null ||
          !_heldWithin(onlineHeldLimit)) {
        return null;
      }
      return _wire(held, measuredAt: _now());
    }
    if (_restamp) _hold(read);
    final at = read.measuredAt;
    // The bound: this read is a one-shot asked of the browser with
    // `maximumAge` 30 s (DriverLocationService.webMaximumAge), so the
    // browser vouches that the position is at most 30 s old even when its
    // timestamp says otherwise (a stamp kept from before the reload). Only
    // such an answer, read just now, is restamped; the stream's held fix
    // is never used here, and a phone build (no restamp) sends the stamp
    // as it came.
    final stale = at == null || _now().difference(at) > heldFresh;
    return _wire(read, measuredAt: _restamp && stale ? _now() : null);
  }

  /// [recover]: the stream is quiet; the read asks the GPS itself
  /// ([DriverLocationService.getRecoveryPosition]).
  Future<DriverLocation?> _readOnce({
    bool recover = false,
    bool goingOnline = false,
  }) async {
    try {
      final ask = recover
          ? _recoveryRead
          : goingOnline
          ? _goOnlineRead
          : _freshRead;
      final read = await ask().timeout(readTimeout);
      _noteRead(read);
      return read;
    } catch (error) {
      _noteOff(error);
      return null;
    }
  }

  /// Reads the position and sends it; a failure waits for the next tick.
  /// With [fresh] the held fix is skipped and a new one is read.
  Future<bool> sendNow({bool fresh = false, LiveFix? first}) async {
    // A hidden web tab sends nothing, so the server's auto-offline works.
    if (_restamp && !_pageVisible) return false;
    if (_sending) return false;
    final paused = _pausedUntil;
    if (paused != null && _now().isBefore(paused)) return false;
    _sending = true;
    _source = first != null ? FixSource.readOnce : FixSource.none;
    LiveFix? tried;
    try {
      var fix = first ?? (fresh ? null : _heldFix());
      if (fix == null) {
        // Stale standing fix item 2: a stream quiet for 25 s is restarted
        // (in front) and the GPS asked for a new fix, with back-off.
        final recover =
            !_restamp && first == null && _recovery.due(_streamQuietFor());
        if (recover) _restartQuietStream();
        final read = await _readOnce(recover: recover);
        if (read != null && _restamp) _hold(read);
        fix = read == null ? null : _wire(read);
        if (fix != null) _source = FixSource.readOnce;
      }
      // G5 live re-test: a phone standing still (no stream event, no
      // one-shot answer) sends its last OS fix again, with the OS's own
      // time, on every tick; the server counts the send (received_at), so
      // the driver is not stale after 120 s. Never re-stamped on a phone;
      // older than [maxResendAge] the server drops it anyway.
      // A [fresh] ask (the tab shows again, a resume) wants a new read only.
      if (fix == null && !_restamp && !fresh && !_locationOff) {
        fix = _lastOsFix();
        if (fix != null) {
          _source = FixSource.resent;
          // Item 3: marked as re-sent once the contract has the field.
          if (_markResent) {
            fix = {
              ...fix,
              FixFreshnessFlags.resentFixField: _now()
                  .toUtc()
                  .toIso8601String(),
            };
          }
        }
      }
      if (fix == null) return false;
      tried = fix;
      final ack = await _api.post(
        locationPath,
        body: {'fixes': _batchWith(fix)},
        // D-B: no readable session, no post (it could only be refused).
        requireSession: true,
      );
      _unsent.clear();
      // A resentAt belongs to this one send only (contract v0.18.218).
      lastFix = Map.of(fix)..remove(FixFreshnessFlags.resentFixField);
      onSent?.call();
      // G3-R2: "You are not eligible to drive in this area" once per entry.
      DriverAreaWatch.instance.observe(ack);
      return true;
    } catch (error) {
      DriverLog.warn('location not sent: ${error.runtimeType}', name: 'live');
      final status = error is ApiError ? error.statusCode : null;
      if (status == null ||
          status >= 500 ||
          status == 429 ||
          status == 408 ||
          status == 401) {
        // A network drop, a busy server or a sign-in being renewed: kept
        // for the next send.
        if (tried != null) _keepUnsent(tried);
      } else {
        // The server refused the batch: the kept fixes go no further.
        _unsent.clear();
      }
      if (error is ApiError &&
          (error.statusCode == 429 || error.statusCode == 503)) {
        final wait = error.retryAfter;
        if (wait != null) {
          _pausedUntil = _now().add(
            wait > maxRetryAfter ? maxRetryAfter : wait,
          );
        }
      }
      return false;
    } finally {
      _sending = false;
      _afterTick(tried);
    }
  }

  DateTime? _measuredAt(LiveFix? fix) =>
      DateTime.tryParse('${fix?['measuredAt'] ?? ''}');

  /// Items 1 and 4 after every tick: the telemetry, and the driver warning
  /// when the fix the server holds nears its limit.
  void _afterTick(LiveFix? tried) {
    try {
      final now = _now();
      final inFront = _inFront();
      final triedAt = _measuredAt(tried);
      _telemetry.tick(
        _source,
        triedAt == null ? null : now.difference(triedAt),
        inFront: inFront,
      );
      if (!running) return;
      final since = _measuredAt(lastFix) ?? _startedAt;
      if (since == null) return;
      _warning.update(
        _locationOff ||
            now.difference(since) >=
                FixAgeLimits.warnAfter(
                  markResent: _markResent,
                  serverMinutes: _staleFixMaxMinutes(),
                  moving: lastFix?['moving'] == true,
                ),
        inFront: inFront,
      );
    } catch (error) {
      DriverLog.warn('fix telemetry: ${error.runtimeType}', name: 'live');
    }
  }

  /// How long the position stream has given nothing fresh: since its last
  /// fix or its (re)start, whichever is later.
  Duration _streamQuietFor() {
    final now = _now();
    final opened = _watchOpenedAt;
    final heldAt = _held == null ? null : _heldAt;
    final last = opened == null
        ? heldAt
        : heldAt == null || opened.isAfter(heldAt)
        ? opened
        : heldAt;
    return last == null ? const Duration(days: 1) : now.difference(last);
  }

  /// Item 2: a quiet stream is closed and opened again, only while the app
  /// is in front. In the background Android may not start the location
  /// service again and iOS may not start updates under When In Use, so
  /// the running stream is never closed there; the recovery read alone
  /// asks for a new fix.
  void _restartQuietStream() {
    if (!running || _watch == null || !_inFront()) return;
    DriverLog.info('position stream quiet: restarted', name: 'live');
    final old = _watch;
    _watch = null;
    final others = _reopenStreams;
    if (others == null) {
      unawaited(old?.cancel());
      _openWatch();
      return;
    }
    // Decision 274: Home or the trip screen listens to the same native
    // stream; it only starts again when all of them let go.
    _watchOpenedAt = _now();
    unawaited(() async {
      // Whatever the phone answers, or if it never does: a new stream.
      for (final close in [() async => old?.cancel(), others]) {
        try {
          await close().timeout(restartLimit);
        } catch (error) {
          DriverLog.warn('stream restart: ${error.runtimeType}', name: 'live');
        }
      }
      if (running && _watch == null) _openWatch();
    }());
  }

  /// The longest each step of a restart may take.
  static const restartLimit = Duration(seconds: 3);

  /// The server drops a fix measured longer ago than this (10 min).
  static const maxResendAge = Duration(minutes: 10);

  /// The newest real fix of the phone (the stream's, else the last sent),
  /// unchanged, when the server still takes it.
  LiveFix? _lastOsFix() {
    DateTime? timeOf(LiveFix? fix) =>
        DateTime.tryParse('${fix?['measuredAt']}');
    final held = _held;
    final stream = held?.measuredAt == null ? null : _wire(held!);
    final sent = lastFix;
    final streamAt = timeOf(stream), sentAt = timeOf(sent);
    final candidate =
        streamAt != null && (sentAt == null || streamAt.isAfter(sentAt))
        ? stream
        : sent;
    final at = timeOf(candidate);
    if (candidate == null || at == null) return null;
    final age = _now().difference(at);
    // Contract v0.18.218: a fix marked resentAt counts up to the country's
    // staleFixMaxMinutes (default 20) and is stored up to max(10, it), so
    // re-sending goes on that long.
    final limit = _markResent
        ? FixAgeLimits.resendFor(serverMinutes: _staleFixMaxMinutes())
        : maxResendAge;
    final standing = _riderOnBoard() && candidate['moving'] != true;
    if (age > limit && !standing || age < -gpsClockSkewTolerance) return null;
    return candidate;
  }

  LiveFix? _wire(DriverLocation location, {DateTime? measuredAt}) {
    final point = location.point;
    if (!point.isValid) return null;
    final heading = location.headingDegrees;
    final speed = location.speedMetersPerSecond;
    final accuracy = location.accuracyMeters;
    return {
      'lat': point.latitude,
      'lng': point.longitude,
      'accuracy': accuracy != null && accuracy.isFinite && accuracy >= 0
          ? accuracy
          : 100.0,
      if (heading.isFinite && heading >= 0 && heading < 360) 'heading': heading,
      if (speed != null && speed.isFinite && speed >= 0) 'speedMps': speed,
      if (speed != null && speed.isFinite) 'moving': speed >= 1,
      'measuredAt': (measuredAt ?? location.measuredAt ?? _now())
          .toUtc()
          .toIso8601String(),
    };
  }
}
