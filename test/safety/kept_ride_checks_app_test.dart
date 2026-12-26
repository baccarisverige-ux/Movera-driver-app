// The live app sends the kept Ride check reports when it starts, and drops
// them at the driver's own Sign out and when the server ends the session.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:movera/core/safety/kept_ride_checks.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audit/phase5/live_fixture.dart';

const _store = KeptRideCheckStore();

String _jwt(String driverId) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'sub': driverId})}.sig';
}

void main() {
  late List<String?> keys;
  late bool rideCheckUp;
  late int otherStatus;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> keep(String checkId) => _store.save(
    KeptRideCheck(
      key: 'ride-check-key-of-$checkId',
      tripId: 'trp_1',
      driverId: 'drv_A',
      body: {
        'checkId': checkId,
        'trigger': 'long_stop',
        'at': DateTime.now().toUtc().toIso8601String(),
        'answer': 'need_help',
      },
    ),
  );

  Future<void> boot(WidgetTester tester) async {
    KeptRideChecks.freshForTesting();
    final tokens = MemoryTokenStore();
    await tokens.save(access: _jwt('drv_A'), refresh: 'refresh-A');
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
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MoveraApp(
        tokenStore: tokens,
        httpClient: MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/ride-check')) {
            keys.add(request.headers['Idempotency-Key']);
            if (!rideCheckUp) throw http.ClientException('offline');
            return http.Response('{"checkId":"rc_1","tripId":"trp_1"}', 200);
          }
          if (path.endsWith('/auth/sign-out')) return http.Response('{}', 200);
          return http.Response('{"code":"x","message":"x"}', otherStatus);
        }),
        locationRepository: FixedGps(),
      ),
    );
    await settle(tester);
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({localDataOwnerKey: 'drv_A'});
    keys = [];
    rideCheckUp = true;
    otherStatus = 503;
  });

  testWidgets('sends a kept report when it starts', (tester) async {
    await keep('rc_1');
    await boot(tester);
    expect(keys, ['ride-check-key-of-rc_1']);
    expect(await _store.read(), isEmpty);
    await stop(tester);
  });

  testWidgets('drops it at the driver\'s own Sign out', (tester) async {
    await keep('rc_1');
    rideCheckUp = false;
    await boot(tester);
    expect(keys, hasLength(1));
    expect(await _store.read(), hasLength(1));
    final auth = DriverRuntimeScope.maybeOf(
      tester.element(find.byType(Navigator).first),
    )!.auth!;
    unawaited(auth.signOut());
    await settle(tester);
    expect(await _store.read(), isEmpty);
    await stop(tester);
    expect(keys, hasLength(1), reason: 'never sent after the sign-out');
  });

  testWidgets('drops it when the server ends the session', (tester) async {
    await keep('rc_1');
    rideCheckUp = false;
    otherStatus = 401;
    await boot(tester);
    expect(await _store.read(), isEmpty);
    await stop(tester);
  });
}
