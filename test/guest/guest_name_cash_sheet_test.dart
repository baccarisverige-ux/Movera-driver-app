import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';

/// Owner decision 2026-12-06 (guest booking, v0.18.205): on a guest ride
/// the cash collect sheet names the guest ("Collect from Ali"); an
/// ordinary ride names the rider as before.
void main() {
  setUp(() => DriverAppTexts.language = 'en');

  test('the three cash sheet calls pass the passenger name', () {
    String src(String f) =>
        File('lib/presentation/driver/accept ride/$f').readAsStringSync();
    final calls = RegExp(
      r'showCashCollectSheet\([^;]*?riderName: (\w+),',
      dotAll: true,
    );
    for (final file in [
      'accept_ride_trip_outcome.dart',
      'accept_ride_trip.dart',
      'accept_ride_trip_next.dart',
    ]) {
      final names = calls.allMatches(src(file)).map((m) => m[1]).toList();
      expect(names, isNotEmpty, reason: file);
      expect(names, everyElement('_passengerName'), reason: file);
    }
  });

  Future<void> sheet(WidgetTester tester, String name) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          home: Scaffold(
            body: CashCollectSheet(
              fare: '128,40 kr',
              cash: '150,00 kr',
              riderName: name,
              category: 'Movera',
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('guest ride: the sheet names the guest', (tester) async {
    await sheet(tester, 'Ali Omar');
    expect(find.textContaining('Ali'), findsWidgets);
    expect(find.textContaining('Maria'), findsNothing);
  });

  testWidgets('ordinary ride: the sheet names the rider', (tester) async {
    await sheet(tester, 'Maria');
    expect(find.textContaining('Maria'), findsWidgets);
  });
}
