import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/otp_challenge.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/history/today_earnings.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/notifications/driver_notifications.dart';
import 'package:movera/core/payments/paid_in_app.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/main.dart';
import 'package:movera/presentation/driver/account/driver_details_screen.dart';
import 'package:movera/presentation/driver/auth/sign_in.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'phase5/live_fixture.dart';

/// A new sign-in gets its own set-up (push, zones, settings, content) also
/// when the session before it is still ending.
String _jwt(String driverId) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'sub': driverId})}.sig';
}

const _zones = '/api/v1/driver/zones';
const _config = '/api/v1/driver/config';
const _content = '/api/v1/driver/content';
const _push = '/api/v1/push/config';

/// The phone's storage; the first removal of [slow] waits for [release].
class _Store extends InMemorySharedPreferencesStore {
  _Store() : super.empty();
  String? slow;
  final release = Completer<void>();
  @override
  Future<bool> remove(String key) async {
    if (key == slow) {
      slow = null;
      await release.future;
    }
    return super.remove(key);
  }
}

void main() {
  var driver = 'drv_A';
  var tokens = MemoryTokenStore();

  /// Each signed-in read: the path and the driver it was asked for.
  final reads = <(String, String)>[];

  /// Whose settings streams the app closed.
  final closedStreams = <String>[];

  /// What the held sign-out answers, or null: answered at once.
  Completer<void>? signOutHeld;
  var signOuts = 0;

  /// How often the push settings were asked for: the start of its set-up.
  var pushSetUps = 0;

  http.Client server() => MockClient.streaming((request, body) async {
    final path = request.url.path;
    http.StreamedResponse json(Object value, [int status = 200]) =>
        http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode(value))),
          status,
          headers: {'content-type': 'application/json'},
        );
    if (path.endsWith('/auth/sign-out')) {
      signOuts++;
      await signOutHeld?.future;
      return json({});
    }
    if (path.endsWith('/auth/otp/verify')) {
      return json({
        'accessToken': _jwt(driver),
        'refreshToken': 'refresh-$driver',
      });
    }
    if (path.endsWith('/auth/test-accounts')) return json({'accounts': []});
    if (path.contains('/legal/')) return json({});
    // Asked without a session: no push settings here, so the phone's own
    // part of the set-up is not run.
    if (path == _push) {
      pushSetUps++;
      return json({'enabled': false});
    }
    final bearer = request.headers['Authorization'];
    final asked = [
      for (final id in ['drv_A', 'drv_B', 'drv_C'])
        if (bearer == 'Bearer ${_jwt(id)}') id,
    ].firstOrNull;
    if (asked == null) return json({'code': 'unauthorized'}, 401);
    reads.add((path, asked));
    // The settings stream is open and quiet.
    if (path.endsWith('/stream')) {
      return http.StreamedResponse(
        StreamController<List<int>>(
          onCancel: () => closedStreams.add(asked),
        ).stream,
        200,
        headers: {'content-type': 'text/event-stream'},
      );
    }
    if (path == '/api/v1/driver/profile') {
      return json({
        'driverId': asked,
        'accountStatus': 'pending',
        'onlineStatus': 'offline',
        'firstName': '',
        'country': 'SE',
        'zoneIds': <Object>[],
        'categoryIds': <Object>[],
        'documents': <Object>[],
        'version': 1,
      });
    }
    return switch (path) {
      _zones => json({'zones': <Object>[]}),
      _config => json({'version': 1}),
      _content => json({'version': 1}),
      '/api/v1/driver/earnings' => json({
        'periods': [
          {
            'from': DateTime.now().toIso8601String(),
            'net': {'amountMinor': 41800, 'currency': 'SEK'},
          },
        ],
      }),
      _ => json({'code': 'unavailable'}, 503),
    };
  });

  Future<void> boot(WidgetTester tester, _Store store, String kept) async {
    reads.clear();
    pushSetUps = 0;
    signOuts = 0;
    signOutHeld = null;
    tokens = MemoryTokenStore();
    await tokens.save(access: _jwt(kept), refresh: 'refresh-$kept');
    SharedPreferences.setMockInitialValues({});
    final original = SharedPreferencesStorePlatform.instance;
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(() => SharedPreferencesStorePlatform.instance = original);
    final previous = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      liveMapTicker: false,
      reservationPopup: false,
      islandHint: false,
      radarSound: false,
      authRequired: true,
      apiBaseUrl: 'https://api.test.movera.se',
    );
    addTearDown(() => DriverRuntimeConfig.current = previous);
    addTearDown(DriverCategoryChoice.reset);
    addTearDown(InMemoryWaybillRepository.instance.reset);
    addTearDown(DriverNotificationFeed.instance.reset);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MoveraApp(
        tokenStore: tokens,
        httpClient: server(),
        locationRepository: FixedGps(),
      ),
    );
    await _settle(tester);
  }

  /// [id] enters the right code on the Sign in page that shows.
  Future<void> signIn(WidgetTester tester, String id) async {
    final AuthController auth = DriverRuntimeScope.maybeOf(
      tester.element(find.byType(DriverSignIn)),
    )!.auth!;
    driver = id;
    await tester.runAsync(
      () => auth.verify(
        challenge: OtpChallenge(
          phone: '+46700000000',
          sessionId: 'otp-1',
          expiresAt: DateTime.now().add(const Duration(days: 1)),
          retryAfter: Duration.zero,
        ),
        code: '1234',
      ),
    );
    await _settle(tester);
  }

  /// Everything a sign-in sets up was done for [id].
  void expectSetUpFor(String id) {
    final done = {
      _push: pushSetUps > 0,
      for (final path in [_zones, _config, _content])
        path: reads.contains((path, id)),
    };
    expect(done, {
      _push: true,
      _zones: true,
      _config: true,
      _content: true,
    }, reason: 'after the sign-in of $id: $reads');
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 90));
    LiveDriverServices.instance = null;
  }

  /// Log out on the details page, with a sign-out the server answers only
  /// after [signOutHeld]; the page stops waiting and Sign in shows.
  Future<void> slowLogOut(WidgetTester tester) async {
    await boot(tester, _Store(), 'drv_A');
    // No page of the app opens the old details page today; opened here.
    final page = tester.element(find.byType(Navigator).first);
    final account = DriverRuntimeScope.maybeOf(page)!.account!;
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushAndRemoveUntil(
            MaterialPageRoute<void>(
              builder: (_) =>
                  driverDetailsScreen(account: account, onDone: (_) {}),
            ),
            (_) => false,
          ),
    );
    await _settle(tester);
    expect(find.byType(DriverDetailsScreen), findsOneWidget);
    expect(reads, contains((_zones, 'drv_A')));
    signOutHeld = Completer<void>();
    final logOut = find.byKey(const ValueKey('details-log-out'));
    await tester.ensureVisible(logOut);
    await _settle(tester);
    await tester.tap(logOut);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('details-sign-out')));
    await tester.pump(const Duration(seconds: 9));
    await _settle(tester);
    expect(signOuts, 1);
    expect(find.byType(DriverSignIn), findsOneWidget);
    expect(await tester.runAsync(tokens.readAccess), _jwt('drv_A'));
    reads.clear();
    pushSetUps = 0;
  }

  for (final (who, id) in [
    ('another driver', 'drv_C'),
    ('the same driver', 'drv_A'),
  ]) {
    testWidgets('a slow Log out, and $who signs in before it ends: the new '
        'sign-in is set up', (tester) async {
      await slowLogOut(tester);
      await signIn(tester, id);
      signOutHeld!.complete();
      await _settle(tester);
      expect(await tester.runAsync(tokens.readAccess), _jwt(id));
      expectSetUpFor(id);
      await close(tester);
    });
  }

  for (final (order, overtaken) in [
    ('before it ends', true),
    ('after it', false),
  ]) {
    testWidgets('a slow Log out, and another driver signs in $order: the '
        'last driver\'s TODAY total and paid-in-app trips are gone', (
      tester,
    ) async {
      await slowLogOut(tester);
      addTearDown(TodayEarnings.reset);
      addTearDown(PaidInApp.reset);
      await tester.runAsync(TodayEarnings.refresh);
      PaidInApp.note('trip-A', {
        'paymentMethod': 'card',
        'appPaymentMethod': 'klarna',
      });
      expect(PaidInApp.of('trip-A'), isNotNull);
      expect(TodayEarnings.label.value, isNotNull);
      if (!overtaken) {
        signOutHeld!.complete();
        await _settle(tester);
      }
      await signIn(tester, 'drv_C');
      if (overtaken) {
        signOutHeld!.complete();
        await _settle(tester);
      }
      expect([TodayEarnings.label.value, PaidInApp.of('trip-A')], [null, null]);
      await close(tester);
    });
  }

  for (final (who, id) in [
    ('another driver', 'drv_C'),
    ('the same driver', 'drv_A'),
  ]) {
    testWidgets('$who signed in over a slow Log out: its late end leaves the '
        'new session\'s set-up alone', (tester) async {
      await slowLogOut(tester);
      closedStreams.clear();
      addTearDown(TodayEarnings.reset);
      addTearDown(PaidInApp.reset);
      await signIn(tester, id);
      expect(closedStreams, ['drv_A']);
      // What he has and keeps from now on.
      await tester.runAsync(TodayEarnings.refresh);
      PaidInApp.note('trip-new', {
        'paymentMethod': 'card',
        'appPaymentMethod': 'klarna',
      });
      final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
      await tester.runAsync(
        () => prefs.setString(PrefsTripHistoryRepository.key, 'his'),
      );
      reads.clear();
      pushSetUps = 0;

      signOutHeld!.complete();
      await _settle(tester);
      expect(closedStreams, ['drv_A'], reason: 'his own stream stays open');
      expect(
        [TodayEarnings.label.value, PaidInApp.of('trip-new')],
        ['418,00 kr', 'klarna'],
      );
      expect(prefs.getString(PrefsTripHistoryRepository.key), 'his');
      expect(prefs.getString(localDataOwnerKey), id);
      expect(await tester.runAsync(tokens.readAccess), _jwt(id));
      expect([pushSetUps, ...reads], [0], reason: 'set up once');
      await close(tester);
    });
  }

  testWidgets('the same driver signs in over his slow Log out: what the phone '
      'kept for him stays', (tester) async {
    await slowLogOut(tester);
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    await tester.runAsync(
      () => prefs.setString(PrefsTripHistoryRepository.key, 'his'),
    );
    await signIn(tester, 'drv_A');
    signOutHeld!.complete();
    await _settle(tester);
    expect(prefs.getString(PrefsTripHistoryRepository.key), 'his');
    await close(tester);
  });

  testWidgets('a Log out that ended before the sign-in (as always): the new '
      'sign-in is set up', (tester) async {
    await slowLogOut(tester);
    signOutHeld!.complete();
    await _settle(tester);
    expect(await tester.runAsync(tokens.readAccess), isNull);
    await signIn(tester, 'drv_C');
    expectSetUpFor('drv_C');
    await close(tester);
  });

  for (final (moment, slow, ended) in [
    (
      'done before the code is in',
      'flutter.${PrefsTripHistoryRepository.key}',
      true,
    ),
    ('still at its last step', 'flutter.$localDataOwnerKey', false),
  ]) {
    testWidgets('a start whose clean-up takes too long, Sign in shows, the '
        'clean-up is $moment: the new sign-in is set up', (tester) async {
      final store = _Store()..slow = slow;
      await store.setValue('String', 'flutter.$localDataOwnerKey', 'drv_A');
      await store.setValue(
        'String',
        'flutter.${PrefsTripHistoryRepository.key}',
        '{"schemaVersion":1,"rows":[]}',
      );
      await boot(tester, store, 'drv_B');
      await tester.pump(const Duration(seconds: 11));
      await _settle(tester);
      expect(find.byType(DriverSignIn), findsOneWidget);
      if (ended) {
        store.release.complete();
        await _settle(tester);
      }
      addTearDown(TodayEarnings.reset);
      await tester.runAsync(TodayEarnings.refresh);
      expect(TodayEarnings.label.value, isNotNull);
      reads.clear();
      pushSetUps = 0;
      await signIn(tester, 'drv_C');
      expect(TodayEarnings.label.value, isNull, reason: 'not his total');
      expect(await tester.runAsync(tokens.readAccess), _jwt('drv_C'));
      expectSetUpFor('drv_C');
      if (!ended) store.release.complete();
      await close(tester);
    });
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }
}
