import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/ride history/ride_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contract `driverOnlineTime` (0.18.309): Earnings & history says how long
/// the driver was online in the chosen time, as the server counted it; a dash
/// when the server does not know it.
EarningsTotals _report(Object? online) => EarningsTotals.of({
  'currency': 'SEK',
  'periods': <Object>[],
  if (online != null) 'onlineSeconds': online,
});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<String?> line(WidgetTester tester, Object? online) async {
    Money.zoneCurrency = 'SEK';
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: DriverRideHistory(
          loadTotals: ({required from, to}) async => _report(online),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester
        .widget<Text>(find.byKey(const ValueKey('history-online-line')))
        .data;
  }

  for (final (seconds, words) in const [
    (18779, 'Online 5 h 12 min'), // 5 h 12 min 59 s: never rounded up.
    (7200, 'Online 2 h'),
    (0, 'Online 0 h'),
  ]) {
    testWidgets('$seconds seconds online: "$words"', (tester) async {
      expect(await line(tester, seconds), startsWith(words));
    });
  }

  for (final unknown in <Object?>[null, -5, '18779', 12.5]) {
    testWidgets('the server says $unknown: a dash, never a made-up number', (
      tester,
    ) async {
      expect(await line(tester, unknown), startsWith('Online —'));
    });
  }
}
