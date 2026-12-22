import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_money.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_summary.dart';

/// Plan job 21, driver (contract.json#longRide.price.line): the part above
/// the agreed price of a longer ride the rider accepted is one line, fare
/// line code `delay`, on Ride completed (under Trip total, a part of it) and in Trip
/// details. Only when it is above 0. No reasons, no km. Pictures:
/// `--dart-define=LONG_RIDE_SHOTS=dir --update-goldens`.
const _shots = String.fromEnvironment('LONG_RIDE_SHOTS');

/// On Ride completed it stands under the trip total, as a part of it.
const _ofWhich = {
  'en': 'of which longer ride',
  'sv': 'varav längre resa',
  'fr': 'dont trajet plus long',
};
const _words = {
  'en': 'Longer ride',
  'sv': 'Längre resa',
  'fr': 'Trajet plus long',
};

Map<String, dynamic> _money(int minor, [String currency = 'SEK']) => {
  'amountMinor': minor,
  'currency': currency,
};

/// Agreed 300, accepted up to 450, the ride's real price 380.
Map<String, dynamic> _projection(List<Object?> lines) => {
  'fare': _money(38000),
  'driverEarnings': _money(28500),
  'driverTotal': _money(28500),
  'moveraCommission': _money(9500),
  'fareLines': [
    {'code': 'base', 'amount': _money(30000)},
    ...lines,
  ],
};

Map<String, dynamic> _delay(int minor, [String currency = 'SEK']) => {
  'code': 'delay',
  'amount': _money(minor, currency),
};

WaybillRecord _record(Money? longerRide) => WaybillRecord(
  tripId: 'trip-long',
  statusLabel: WaybillRecord.completed,
  issuedAt: DateTime(2026, 12, 22, 14, 5),
  fare: '285,00 kr',
  service: 'Comfort',
  riderName: 'Camille',
  pickup: 'Odengatan 1, Stockholm',
  dropoff: 'Solna centrum, Solna',
  source: WaybillRecord.localDemoSource,
  driverName: 'Ali',
  vehicle: 'Toyota',
  licensePlate: 'ABC 123',
  passengerCapacity: 4,
  riderFare: '380,00 kr',
  moveraCommission: '95,00 kr',
  longerRide: longerRide,
);

Map<String, dynamic> _details(List<Object?> lines) => {
  'tripId': 'trip-long',
  'status': 'completed',
  'kind': 'live',
  'booked': false,
  'categoryId': 'comfort',
  'createdAt': '2026-12-22T11:58:00',
  'pickedUp': true,
  'endedAt': '2026-12-22T12:52:00',
  'pickup': {'address': 'Storgatan, Södertälje'},
  'dropoff': {'address': 'Stationsvägen, Södertälje'},
  'stops': <Object>[],
  'paymentMethod': 'cash',
  'cardNoCollect': false,
  'summary': {
    'currency': 'SEK',
    'earnings': _money(28500),
    'earned': _money(28500),
    'driverTotal': _money(28500),
    'lines': [
      {'code': 'base', 'group': 'base', 'amount': _money(30000)},
      ...lines,
    ],
    'fare': _money(38000),
    // The server's own sum: the longer ride is inside the base group.
    'base': _money(38000),
    'passengerPaid': _money(38000),
    'moveraCommission': _money(9500),
  },
};

Finder _key(String k) => find.byKey(ValueKey<String>(k));

Future<void> _shot(WidgetTester t, String name) async {
  if (_shots.isEmpty) return;
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('$_shots/$name.png'),
  );
}

Future<void> _pump(WidgetTester t, Widget home, {double text = 1}) async {
  t.view.physicalSize = const Size(780, 1688);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Urbanist'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: home,
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _completed(
  WidgetTester t,
  Money? longerRide, {
  double text = 1,
}) async {
  InMemoryWaybillRepository.instance
    ..reset()
    ..beginCurrent(_record(longerRide))
    ..completeCurrent();
  final session = DriverSessionController(initialOnline: true);
  addTearDown(session.dispose);
  session.beginTrip('trip-long');
  await _pump(
    t,
    DriverRideCompleted(
      sessionController: session,
      waybillRepository: InMemoryWaybillRepository.instance,
    ),
    text: text,
  );
}

Future<void> _summary(
  WidgetTester t,
  List<Object?> lines, {
  double text = 1,
}) async {
  final details = DriverTripDetails.tryParse(
    jsonDecode(jsonEncode(_details(lines))),
  )!;
  await _pump(
    t,
    Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: TripDetailsSummaryBlock(details: details),
        ),
      ),
    ),
    text: text,
  );
  await t.tap(_key('trip-details-summary-toggle'));
  await t.pumpAndSettle();
}

const _sek80 = Money(minorUnits: 8000, currency: 'SEK');

