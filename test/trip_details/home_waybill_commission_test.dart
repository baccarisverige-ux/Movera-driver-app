import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_trip_money.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/presentation/driver/waybill/waybill_sheet.dart';

/// v0.18.226 P1c step 2c (owner 2026-12-16, via the orchestrator: one Movera
/// fee everywhere): the home waybill's "Movera-provision" and Ride completed's
/// "Moveras provision" show TripProjection.moveraCommission (Movera's real
/// commission, never negative), and today's moveraKeepsNow on an older server
/// that does not send it. Bonus example: fare 100, trip earnings 80, bonus 40
/// → 20,00 (today −20,00 on the sheet, +20,00 on Ride completed).
/// Screenshots (Swedish, 390x844 @3x) only with
/// `--dart-define=COMMISSION_SHOTS=dir --update-goldens`.
const _shots = String.fromEnvironment('COMMISSION_SHOTS');

Map<String, dynamic> _m(int minor) => {'amountMinor': minor, 'currency': 'SEK'};

Map<String, dynamic> _bonusProjection({bool newServer = true}) => {
  'fare': _m(10000),
  'driverEarnings': _m(8000),
  'driverBonus': _m(4000),
  'driverTotal': _m(12000),
  'commission': _m(-2000),
  'moveraKeepsNow': _m(-2000),
  'moveraCommission': ?(newServer ? _m(2000) : null),
};

WaybillRecord _record(LiveTripMoney money) => WaybillRecord(
  tripId: 'trp_2c',
  statusLabel: WaybillRecord.completed,
  issuedAt: DateTime(2026, 12, 16, 12),
  fare: money.driverPay!.formatted,
  service: 'Comfort',
  riderName: 'Ida',
  pickup: 'A',
  dropoff: 'B',
  source: WaybillRecord.moveraRadarSource,
  driverName: 'Sara',
  vehicle: 'Volvo',
  licensePlate: 'ABC 123',
  passengerCapacity: 4,
  paidByCash: true,
  riderFare: money.riderFare.formatted,
  // As _withMoney's withServerLines: the server's bonus line.
  driverBonus: WaybillRecord.bonusLabel(money.driverBonus),
  // As accept_ride_trip.dart _withMoney writes them.
  moveraKeepsNow: money.moveraKeepsNow?.formatted,
  moveraCommission: money.moveraCommission?.formatted,
);

String _row(WidgetTester tester, String label) {
  final row = find
      .ancestor(of: find.text(label), matching: find.byType(Row))
      .first;
  final texts = tester
      .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
      .map((t) => t.data ?? '')
      .toList();
  return texts.last;
}

Future<void> _sheet(WidgetTester tester, WaybillRecord record) async {
  DriverAppTexts.language = 'en';
  tester.view.physicalSize = const Size(400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const ValueKey<String>('open'),
            onPressed: () => showMoveraWaybillSheet(context, record),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey<String>('open')));
  await tester.pumpAndSettle();
}

Future<String> _rideCompletedCommission(
  WidgetTester tester,
  WaybillRecord record,
) async {
  DriverAppTexts.language = 'en';
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = InMemoryWaybillRepository.instance
    ..reset()
    ..beginCurrent(record)
    ..completeCurrent();
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => MaterialApp(
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: DriverRideCompleted(waybillRepository: repo),
      ),
    ),
  );
  await tester.pump();
  // RIDE COMPLETED wdone7 (owner, approved 11:58 UTC 24 Dec): only Trip
  // total on the screen, no fee row and no fee amount; the fee the server
  // sent stays on the record (history, waybill data) as it came.
  expect(
    find.byKey(const ValueKey<String>('ride-completed-commission')),
    findsNothing,
  );
  expect(find.text("Movera's fee"), findsNothing);
  final kept = repo.last!.commissionText!;
  final amount = kept.replaceAll(RegExp(r'^[\u2212+-]'), '');
  for (final shown in [amount, '\u2212$amount', '+$amount']) {
    expect(find.text(shown), findsNothing, reason: shown);
  }
  return kept;
}

