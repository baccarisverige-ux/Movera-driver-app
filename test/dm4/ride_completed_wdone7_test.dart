import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/widgets/movera_page.dart';

/// RIDE COMPLETED, approved 11:58 UTC 24 Dec (wdone7.png, done7.cjs): the
/// menu pages' shared parts, title only (no back, no X), Call rider and Done
/// fixed. Money: ONLY Trip total (what the rider pays); no 'Your share', no
/// 'Movera's fee'. Cash collected only when paid in cash. A fact the app does
/// not have = no row, never a dash or a guess. The black 'Trip completed'
/// island goes.
WaybillRecord _record({
  bool cash = true,
  String? riderFare = '244,00 kr',
  String vehicle = 'Volvo XC60',
  String plate = 'ABC 123',
}) => WaybillRecord(
  tripId: 'trip-0000257077000',
  statusLabel: WaybillRecord.completed,
  issuedAt: DateTime(2026, 12, 24, 8, 34),
  fare: '195,20 kr',
  service: 'Comfort',
  riderName: 'Anna',
  pickup: 'Klockarvägen 37, Södertälje',
  dropoff: 'Centralvägen 4, Salem',
  source: WaybillRecord.assignedByMoveraSource,
  driverName: 'Ali',
  vehicle: vehicle,
  licensePlate: plate,
  passengerCapacity: 4,
  riderFare: riderFare,
  paidByCash: cash,
  paymentMethod: cash ? 'cash' : 'card',
  commission: '48,80 kr',
  moveraKeepsNow: '48,80 kr',
);