void main() {
  setUpAll(() async {
    final loader = FontLoader('Urbanist');
    for (final w in ['500', '600', '800']) {
      final file = File('assets/fonts/urbanist/Urbanist-$w.ttf');
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    await loader.load();
  });
  tearDown(() {
    DriverAppTexts.language = 'en';
    InMemoryWaybillRepository.instance.reset();
  });

  group('the money of the ride', () {
    Money? of(List<Object?> lines) =>
        LiveTripMoney.tryParse(_projection(lines))!.longerRide;

    test('the line of the server, exactly', () {
      expect(of([_delay(8000)])!.formatted, _sek80.formatted);
    });

    test('0, less than 0, none, another currency or a broken line: none', () {
      expect(of([_delay(0)]), isNull);
      expect(of([_delay(-500)]), isNull);
      expect(of(const []), isNull);
      expect(of([_delay(8000, 'EUR')]), isNull);
      expect(
        of([
          'delay',
          null,
          {'code': 'delay'},
        ]),
        isNull,
      );
    });

    test('it is not waiting, and the other numbers stay the server\'s', () {
      final money = LiveTripMoney.tryParse(_projection([_delay(8000)]))!;
      expect(money.waitingFee, isNull);
      expect(money.riderFare.formatted, '380,00 kr');
      expect(money.driverPay!.formatted, '285,00 kr');
      expect(money.cash.formatted, '380,00 kr');
    });
  });

  group('Ride completed', () {
    for (final MapEntry(key: lang, value: words) in _ofWhich.entries) {
      testWidgets('$lang: the line with its amount, under the trip '
          'total, further in', (t) async {
        DriverAppTexts.language = lang;
        await _completed(t, _sek80);
        final row = _key('ride-completed-longer-ride');
        expect(row, findsOneWidget);
        expect(t.widget<Text>(row).data, '80,00 kr');
        expect(find.text(words), findsOneWidget);
        double y(String k) => t.getCenter(_key(k)).dy;
        expect(t.getCenter(row).dy, greaterThan(y('ride-completed-total')));
        expect(t.getCenter(row).dy, lessThan(y('ride-completed-commission')));
        expect(
          t.getTopLeft(find.text(words)).dx,
          greaterThan(t.getTopLeft(find.text(tr.rcTripTotal)).dx),
        );
        expect(t.widget<Text>(_key('ride-completed-total')).data, '380,00 kr');
        await _shot(t, 'ride-completed-$lang');
      });
    }

    testWidgets('no longer ride: the page is as before', (t) async {
      await _completed(t, null);
      expect(_key('ride-completed-longer-ride'), findsNothing);
      expect(find.text(_ofWhich['en']!), findsNothing);
      expect(_key('ride-completed-total'), findsOneWidget);
    });

    testWidgets('large text: nothing overflows', (t) async {
      DriverAppTexts.language = 'fr';
      await _completed(t, _sek80, text: 2);
      expect(find.text(_ofWhich['fr']!), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('Trip details', () {
    Map<String, dynamic> line(int minor) => {..._delay(minor), 'group': 'base'};

    for (final MapEntry(key: lang, value: words) in _words.entries) {
      testWidgets('$lang: the line under the base price it is part of', (
        t,
      ) async {
        DriverAppTexts.language = lang;
        await _summary(t, [line(8000)]);
        final row = _key('trip-details-longer-ride');
        expect(row, findsOneWidget);
        expect(
          find.descendant(of: row, matching: find.text(words)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: row, matching: find.text('80,00 kr')),
          findsOneWidget,
        );
        final base = _key('trip-details-base');
        expect(t.getTopLeft(row).dy, t.getBottomLeft(base).dy);
        // Further in than the base price: a part of it, not added to it.
        double left(Finder f) => t
            .getTopLeft(
              find.descendant(of: f, matching: find.byType(Text)).first,
            )
            .dx;
        expect(left(row), greaterThan(left(base)));
        await _shot(t, 'trip-details-$lang');
      });
    }

    for (final (name, lines) in [
      ('0', [line(0)]),
      ('no line', <Object?>[]),
    ]) {
      testWidgets('$name: as before', (t) async {
        await _summary(t, lines);
        expect(_key('trip-details-longer-ride'), findsNothing);
        expect(_key('trip-details-base'), findsOneWidget);
      });
    }

    testWidgets('an unknown line code changes nothing: the server\'s sums '
        'show', (t) async {
      await _summary(t, [
        {'code': 'new_code', 'group': 'extras', 'amount': _money(500)},
      ]);
      expect(find.textContaining('new_code'), findsNothing);
      expect(
        find.descendant(
          of: _key('trip-details-passenger-paid'),
          matching: find.text('380,00 kr'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('large text: nothing overflows', (t) async {
      DriverAppTexts.language = 'fr';
      await _summary(t, [line(8000)], text: 2);
      expect(t.takeException(), isNull);
    });
  });
}