void main() {
  tearDown(() => DriverAppTexts.language = 'en');

  test(
    'the live money carries moveraCommission; old server: moveraKeepsNow',
    () {
      final now = LiveTripMoney.tryParse(_bonusProjection())!;
      expect(now.moveraCommission?.minorUnits, 2000);
      expect(_record(now).commissionText, '20,00 kr');
      final old = LiveTripMoney.tryParse(_bonusProjection(newServer: false))!;
      expect(old.moveraCommission, isNull);
      expect(_record(old).commissionText, '\u221220,00 kr');
      expect(_record(old).commissionIsReal, isFalse);
    },
  );

  // Decision 319 (owner 2026-12-23): the waybill has no fee row; its fare
  // is what the rider pays.
  testWidgets('home waybill: no Movera fee on a bonus trip', (tester) async {
    await _sheet(tester, _record(LiveTripMoney.tryParse(_bonusProjection())!));
    expect(find.text("Movera's fee"), findsNothing);
    expect(find.textContaining('20,00 kr'), findsNothing);
    expect(_row(tester, 'Fare'), '100,00 kr');
  });

  testWidgets('home waybill, old server: no moveraKeepsNow either', (
    tester,
  ) async {
    await _sheet(
      tester,
      _record(LiveTripMoney.tryParse(_bonusProjection(newServer: false))!),
    );
    expect(find.text("Movera's fee"), findsNothing);
    expect(_row(tester, 'Fare'), '100,00 kr');
  });

  testWidgets('Ride completed shows no fee; the record keeps the real 20,00 kr '
      '(today +20,00 kr)', (tester) async {
    final shown = await _rideCompletedCommission(
      tester,
      _record(LiveTripMoney.tryParse(_bonusProjection())!),
    );
    expect(shown, '20,00 kr');
  });

  testWidgets('Ride completed shows no fee; a 0,00 commission has no sign', (
    tester,
  ) async {
    final projection = _bonusProjection()..['moveraCommission'] = _m(0);
    final shown = await _rideCompletedCommission(
      tester,
      _record(LiveTripMoney.tryParse(projection)!),
    );
    expect(shown, '0,00 kr');
  });

  group('screenshots for the owner (opt-in)', () {
    setUpAll(() async {
      if (_shots.isEmpty) return;
      final loader = FontLoader('Urbanist');
      for (final w in ['500', '600', '800']) {
        loader.addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/urbanist/Urbanist-$w.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await loader.load();
      final root = Platform.environment['FLUTTER_ROOT'];
      final icons = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (root != null && icons.existsSync()) {
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(ByteData.sublistView(icons.readAsBytesSync())),
            ))
            .load();
      }
    });

    Future<void> app(WidgetTester tester, Widget home) async {
      DriverAppTexts.language = 'sv';
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            theme: ThemeData(fontFamily: 'Urbanist'),
            locale: const Locale('sv'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) =>
                RepaintBoundary(key: const ValueKey('shot'), child: child),
            home: home,
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('Ride completed, bonus trip (sv)', (tester) async {
      if (_shots.isEmpty) return;
      final repo = InMemoryWaybillRepository.instance
        ..reset()
        ..beginCurrent(_record(LiveTripMoney.tryParse(_bonusProjection())!))
        ..completeCurrent();
      await app(tester, DriverRideCompleted(waybillRepository: repo));
      await tester.pump(const Duration(milliseconds: 500));
      await expectLater(
        find.byKey(const ValueKey('shot')),
        matchesGoldenFile('$_shots/p1c-2c-ride-completed-bonus-sv.png'),
      );
    });

    testWidgets('home waybill sheet, bonus trip (sv)', (tester) async {
      if (_shots.isEmpty) return;
      final record = _record(LiveTripMoney.tryParse(_bonusProjection())!);
      await app(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey<String>('open'),
                onPressed: () => showMoveraWaybillSheet(context, record),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey<String>('open')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(const ValueKey('shot')),
        matchesGoldenFile('$_shots/p1c-2c-home-waybill-bonus-sv.png'),
      );
    });
  });

  testWidgets('home waybill: no row for a 0,00 commission', (tester) async {
    final projection = _bonusProjection()..['moveraCommission'] = _m(0);
    await _sheet(tester, _record(LiveTripMoney.tryParse(projection)!));
    expect(find.text("Movera's fee"), findsNothing);
    expect(find.text('0,00 kr'), findsNothing);
  });
}
