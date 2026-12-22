import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/prefs_active_ride_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/main.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../audit/phase5/live_fixture.dart' show FixedGps;
import '../s6/s6_harness.dart' show projection, savedTrip, tripId;

/// Job 19: a suspended driver in the real app (`MoveraApp`), from a cold
/// start, with what movera-server answers him today: he is signed in and the
/// profile says `accountStatus: suspended` (never a 403).
class _Server {
  String accountStatus = 'suspended';
  String onlineStatus = 'offline';
  String? activeTripId;
  int version = 3;

  /// Every call is refused with 403 account_suspended (contract v0.18.231
  /// `supportDesk.releaseConditions`; movera-server does not do this to a
  /// driver today).
  bool refuses = false;

  /// The profile answers 500 ...
  bool profileFails = false;

  /// ... or does not answer until completed.
  Completer<void>? holdProfile;
  final sent = <String>[];

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Map<String, Object?> get _profile => {
    'driverId': 'd1',
    'accountStatus': accountStatus,
    'firstName': 'Ada',
    'country': 'SE',
    'onlineStatus': onlineStatus,
    'version': version,
    'activeTripId': ?activeTripId,
  };

  Future<http.Response> call(http.Request request) async {
    final path = request.url.path.replaceFirst('/api/v1', '');
    sent.add('${request.method} $path');
    if (refuses) {
      return _json({
        'code': 'forbidden',
        'reason': 'account_suspended',
        'message': 'x',
      }, 403);
    }
    switch (path) {
      case '/driver/profile' || '/driver/home-badges':
        await holdProfile?.future;
        if (profileFails) return _json({'code': 'internal'}, 500);
        return _json(
          path == '/driver/profile'
              ? _profile
              : {
                  'profile': _profile,
                  'notifications': {'items': <Object>[], 'nextCursor': null},
                  'reminders': {'items': <Object>[], 'blocksOnline': 0},
                  'onboardingSettings': null,
                },
        );
      case '/support/tickets':
        return _json({'items': <Object>[], 'nextCursor': null});
      case '/trips/$tripId':
        return _json(projection('in_trip', version: 4));
    }
    return http.Response('', 503);
  }
}

const _sheet = ValueKey<String>('driver-suspended-state');

