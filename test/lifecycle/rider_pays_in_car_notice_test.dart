// Owner decision 122 (contract v0.18.252 cardPayments.renewalRefused
// .driverNotice): a booked ride paid by card moves to pay in the car. The
// driver who holds it gets one notice, kind driver_trip_update with
// data.moment rider_pays_in_car and data.amount: it is news about his money,
// not a cancelled trip, and a tap opens the ride he holds.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/ride/open_trip_screens.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _json({
  Object? data = const {
    'tripId': 'trp_1',
    'moment': 'rider_pays_in_car',
    'amount': {'amountMinor': 24900, 'currency': 'SEK'},
  },
  String title = 'The rider pays in the car',
  String body = 'Take 249,00 kr at the end of the ride.',
}) => {
  'notificationId': 'ntf_1',
  'audience': 'driver',
  'kind': 'driver_trip_update',
  'group': 'trips',
  'title': title,
  'body': body,
  'at': '2026-12-23T10:00:00Z',
  'read': false,
  'tripId': 'trp_1',
  'deepLink': 'movera-driver://trips/trp_1',
  'data': ?data,
};

NoticeTileData _tile(Map<String, dynamic> json) =>
    NoticeTileData.server(ServerNotification.fromJson(json));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    DriverAppTexts.reset();
    OpenTripScreens.reset();
    ScheduledRideStore.reset();
  });

  test('it is not a warning: the money mark, the server\'s words', () {
    expect(ServerNotification.fromJson(_json()).isTripWarning, isFalse);
    final tile = _tile(_json());
    expect(tile.mark, const NoticeMark.icon(AppAssets.solarWadOfMoney));
    expect(tile.title, 'The rider pays in the car');
    expect(tile.body, 'Take 249,00 kr at the end of the ride.');
  });

  test('every other moment, an unknown one, or none: as before', () {
    for (final data in [
      null,
      'x',
      const <String, Object?>{},
      const {'moment': 'rider_cancelled'},
      const {'moment': 'something_new'},
      const {'moment': 3},
    ]) {
      final json = _json(data: data);
      expect(
        ServerNotification.fromJson(json).isTripWarning,
        isTrue,
        reason: '$data',
      );
      expect(
        _tile(json).mark,
        const NoticeMark.icon(AppAssets.solarDangerTriangle),
      );
    }
  });

  for (final language in const ['en', 'sv', 'fr']) {
    test('$language: without the server\'s words, the contract\'s own', () {
      DriverAppTexts.language = language;
      final contract =
          jsonDecode(File('contracts/contract.json').readAsStringSync()) as Map;
      final words =
          contract['cardPayments']['renewalRefused']['texts']['driver_rider_pays_in_car']
              as Map;
      final tile = _tile(_json(title: '', body: ''));
      expect(tile.title, words['title'][language]);
      expect(
        tile.body,
        (words['body'][language] as String).replaceFirst(
          '{amount}',
          '249,00 kr',
        ),
      );
      // No amount: the title alone, never a made-up number.
      final bare = _tile(
        _json(data: const {'moment': 'rider_pays_in_car'}, title: '', body: ''),
      );
      expect(bare.title, words['title'][language]);
      expect(bare.body, isEmpty);
    });
  }

  Future<void> openBell(WidgetTester tester) async {
    final api = ApiClient(
      client: MockClient(
        (request) async => http.Response(
          jsonEncode(
            request.url.path == '/api/v1/notifications'
                ? {
                    'items': [_json()],
                  }
                : {'items': <Object>[]},
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ServerNotificationsScreen(
          account: DriverAccountSession(
            repository: DriverAccountRepository(api),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notification-ntf_1')));
    await tester.pumpAndSettle();
  }

  testWidgets('a tap opens Booked rides, where he holds the ride', (
    tester,
  ) async {
    await openBell(tester);
    expect(find.byType(ScheduledRidesScreen), findsOneWidget);
  });

  testWidgets('the ride is already his trip: its screen comes to the front', (
    tester,
  ) async {
    var front = 0;
    OpenTripScreens.add('trp_1', () => front++);
    await openBell(tester);
    expect(front, 1);
    expect(find.byType(ScheduledRidesScreen), findsNothing);
  });
}
