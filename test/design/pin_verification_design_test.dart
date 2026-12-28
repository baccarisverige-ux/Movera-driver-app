import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/presentation/driver/pin%20verification/pin_verification.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design_pages_harness.dart';

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// PIN verification in the new design (approved picture wpl1): on live the
/// zone's sentence; in the demo the same three choices and Close.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the picture (393 x 852, en, the live build)', (t) async {
    final tokens = MemoryTokenStore();
    final client = MockClient((_) async => http.Response('{}', 404));
    final origin = Uri.parse('https://api.test.movera.se');
    final live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
    addTearDown(() async {
      LiveDriverServices.instance = null;
      await live.dispose();
    });
    final key = await pumpDesignPage(t, const PinVerification());
    expect(find.byKey(const ValueKey('live-soon-notice')), findsOneWidget);
    expect(find.byType(MoveraCheckRow), findsNothing);
    await designShot(t, key, 'wpl1-built');
  });

  testWidgets('demo: a tap chooses; Close preview closes and says why', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PinVerification(),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final rows = find.byType(MoveraCheckRow);
    expect(rows, findsNWidgets(3));
    expect(t.widget<MoveraCheckRow>(rows.at(2)).selected, isTrue);
    await t.tap(rows.first);
    await t.pump();
    expect(t.widget<MoveraCheckRow>(rows.first).selected, isTrue);
    expect(t.widget<MoveraCheckRow>(rows.at(2)).selected, isFalse);
    await t.tap(find.byType(MoveraButton));
    await t.pumpAndSettle();
    expect(find.byType(PinVerification), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
