import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';
import 'package:movera/presentation/driver/ride%20history/ride_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contract v0.18.223 `cardPayments.driverApp`: "the driver sees 'Paid by
/// card – collect nothing' … on … the ride list". The REAL flow: History
/// reads the driver's trips from the server (`GET /driver/trips`, through
/// LiveTripHistory), lists them, and the driver opens a ride.
///
/// Fails before: the ride list row and the ride detail of a card / Apple
/// Pay / Google Pay ride never said "Paid by card – collect nothing" (the
/// row only appended the method name), so the driver could not tell from
/// History that nothing was to be collected.
Map<String, dynamic> _item(String id, String method, String endedAt) => {
  'tripId': id,
  'status': 'completed',
  'categoryId': 'standard',
  'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'Sergels torg $id'},
  'dropoff': {'lat': 59.31, 'lng': 18.07, 'address': 'Medborgarplatsen'},
  'paymentMethod': method,
  'rider': {'firstName': 'Anna'},
  'createdAt': endedAt,
  'endedAt': endedAt,
  'distanceMeters': 6800,
  'earned': {'amountMinor': 21000, 'currency': 'SEK'},
  if (method == 'cash')
    'cashCollected': {'amountMinor': 27000, 'currency': 'SEK'},
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
    Money.zoneCurrency = 'SEK';
  });
  tearDown(DriverAppTexts.reset);

  for (final (wire, name) in [
    ('card', 'Card'),
    ('apple_pay', 'Apple Pay'),
    ('google_pay', 'Google Pay'),
  ]) {
    testWidgets('real flow: History from the server says "Paid by card – '
        'collect nothing" on the $wire ride\'s row and detail (and names '
        '$name); the cash ride says nothing of the kind', (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = DateTime.now().toUtc();
      final api = ApiClient(
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'items': [
                _item('card-ride', wire, now.toIso8601String()),
                _item(
                  'cash-ride',
                  'cash',
                  now.subtract(const Duration(hours: 1)).toIso8601String(),
                ),
              ],
              'nextCursor': null,
            }),
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      );
      final server = LiveTripHistory(api: api);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => MaterialApp(
            home: DriverRideHistory(
              loadHistory: () async => const <TripHistoryRecord>[],
              loadServerPage:
                  ({String? cursor, DateTime? from, DateTime? to}) =>
                      server.page(cursor: cursor, from: from, to: to),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. The ride list rows.
      final cardRow = find.byKey(const ValueKey<String>('card-ride'));
      final cashRow = find.byKey(const ValueKey<String>('cash-ride'));
      expect(cardRow, findsWidgets);
      expect(cashRow, findsWidgets);
      expect(
        find.descendant(
          of: cardRow.first,
          matching: find.text(tr.paidByCardCollectNothing),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cardRow.first,
          matching: find.textContaining('· $name'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: cashRow.first,
          matching: find.text(tr.paidByCardCollectNothing),
        ),
        findsNothing,
      );

      // 2. The ride detail of the card ride.
      await tester.tap(
        find.descendant(
          of: cardRow.first,
          matching: find.text(tr.paidByCardCollectNothing),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DriverRideHistoryDetail), findsOneWidget);
      final detail = find.byType(DriverRideHistoryDetail);
      expect(
        find.descendant(
          of: detail,
          matching: find.byKey(
            const ValueKey<String>('history-detail-paid-by-card'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: detail,
          matching: find.text(tr.paidByCardCollectNothing),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: detail, matching: find.text(name)),
        findsWidgets,
      );
      expect(
        find.descendant(of: detail, matching: find.text(tr.cashCollected)),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