Future<List<String>> _pump(
  WidgetTester tester,
  WaybillRecord record, {
  String? receiptNumber = 'SE-2026-1042',
  // What he took on the collect page: 50 kr came from the rider's wallet.
  String? cashCollected = '194,00 kr',
  Future<TripDetailsResult> Function(String tripId)? loadDetails,
}) async {
  // Each call opens a new page (as the trip screen pushes it).
  await tester.pumpWidget(const SizedBox());
  InMemoryWaybillRepository.instance
    ..reset()
    ..beginCurrent(record)
    ..completeCurrent()
    // completeCurrent stamps the end time; the test holds it at 08:34.
    ..updateLast(record);
  final session = DriverSessionController(initialOnline: true);
  addTearDown(session.dispose);
  session.beginTrip(record.tripId);
  tester.view.physicalSize = const Size(402, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final helped = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      home: DriverRideCompleted(
        tripId: record.tripId,
        sessionController: session,
        waybillRepository: InMemoryWaybillRepository.instance,
        paidByCash: record.paidByCash,
        paymentMethod: record.paymentMethod,
        receiptNumber: receiptNumber,
        cashCollected: cashCollected,
        onHelp: (_, tripId) async => helped.add(tripId),
        loadDetails: loadDetails ?? (_) async => const TripDetailsUseLegacy(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return helped;
}

Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(MoveraRow));

/// The row's value: at the end of the row, or under its words where a word
/// of the title would not fit beside it.
String? _value(WidgetTester tester, String title) {
  final row = tester.widget<MoveraRow>(_row(title));
  if (row.value != null) return row.value;
  final under = find.descendant(
    of: _row(title),
    matching: find.byKey(const ValueKey('ride-completed-value-under')),
  );
  return under.evaluate().isEmpty ? null : tester.widget<Text>(under).data;
}

void main() {
  tearDown(() {
    DriverAppTexts.language = 'en';
    InMemoryWaybillRepository.instance.reset();
  });

  testWidgets('the shared page: title only, no back, no X, no island', (
    tester,
  ) async {
    await _pump(tester, _record());
    final page = tester.widget<MoveraPage>(find.byType(MoveraPage));
    expect(page.title, 'Ride completed');
    expect(page.backButton, isFalse);
    expect(page.closeButton, isFalse);
    expect(find.byKey(const ValueKey('movera-page-close')), findsNothing);
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.text('Trip completed'), findsNothing);
    expect(find.byKey(const ValueKey('ride-completed-check')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('money: only Trip total, what the rider pays', (tester) async {
    await _pump(tester, _record());
    expect(find.text('Trip total'), findsOneWidget);
    final total = tester.widget<Text>(
      find.byKey(const ValueKey('ride-completed-total')),
    );
    expect(total.data, '244,00 kr');
    expect(find.text('Your share'), findsNothing);
    expect(find.text("Movera's fee"), findsNothing);
    expect(find.byKey(const ValueKey('ride-completed-fare')), findsNothing);
    expect(
      find.byKey(const ValueKey('ride-completed-commission')),
      findsNothing,
    );
    expect(find.textContaining('195,20'), findsNothing);
    expect(find.textContaining('48,80'), findsNothing);
  });

  testWidgets('the rows of the picture, with the record\'s own facts', (
    tester,
  ) async {
    final helped = await _pump(tester, _record());
    expect(find.text('Anna · 08:34'), findsOneWidget);
    expect(_value(tester, 'Klockarvägen 37'), 'Södertälje');
    expect(_value(tester, 'Centralvägen 4'), 'Salem');
    expect(_value(tester, 'Passenger'), 'Anna');
    expect(_value(tester, 'Payment'), 'Cash');
    expect(_value(tester, 'Cash collected'), '194,00 kr');
    expect(_value(tester, 'Ride type'), 'Comfort');
    expect(_value(tester, 'Vehicle'), 'Volvo XC60');
    expect(_value(tester, 'License plate'), 'ABC 123');
    expect(_value(tester, 'Waybill'), 'Open');
    expect(_value(tester, 'Receipt number'), 'SE-2026-1042');
    expect(_value(tester, 'Trip ID'), '…257077000');
    expect(find.text('Assigned by Movera'), findsOneWidget);
    expect(find.text('Rate Anna'), findsOneWidget);

    await tester.tap(find.text('Get help with the trip'));
    await tester.pumpAndSettle();
    expect(helped, ['trip-0000257077000']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a fact the app does not have: no row, never a dash', (
    tester,
  ) async {
    await _pump(
      tester,
      _record(
        cash: false,
        vehicle: WaybillRecord.vehicleUnavailable,
        plate: WaybillRecord.plateUnavailable,
      ),
      receiptNumber: null,
    );
    expect(find.text('Cash collected'), findsNothing);
    expect(find.text('Vehicle'), findsNothing);
    expect(find.text('License plate'), findsNothing);
    expect(find.text('Receipt number'), findsNothing);
    expect(find.text('—'), findsNothing);
    // Card: today's 'collect nothing' line stays.
    expect(
      find.byKey(const ValueKey('ride-completed-paid-by-card')),
      findsOneWidget,
    );
  });

  testWidgets('Call rider and Done stay at the bottom; Done is blue', (
    tester,
  ) async {
    await _pump(tester, _record());
    final done = find.byKey(const ValueKey('ride-completed-done'));
    expect(
      find.ancestor(of: done, matching: find.byType(MoveraBottomBar)),
      findsOneWidget,
    );
    final button = tester.widget(done);
    expect(button, isA<MoveraButton>());
    expect((button as MoveraButton).kind, MoveraButtonKind.blue);
  });

  group('order 12:39: Date, Ended at, Minutes, Distance from the server', () {
    const titles = ['Date', 'Ended at', 'Minutes', 'Distance'];
    DriverTripDetails details({int? seconds, int? meters, String? ended}) =>
        DriverTripDetails.tryParse({
          'tripId': 'trip-0000257077000',
          'status': 'completed',
          'createdAt': '2026-12-24T07:10:00Z',
          'pickedUp': true,
          'endedAt': ended,
          'durationSeconds': seconds,
          'distanceMeters': meters,
          'summary': {
            'earnings': {'amountMinor': 19520, 'currency': 'SEK'},
          },
          'pickup': {'address': 'Klockarvägen 37'},
          'dropoff': {'address': 'Centralvägen 4'},
          'paymentMethod': 'cash',
        })!;

    testWidgets('while the details load the page stands without the rows', (
      tester,
    ) async {
      final wait = Completer<TripDetailsResult>();
      final asked = <String>[];
      await _pump(
        tester,
        _record(),
        loadDetails: (id) {
          asked.add(id);
          return wait.future;
        },
      );
      expect(asked, ['trip-0000257077000']);
      for (final t in titles) {
        expect(find.text(t), findsNothing, reason: t);
      }
      expect(find.text('Passenger'), findsOneWidget);
    });

    testWidgets('an older server or no answer: no rows, never the record\'s '
        'own time or a guess', (tester) async {
      for (final result in const <TripDetailsResult>[
        TripDetailsUseLegacy(),
        TripDetailsFailed(),
      ]) {
        await _pump(tester, _record(), loadDetails: (_) async => result);
        for (final t in titles) {
          expect(find.text(t), findsNothing, reason: '$result $t');
        }
        expect(find.text('—'), findsNothing);
      }
    });

    testWidgets('the server\'s values; a value it does not send = no row', (
      tester,
    ) async {
      await _pump(
        tester,
        _record(),
        loadDetails: (_) async => TripDetailsLoaded(
          details(ended: '2026-12-24T07:34:00Z', seconds: 960),
        ),
      );
      final ended = DateTime.parse('2026-12-24T07:34:00Z').toLocal();
      expect(_value(tester, 'Date'), DriverDates.dayMonthYear(ended));
      expect(_value(tester, 'Ended at'), DriverDates.time(ended));
      expect(_value(tester, 'Minutes'), '16 min');
      expect(find.text('Distance'), findsNothing);

      await _pump(
        tester,
        _record(),
        loadDetails: (_) async => TripDetailsLoaded(details(meters: 9400)),
      );
      expect(find.text('Date'), findsNothing);
      expect(find.text('Ended at'), findsNothing);
      expect(find.text('Minutes'), findsNothing);
      expect(_value(tester, 'Distance'), '9.4 km');
    });

    testWidgets('Swedish and French titles', (tester) async {
      final loaded = TripDetailsLoaded(
        details(ended: '2026-12-24T07:34:00Z', seconds: 960, meters: 9400),
      );
      DriverAppTexts.language = 'sv';
      await _pump(tester, _record(), loadDetails: (_) async => loaded);
      for (final t in ['Datum', 'Avslutad', 'Minuter', 'Sträcka']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(_value(tester, 'Sträcka'), '9,4 km');
      DriverAppTexts.language = 'fr';
      await _pump(tester, _record(), loadDetails: (_) async => loaded);
      for (final t in ['Date', 'Terminée à', 'Minutes', 'Distance']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
    });
  });
}
