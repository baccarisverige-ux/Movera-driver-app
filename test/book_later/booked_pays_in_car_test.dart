// Row L-DRIVER-CARD-PAYS (owner decision 122; contract v0.18.254
// cardPayments.renewalRefused.driverBookedRide): the driver's booked ride
// says "Pay in car" and the amount to take, as the server sends them. Not
// sent (an older server), or another method: the card as before.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';

const _key = ValueKey<String>('scheduled-pay-in-car');

Map<String, dynamic> _row({Object? method, Object? amount}) => {
  'tripId': 'b1',
  'version': 3,
  'scheduledAt': '2030-11-05T09:00:00Z',
  'categoryId': 'economy',
  'rideType': 'normal',
  'pickup': {'address': 'Sergels torg', 'lat': 59.33, 'lng': 18.06},
  'dropoff': {'address': 'Medborgarplatsen', 'lat': 59.31, 'lng': 18.07},
  'stops': 0,
  'distanceMeters': 8000,
  'durationSeconds': 1080,
  'earnings': {'amountMinor': 20000, 'currency': 'SEK'},
  'driverTotal': {'amountMinor': 21000, 'currency': 'SEK'},
  'status': 'accepted',
  'mustBeOnlineAt': '2030-11-05T08:00:00Z',
  'canStartAt': '2030-11-05T08:00:00Z',
  'paymentMethod': ?method,
  'payInCarAmount': ?amount,
};

const _amount = {'amountMinor': 24900, 'currency': 'SEK'};

Future<void> _sync(WidgetTester t, Map<String, dynamic> row) async {
  final live = LiveReservations(
    api: ApiClient(
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'items': [if (request.url.query.contains('accepted')) row],
            'nextCursor': null,
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
  await t.runAsync(() => ScheduledRideStore.syncFromServer(live));
}

/// The accepted rides' list.
Future<void> _open(WidgetTester t, Map<String, dynamic> row) async {
  await _sync(t, row);
  await t.binding.setSurfaceSize(const Size(320, 1400));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(
    MaterialApp(
      home: ScheduledRidesScreen(key: UniqueKey()),
    ),
  );
  await t.pump(const Duration(milliseconds: 400));
  await t.tap(find.textContaining(tr.schedAcceptedTab).first);
  await t.pump(const Duration(milliseconds: 400));
  expect(find.text('Sergels torg'), findsWidgets);
}

List<String> _words(WidgetTester t) => [
  for (final e in find.byType(RichText).evaluate())
    (e.widget as RichText).text.toPlainText(),
];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ScheduledRideStore.reset();
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
  });
  tearDown(() {
    DriverAppTexts.reset();
    ScheduledRideStore.reset();
  });

  final label =
      (jsonDecode(File('contracts/contract.json').readAsStringSync())
              as Map)['finish']['paymentMethods']['texts']['cash']
          as Map;

  for (final language in const ['en', 'sv', 'fr']) {
    testWidgets('$language: the card and its details say the contract\'s '
        'words and the server\'s amount', (t) async {
      DriverAppTexts.language = language;
      await _open(t, _row(method: 'cash', amount: _amount));
      final words = '${label[language]} · 249,00 kr';
      expect(find.byKey(_key), findsOneWidget);
      expect(find.text(words), findsOneWidget);
      await t.tap(find.text('Sergels torg').first);
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text(words), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('not sent, another method, or an amount alone: the card as '
      'before', (t) async {
    await _open(t, _row());
    final before = _words(t);
    for (final row in [
      _row(method: 'card'),
      _row(method: 'card', amount: _amount),
      _row(amount: _amount),
      _row(method: 3, amount: 'x'),
    ]) {
      await _open(t, row);
      expect(find.byKey(_key), findsNothing);
      expect(_words(t), before);
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('no amount that can be read: the words alone, never a number of '
      'the phone\'s own', (t) async {
    await _open(t, _row(method: 'cash', amount: 'x'));
    expect(find.text('Pay in car'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a card ride that moves to pay in the car: the open list says it '
      'after the next read', (t) async {
    await _open(t, _row(method: 'card'));
    expect(find.byKey(_key), findsNothing);
    await _sync(t, _row(method: 'cash', amount: _amount));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Pay in car · 249,00 kr'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