void main() {
  late _Server server;

  setUp(() {
    server = _Server();
    SharedPreferences.setMockInitialValues({});
    IslandMessages.reset();
    ScheduledRideStore.reset();
    final previous = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: false,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      radarSound: false,
      authRequired: true,
      apiBaseUrl: 'https://api.test.movera.se',
    );
    addTearDown(() => DriverRuntimeConfig.current = previous);
  });

  Future<void> run(WidgetTester tester, Duration time) async {
    const step = Duration(milliseconds: 250);
    for (var t = Duration.zero; t < time; t += step) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(step);
    }
  }

  Future<void> openApp(WidgetTester tester) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MoveraApp(
        tokenStore: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        httpClient: MockClient((request) => server(request)),
        locationRepository: FixedGps(),
      ),
    );
    await run(tester, const Duration(seconds: 6));
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await run(tester, const Duration(seconds: 6));
    LiveDriverServices.instance = null;
  }

  DriverRuntimeScope scope(WidgetTester tester) => tester
      .widgetList<DriverRuntimeScope>(find.byType(DriverRuntimeScope))
      .first;
  DriverSessionController session(WidgetTester tester) => scope(tester).session;
  DriverAccountSession account(WidgetTester tester) => scope(tester).account!;

  Future<void> tapRadar(WidgetTester tester) async {
    await tester.tap(find.text('PAUSED').hitTestable());
    await run(tester, const Duration(seconds: 1));
  }

  testWidgets('cold start: PAUSED, the sheet, "Contact support", and the '
      'support chat opens; he never goes online', (tester) async {
    await openApp(tester);
    expect(find.byType(DriverHome), findsOneWidget);
    expect(session(tester).isSuspended, isTrue);
    await tapRadar(tester);
    expect(find.byKey(_sheet), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('driver-suspended-support')));
    await run(tester, const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('live-support-inbox')), findsOneWidget);
    expect(server.sent, contains('GET /support/tickets'));
    session(tester).setOnline(true);
    session(tester).setOnline(false);
    expect(session(tester).isSuspended, isTrue);
    expect(server.sent, isNot(contains('POST /driver/availability')));
    await closeApp(tester);
  });

  testWidgets('"active" ends it without a restart, by the normal read every '
      '60 s, and the sheet closes', (tester) async {
    await openApp(tester);
    await tapRadar(tester);
    server
      ..accountStatus = 'active'
      ..version = 4;
    await run(tester, const Duration(seconds: 62));
    expect(session(tester).status, DriverOnlineStatus.offline);
    expect(find.byKey(_sheet), findsNothing);
    expect(find.text('PAUSED'), findsNothing);
    // Not left as "not active" either.
    expect(
      tester.state<State>(find.byType(DriverHome)),
      isA<State>().having(
        (home) => (home as dynamic).isAccountActivated,
        'isAccountActivated',
        isTrue,
      ),
    );
    await closeApp(tester);
  });

  testWidgets('he signs out from the sheet: Sign in', (tester) async {
    await openApp(tester);
    await tapRadar(tester);
    final running = session(tester);
    await tester.tap(find.byKey(const ValueKey('driver-suspended-sign-out')));
    await run(tester, const Duration(seconds: 8));
    expect(find.byType(DriverSignIn), findsOneWidget);
    expect(find.byKey(_sheet), findsNothing);
    expect(running.isSuspended, isFalse);
    await closeApp(tester);
  });

  testWidgets('suspended while the app is open: by the normal read', (
    tester,
  ) async {
    server.accountStatus = 'active';
    await openApp(tester);
    expect(session(tester).isSuspended, isFalse);
    server
      ..accountStatus = 'suspended'
      ..version = 4;
    await run(tester, const Duration(seconds: 62));
    expect(session(tester).isSuspended, isTrue);
    // Shown once: nothing opens by itself, read after read.
    await run(tester, const Duration(seconds: 62));
    expect(find.byKey(_sheet), findsNothing);
    await closeApp(tester);
  });

  testWidgets('a failed or a slow read changes nothing', (tester) async {
    server.accountStatus = 'active';
    await openApp(tester);
    server.profileFails = true;
    await run(tester, const Duration(seconds: 62));
    expect(session(tester).isSuspended, isFalse);
    server
      ..profileFails = false
      ..holdProfile = Completer<void>();
    await run(tester, const Duration(seconds: 62));
    expect(session(tester).isSuspended, isFalse);
    server.accountStatus = 'suspended';
    server.version = 4;
    server.holdProfile!.complete();
    server.holdProfile = null;
    await run(tester, const Duration(seconds: 62));
    expect(session(tester).isSuspended, isTrue);
    // And suspended stays suspended while the server cannot be read.
    server.profileFails = true;
    await run(tester, const Duration(seconds: 62));
    expect(session(tester).isSuspended, isTrue);
    await closeApp(tester);
  });

  for (final status in ['on_hold', 'pending', 'active']) {
    testWidgets('$status is not suspended', (tester) async {
      server.accountStatus = status;
      await openApp(tester);
      expect(session(tester).isSuspended, isFalse);
      expect(find.text('PAUSED'), findsNothing);
      // The sign-up pages run for a pending account: no Home to leave.
      await closeApp(tester);
    });
  }

  testWidgets('during a ride, also after a restart: the ride stays until it '
      'has ended, then Suspended', (tester) async {
    server
      ..activeTripId = tripId
      ..onlineStatus = 'on_trip';
    await openApp(tester);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(session(tester).activeTripId, tripId);
    expect(session(tester).isSuspended, isFalse);
    // Read again during the ride.
    await tester.runAsync(() => account(tester).refresh());
    await run(tester, const Duration(seconds: 1));
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(session(tester).isOnline, isTrue);
    server.activeTripId = null;
    session(tester).endTrip();
    expect(session(tester).isSuspended, isTrue);
    await closeApp(tester);
  });

  group('403 account_suspended', () {
    testWidgets('cold start: Suspended once, no loop of calls or sign-ins; '
        'a good answer ends it', (tester) async {
      server.refuses = true;
      await openApp(tester);
      expect(find.byType(DriverHome), findsOneWidget);
      expect(find.byType(DriverSignIn), findsNothing);
      expect(session(tester).isSuspended, isTrue);
      await tapRadar(tester);
      expect(find.byKey(_sheet), findsOneWidget);
      server.sent.clear();
      await run(tester, const Duration(seconds: 62));
      expect(find.byKey(_sheet), findsOneWidget);
      // The usual reading of the account goes on, not faster.
      expect(
        server.sent.where((c) => c.contains(RegExp('profile|home-badges'))),
        hasLength(lessThanOrEqualTo(2)),
      );
      expect(server.sent.where((c) => c.contains('/auth/')), isEmpty);
      server
        ..refuses = false
        ..accountStatus = 'active';
      await run(tester, const Duration(seconds: 62));
      expect(session(tester).isSuspended, isFalse);
      expect(find.byKey(_sheet), findsNothing);
      await closeApp(tester);
    });

    testWidgets('on any later call', (tester) async {
      server.accountStatus = 'active';
      await openApp(tester);
      server.refuses = true;
      await run(tester, const Duration(seconds: 62));
      expect(session(tester).isSuspended, isTrue);
      await closeApp(tester);
    });

    testWidgets('restart during a ride: the saved ride opens and stays', (
      tester,
    ) async {
      await PrefsActiveRideRepository().save(savedTrip(ActiveRideStage.onTrip));
      server.refuses = true;
      await openApp(tester);
      expect(find.byType(AcceptRide), findsOneWidget);
      await run(tester, const Duration(seconds: 40));
      expect(find.byType(AcceptRide), findsOneWidget);
      session(tester).endTrip();
      expect(session(tester).isSuspended, isTrue);
      await closeApp(tester);
    });

    testWidgets('during a ride: the ride stays', (tester) async {
      server
        ..accountStatus = 'active'
        ..activeTripId = tripId
        ..onlineStatus = 'on_trip';
      await openApp(tester);
      expect(find.byType(AcceptRide), findsOneWidget);
      server.refuses = true;
      await run(tester, const Duration(seconds: 40));
      expect(find.byType(AcceptRide), findsOneWidget);
      expect(session(tester).activeTripId, tripId);
      await closeApp(tester);
    });
  });

  test('suspended during a ride, active again before it ends', () {
    final session = DriverSessionController()..setOnline(true);
    session.beginTrip('a');
    session.suspend();
    expect(session.availableAfterTrip, isFalse);
    session.reinstate();
    expect(session.availableAfterTrip, isTrue);
    session.endTrip();
    expect(session.status, DriverOnlineStatus.online);
  });
}
