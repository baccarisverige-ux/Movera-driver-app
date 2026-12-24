import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/history_detail.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_page.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_waybill.dart';
import 'package:movera/core/waybill/waybill.dart';
import '../../integration_test/headless_map_platform.dart';

/// v0.18.226 P1c (owner 2026-12-16, Rules mockups/receipts-2026-12-16/
/// driver-trip-details-sv-v5-closed / -open / -cancelled; supervisor rulings
/// R1-R11): the driver's Trip details page from GET /driver/trips/{id}/details.
/// Screenshots (390x844 @3x, Swedish) only with
/// `--dart-define=TRIP_DETAILS_SHOTS=dir --update-goldens`.
const _shots = String.fromEnvironment('TRIP_DETAILS_SHOTS');

Map<String, dynamic> _money(int minor, [String currency = 'SEK']) => {
  'amountMinor': minor,
  'currency': currency,
};

/// The trip of the approved pictures (Comfort · 14 december · 12:05).
Map<String, dynamic> _closedJson() => {
  'tripId': 'trp_01M9T4GYHHS0A5PJ',
  'status': 'completed',
  'kind': 'live',
  'booked': false,
  'categoryId': 'comfort',
  'createdAt': '2026-12-14T11:58:00',
  'acceptedAt': '2026-12-14T11:59:00',
  'pickedUp': true,
  'pickedUpAt': '2026-12-14T12:05:00',
  'endedAt': '2026-12-14T12:22:00',
  'durationSeconds': 1020,
  'distanceMeters': 11100,
  'end': {'endedEarly': false},
  'pickup': {'address': 'Storgatan, Södertälje', 'lat': 59.196, 'lng': 17.626},
  'dropoff': {
    'address': 'Stationsvägen, Södertälje',
    'lat': 59.164,
    'lng': 17.648,
  },
  'stops': <Object>[],
  'riderFirstName': 'Ida',
  'paymentMethod': 'cash',
  'cardNoCollect': false,
  'rideCheck': {
    'checkId': 'rck_1',
    'trigger': 'dropped_far',
    'askedAt': '2026-12-14T12:22:00',
    'answerBy': '2026-12-14T12:24:00',
    'answers': {'driver': 'ok'},
  },
  'summary': {
    'currency': 'SEK',
    'earnings': _money(8250),
    'earned': _money(8250),
    'driverTotal': _money(8250),
    'lines': <Object>[],
    'fare': _money(11000),
    'base': _money(9500),
    'extras': _money(1500),
    'passengerPaid': _money(11000),
    'moveraCommission': _money(2750),
    'moveraKeepsNow': _money(2750),
    'cashCollected': _money(11000),
    'owedToMovera': _money(2750),
  },
  'waybill': {
    'issuedAt': '2026-12-14T11:59:00',
    'pickup': {'address': 'Storgatan 12, 151 72 Södertälje'},
    'dropoff': {'address': 'Stationsvägen 3, Södertälje'},
    'stops': <Object>[],
    'driverFirstName': 'Sara',
    'vehicle': {'make': 'Volvo', 'model': 'V60', 'plate': 'ABC 123'},
    'seats': 4,
    'matchedVia': 'radar',
  },
};

/// The approved cancelled picture: rider cancel, fee share 25,00 kr.
Map<String, dynamic> _cancelledJson() => {
  ..._closedJson(),
  'status': 'cancelled_by_rider',
  'pickedUp': false,
  'pickedUpAt': null,
  'acceptedAt': '2026-12-14T12:05:00',
  'endedAt': '2026-12-14T12:09:00',
  'durationSeconds': null,
  'end': null,
  'rideCheck': null,
  'cancellation': {'actor': 'rider', 'reasonCode': 'plans_changed'},
  'summary': {
    'currency': 'SEK',
    'earnings': _money(2500),
    'earned': _money(2500),
    'lines': <Object>[],
    'fare': _money(4000),
    'cancelFee': _money(4000),
    'moveraCommission': _money(1500),
  },
  'waybill': null,
};

DriverTripDetails _details(Map<String, dynamic> json) =>
    DriverTripDetails.tryParse(jsonDecode(jsonEncode(json)))!;

/// The list row the page was opened from: an EXACT address (R9: never shown).
const _record = TripHistoryRecord(
  tripId: 'trp_01M9T4GYHHS0A5PJ',
  riderName: 'Ida',
  whenLabel: '',
  pickup: 'Storgatan 12, 151 72 Södertälje',
  dropoff: 'Stationsvägen 3, Södertälje',
  fare: '82,50 kr',
  category: 'Comfort',
  pickupPoint: GeoPoint(59.19555, 17.62551),
  dropoffPoint: GeoPoint(59.16411, 17.64821),
  status: TripStatus.completed,
);

final _line = TripPath(
  source: TripPathSource.planned,
  pickup: const GeoPoint(59.196, 17.626),
  dropoff: const GeoPoint(59.164, 17.648),
  stops: const [],
  points: const [GeoPoint(59.194, 17.627), GeoPoint(59.166, 17.646)],
);

String? _font;

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  String language = 'sv',
  Size size = const Size(390, 844),
}) async {
  DriverAppTexts.language = language;
  addTearDown(() => DriverAppTexts.language = 'en');
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
  addTearDown(tester.view.reset);
  final original = GoogleMapsFlutterPlatform.instance;
  GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  addTearDown(() => GoogleMapsFlutterPlatform.instance = original);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => MaterialApp(
        theme: ThemeData(fontFamily: _font),
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: RepaintBoundary(key: const ValueKey('shot'), child: page),
      ),
    ),
  );
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

Widget _page(
  Map<String, dynamic> json, {
  DateTime? now,
  Future<void> Function(BuildContext, String)? onHelp,
}) => TripDetailsPage(
  details: _details(json),
  record: _record,
  loadRideChecks: (_) async => const [],
  loadPath: (_) async => _line,
  now: () => now ?? DateTime(2026, 12, 16, 9),
  onHelp: onHelp,
);

Future<void> _shot(WidgetTester tester, String name) async {
  if (_shots.isEmpty) return;
  await expectLater(
    find.byKey(const ValueKey('shot')),
    matchesGoldenFile('$_shots/$name.png'),
  );
  // The whole page, as the approved pictures show it (same width, taller).
  tester.view.physicalSize = const Size(390 * 3, 1180 * 3);
  await tester.pump();
  await expectLater(
    find.byKey(const ValueKey('shot')),
    matchesGoldenFile('$_shots/$name-full.png'),
  );
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  await tester.pump();
}

Finder _key(String k) => find.byKey(ValueKey<String>(k));
String _text(WidgetTester tester, String key) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(
          of: _key(key),
          matching: find.byType(Text),
          matchRoot: true,
        ),
      )
      .map((t) => t.data ?? '')
      .toList();
  return texts.join(' | ');
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_key('trip-details-summary-toggle'));
  await tester.pump();
}

void main() {
  setUpAll(() async {
    // The app's own font (pubspec: Urbanist) for the screenshots.
    final loader = FontLoader('Urbanist');
    for (final w in ['500', '600', '800']) {
      final file = File('assets/fonts/urbanist/Urbanist-$w.ttf');
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
    _font = 'Urbanist';
    // Icons in the screenshots (the test binding has no icon font).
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

  group('completed ride (v5-closed / v5-open)', () {
    testWidgets('header, map band, masked route, collapsed summary, rows', (
      tester,
    ) async {
      await _pump(tester, _page(_closedJson()));
      expect(find.text('Komfort · 14 december · 12:05'), findsOneWidget);
      expect(_text(tester, 'trip-details-amount'), '82,50 kr');
      expect(find.text('Dina intäkter'), findsOneWidget);
      expect(_key('trip-details-status'), findsNothing, reason: 'no chip');
      expect(_text(tester, 'trip-details-band'), contains('17 min'));
      expect(_text(tester, 'trip-details-band'), contains('11,1 km'));
      expect(_text(tester, 'trip-details-route-source'), 'Planerad rutt');
      expect(
        _text(tester, 'trip-details-pickup'),
        'Nära Storgatan, Södertälje | 12:05',
      );
      expect(
        _text(tester, 'trip-details-dropoff'),
        'Nära Stationsvägen, Södertälje | 12:22',
      );
      expect(
        find.text('Exakt adress döljs av integritetsskäl'),
        findsOneWidget,
      );
      expect(_text(tester, 'trip-details-summary-total'), '82,50 kr');
      expect(_key('trip-details-passenger-paid'), findsNothing);
      expect(
        _text(tester, 'trip-details-ride-check'),
        'Resekontroll | 12:22 | Avslutad långt från avlämningen · Svar: Jag är OK',
      );
      expect(find.text('Få hjälp med resan'), findsOneWidget);
      expect(find.text('Hämta körorder'), findsOneWidget);
      expect(find.text('Rese-ID trp_01M9T4GYHHS0A5PJ'), findsOneWidget);
      expect(find.text('Avslutad 2026-12-14 12:22'), findsOneWidget);
      expect(_key('history-call-rider'), findsNothing);
      await _shot(tester, 'driver-trip-details-sv-v5-closed');
    });

    testWidgets('opened Sammanställning: the owner\'s rows (no extra rows)', (
      tester,
    ) async {
      await _pump(tester, _page(_closedJson()));
      await _open(tester);
      expect(
        _text(tester, 'trip-details-passenger-paid'),
        'Resenären betalade · Kontant | 110,00 kr',
      );
      expect(
        _text(tester, 'trip-details-base'),
        'Grundpris · Komfort | 95,00 kr',
      );
      expect(_text(tester, 'trip-details-extras'), 'Tillägg | 15,00 kr');
      expect(
        _text(tester, 'trip-details-movera-fee'),
        'Moveras avgift | −27,50 kr',
      );
      expect(_text(tester, 'trip-details-tip'), 'Dricks | —');
      expect(
        _text(tester, 'trip-details-earnings-row'),
        'Dina intäkter | 82,50 kr',
      );
      // Q5 lines inside: cash received and the balance with Movera.
      expect(
        _text(tester, 'trip-details-cash'),
        'Kontant mottaget | 110,00 kr',
      );
      expect(
        _text(tester, 'trip-details-owed'),
        contains('Du är skyldig Movera'),
      );
      expect(_key('trip-details-owed-note'), findsOneWidget);
      expect(_key('trip-details-card-note'), findsNothing);
      await _shot(tester, 'driver-trip-details-sv-v5-open');
    });

    // L-DRIVER-DETAILS-SUMS (Fable 1, 2026-12-22): a part was not paid in
    // cash (the rider's credit), so the row does not say "Cash". No new row.
    for (final (name, language, more, label) in [
      ('credit', 'en', {'cashCollected': 52900}, 'Passenger paid'),
      ('credit', 'sv', {'cashCollected': 52900}, 'Resenären betalade'),
      ('credit', 'fr', {'cashCollected': 52900}, 'Le passager a payé'),
      ('credit paid all', 'en', {'cashCollected': null}, 'Passenger paid'),
      (
        'credit and a cash tip above it',
        'en',
        {'cashCollected': 59900, 'tip': 7000},
        'Passenger paid',
      ),
      (
        'credit and a refund',
        'en',
        {'cashCollected': 52900, 'passengerPaid': 52900, 'refunded': 6000},
        'Passenger paid',
      ),
      (
        'credit, smaller than an old fee',
        'en',
        {'cashCollected': 56900, 'passengerPaid': 55400, 'debtCollected': 3500},
        'Passenger paid',
      ),
      ('all in cash', 'en', {'cashCollected': 58900}, 'Passenger paid · Cash'),
      (
        'all in cash, an old fee',
        'en',
        {'cashCollected': 58900, 'passengerPaid': 55400, 'debtCollected': 3500},
        'Passenger paid · Cash',
      ),
      (
        'all in cash, a cash tip, then a refund',
        'en',
        {
          'cashCollected': 60900,
          'tip': 2000,
          'passengerPaid': 53900,
          'refunded': 5000,
        },
        'Passenger paid · Cash',
      ),
    ]) {
      testWidgets('cash ride, $name ($language): "$label"', (tester) async {
        final json = _closedJson();
        json['summary'] = {
          ...json['summary'] as Map<String, dynamic>,
          'passengerPaid': _money(58900),
          for (final MapEntry(:key, :value) in more.entries)
            key: value == null ? null : _money(value),
        };
        await _pump(tester, _page(json), language: language);
        await _open(tester);
        expect(
          _text(tester, 'trip-details-passenger-paid').split(' | ').first,
          label,
        );
      });
    }

    testWidgets('a card ride: the card note, no cash rows; the tip once', (
      tester,
    ) async {
      final json = _closedJson()
        ..['paymentMethod'] = 'card'
        ..['cardNoCollect'] = true;
      final summary = Map<String, dynamic>.from(json['summary'] as Map)
        ..remove('cashCollected')
        ..remove('owedToMovera')
        ..['tip'] = _money(2000)
        ..['driverTotal'] = _money(10250)
        ..['earned'] = _money(10250);
      json['summary'] = summary;
      await _pump(tester, _page(json));
      expect(
        _text(tester, 'trip-details-amount'),
        '82,50 kr',
        reason: 'tip excluded',
      );
      await _open(tester);
      expect(_key('trip-details-card-note'), findsOneWidget);
      expect(_key('trip-details-cash'), findsNothing);
      expect(_key('trip-details-owed'), findsNothing);
      expect(_text(tester, 'trip-details-tip'), 'Dricks | 20,00 kr');
      expect(
        find.text('20,00 kr'),
        findsOneWidget,
        reason: 'the tip is shown once',
      );
    });

    testWidgets('a Movera fee of 0 shows "0,00 kr" without a minus (R7)', (
      tester,
    ) async {
      final json = _closedJson();
      (json['summary'] as Map)['moveraCommission'] = _money(0);
      await _pump(tester, _page(json));
      await _open(tester);
      expect(
        _text(tester, 'trip-details-movera-fee'),
        'Moveras avgift | 0,00 kr',
      );
    });

    testWidgets('ended early: the chip says so (Q4)', (tester) async {
      final json = _closedJson()
        ..['end'] = {'endedEarly': true, 'endedBy': 'rider'}
        ..['status'] = 'cancelled_by_rider';
      await _pump(tester, _page(json));
      expect(_text(tester, 'trip-details-status'), 'Avslutad i förtid');
      expect(find.text('Hämta körorder'), findsOneWidget, reason: 'a ride');
    });

    testWidgets('guest line under the route (Q5)', (tester) async {
      await _pump(tester, _page(_closedJson()..['guestName'] = 'Ali'));
      expect(_text(tester, 'trip-details-guest'), 'Ali · Gäst till Ida');
    });

    testWidgets('call passenger only while the call window is open (Q2/R2)', (
      tester,
    ) async {
      final json = _closedJson()..['callOpenUntil'] = '2026-12-14T13:22:00';
      await _pump(tester, _page(json, now: DateTime(2026, 12, 14, 12, 30)));
      expect(_key('history-call-rider'), findsOneWidget);
      await _pump(tester, _page(json, now: DateTime(2026, 12, 14, 13, 30)));
      expect(_key('history-call-rider'), findsNothing);
    });

    testWidgets('R9: the list record\'s exact address is never shown', (
      tester,
    ) async {
      await _pump(tester, _page(_closedJson()));
      await _open(tester);
      expect(find.textContaining('Storgatan 12'), findsNothing);
      expect(find.textContaining('151 72'), findsNothing);
      expect(find.textContaining('Stationsvägen 3'), findsNothing);
    });

    testWidgets('help row and "?" open help for this trip (R8)', (
      tester,
    ) async {
      final asked = <String>[];
      await _pump(
        tester,
        _page(_closedJson(), onHelp: (_, id) async => asked.add(id)),
      );
      await tester.tap(_key('trip-details-help-top'));
      await tester.pump();
      await tester.ensureVisible(_key('trip-details-help'));
      await tester.tap(_key('trip-details-help'));
      await tester.pump();
      expect(asked, ['trp_01M9T4GYHHS0A5PJ', 'trp_01M9T4GYHHS0A5PJ']);
    });

    testWidgets(
      'the waybill link opens today\'s sheet with the server values',
      (tester) async {
        await _pump(tester, _page(_closedJson()));
        await tester.ensureVisible(_key('trip-details-waybill'));
        await tester.tap(_key('trip-details-waybill'));
        await tester.pumpAndSettle();
        // FULL addresses only here (owner Q1). Decision 319: no fee row; the
        // fare is what the rider pays.
        expect(find.text('Storgatan 12, 151 72 Södertälje'), findsOneWidget);
        expect(find.text('Stationsvägen 3, Södertälje'), findsOneWidget);
        expect(find.text('ABC 123'), findsOneWidget);
        expect(find.text('\u221227,50 kr'), findsNothing);
        expect(
          tester.widget<Text>(find.byKey(const ValueKey('waybill-fare'))).data,
          '110,00 kr',
        );
      },
    );
  });

  group('cancelled trip (v5-cancelled)', () {
    testWidgets(
      'fee caption, grey chip, no ride: band, "—", no Resekontroll, no '
      'waybill link',
      (tester) async {
        await _pump(tester, _page(_cancelledJson()));
        expect(_text(tester, 'trip-details-amount'), '25,00 kr');
        expect(find.text('Dina intäkter · avbokningsavgift'), findsOneWidget);
        expect(_text(tester, 'trip-details-status'), 'Avbokad av resenär');
        expect(_text(tester, 'trip-details-band'), 'Ingen resa');
        expect(
          _text(tester, 'trip-details-pickup'),
          'Nära Storgatan, Södertälje | 12:05',
        );
        expect(
          _text(tester, 'trip-details-dropoff'),
          'Nära Stationsvägen, Södertälje | —',
        );
        expect(_key('trip-details-ride-check'), findsNothing);
        expect(_key('trip-details-waybill'), findsNothing);
        expect(find.text('Avbokad 2026-12-14 12:09'), findsOneWidget);
        await _shot(tester, 'driver-trip-details-sv-v5-cancelled');
        await _open(tester);
        expect(
          _text(tester, 'trip-details-cancel-fee'),
          'Avbokningsavgift | 40,00 kr',
        );
        expect(
          _text(tester, 'trip-details-movera-fee'),
          'Moveras avgift | −15,00 kr',
        );
        expect(
          _text(tester, 'trip-details-earnings-row'),
          'Dina intäkter | 25,00 kr',
        );
        expect(_key('trip-details-tip'), findsNothing);
        expect(_key('trip-details-base'), findsNothing);
        expect(_key('trip-details-passenger-paid'), findsNothing);
      },
    );

    testWidgets('no-show: its chip; no waybill', (tester) async {
      await _pump(tester, _page(_cancelledJson()..['status'] = 'no_show'));
      expect(_key('trip-details-status'), findsOneWidget);
      expect(_key('trip-details-waybill'), findsNothing);
    });
  });

  group('loader (R3)', () {
    Widget loader(Future<TripDetailsResult> Function(String) load) =>
        DriverRideHistoryDetail(
          record: _record,
          loadRideChecks: (_) async => const [],
          loadPath: (_) async => null,
          loadTip: (_) async => null,
          loadDetails: load,
          loadDetailsPath: (_) async => _line,
        );

    testWidgets('the server\'s page', (tester) async {
      await _pump(
        tester,
        loader((_) async => TripDetailsLoaded(_details(_closedJson()))),
      );
      expect(_key('trip-details-header'), findsOneWidget);
    });

    testWidgets('an older server (404): today\'s page', (tester) async {
      await _pump(tester, loader((_) async => const TripDetailsUseLegacy()));
      expect(_key('history-detail-map'), findsOneWidget);
      expect(_key('trip-details-header'), findsNothing);
    });

    testWidgets('offline / server error: a retry, never today\'s exact page', (
      tester,
    ) async {
      var calls = 0;
      await _pump(
        tester,
        loader((_) async {
          calls++;
          return calls == 1
              ? const TripDetailsFailed()
              : TripDetailsLoaded(_details(_closedJson()));
        }),
      );
      expect(_key('trip-details-error'), findsOneWidget);
      expect(find.text('Resan gick inte att ladda.'), findsOneWidget);
      expect(_key('history-detail-map'), findsNothing);
      expect(find.textContaining('Storgatan 12'), findsNothing);
      await tester.tap(_key('trip-details-retry'));
      await tester.pump();
      await tester.pump();
      expect(_key('trip-details-header'), findsOneWidget);
    });

    testWidgets('while loading: the frame with a spinner', (tester) async {
      await _pump(
        tester,
        loader(
          (_) => Future<TripDetailsResult>.delayed(
            const Duration(seconds: 5),
            () => const TripDetailsUseLegacy(),
          ),
        ),
      );
      expect(_key('trip-details-loading'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });
  });

  group('data', () {
    test('parsing: missing optional fields', () {
      final d = DriverTripDetails.tryParse({
        'tripId': 't',
        'status': 'completed',
        'createdAt': '2026-12-14T12:00:00Z',
        'pickup': {'address': 'A'},
        'dropoff': {'address': 'B'},
        'summary': {'earnings': _money(0)},
      })!;
      expect(d.pickedUp, isFalse);
      expect(d.waybill, isNull);
      expect(d.summary.earnings.formatted, '0,00 kr');
      expect(DriverTripDetails.tryParse({'tripId': 't'}), isNull);
    });

    test('EUR', () {
      final json = _closedJson();
      (json['summary'] as Map)['earnings'] = _money(800, 'EUR');
      expect(_details(json).summary.earnings.formatted, '8,00 €');
    });

    test(
      'R4/R5/R6 waybill record: today\'s meanings, the page\'s Movera fee',
      () {
        final w = tripDetailsWaybill(_details(_closedJson()))!;
        expect(w.fare, '82,50 kr', reason: 'driverTotal, as today\'s sheet');
        expect(w.riderFare, '110,00 kr');
        expect(w.commissionText, '27,50 kr');
        expect(w.source, WaybillRecord.moveraRadarSource);
        expect(w.passengerCapacity, 4);
        expect(w.pickup, 'Storgatan 12, 151 72 Södertälje');
        expect(
          waybillSourceOf('next_trip'),
          WaybillRecord.exclusiveOfferSource,
        );
        expect(tripDetailsWaybill(_details(_cancelledJson())), isNull);
      },
    );

    test(
      'bonus trip: the page row and the sheet row show the same 20,00 kr',
      () {
        final json = _closedJson();
        (json['summary'] as Map)
          ..['moveraCommission'] = _money(2000)
          ..['moveraKeepsNow'] = _money(-2000)
          ..['driverBonus'] = _money(4000);
        final d = _details(json);
        expect(d.summary.moveraCommission!.formatted, '20,00 kr');
        expect(tripDetailsWaybill(d)!.commissionText, '20,00 kr');
      },
    );

    test(
      'support: tripId is sent only when given (R8, callers unchanged)',
      () async {
        final bodies = <Map<String, dynamic>>[];
        final client = MockClient((r) async {
          bodies.add(jsonDecode(r.body) as Map<String, dynamic>);
          return http.Response(
            jsonEncode({
              'ticketId': 'tkt_1',
              'status': 'open',
              'category': 'help',
              'subject': 's',
              'createdAt': '2026-12-14T12:00:00Z',
              'updatedAt': '2026-12-14T12:00:00Z',
              'messages': <Object>[],
            }),
            201,
            headers: {'content-type': 'application/json'},
          );
        });
        final tickets = ServerSupportTickets(
          api: ApiClient(
            client: client,
            baseUri: Uri.parse('https://api.test.movera.se'),
            tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
          ),
        );
        try {
          await tickets.open(category: 'help', subject: 's', text: 't');
        } catch (_) {}
        try {
          await tickets.open(
            category: 'help',
            subject: 's',
            text: 't',
            tripId: 'trp_1',
          );
        } catch (_) {}
        expect(bodies[0].containsKey('tripId'), isFalse);
        expect(bodies[1]['tripId'], 'trp_1');
      },
    );
  });

  // N2's open point 2 (3B order 11:12 UTC 24 Dec, given to 3A by 3B at
  // 13:35): N2's walk could not open the French ride's details at 320 wide
  // (its own tap missed), so that page was never checked. Here it is, with
  // the server's details: nothing runs out of its place, and the driver's
  // own money (his earnings) is on it, at every text size.
  group('N2 point 2: the French details page at 320 wide', () {
    for (final height in const [568.0, 640.0]) {
      for (final text in const [1.0, 1.5, 2.0, 3.12]) {
        testWidgets('320 x ${height.toInt()}, text $text', (tester) async {
          final stripes = <String>[];
          final previous = FlutterError.onError;
          FlutterError.onError = (details) {
            final message = details.exceptionAsString();
            if (message.contains('overflowed')) {
              stripes.add(message);
            } else {
              previous?.call(details);
            }
          };
          try {
            tester.platformDispatcher.textScaleFactorTestValue = text;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            await _pump(
              tester,
              _page(_closedJson()),
              language: 'fr',
              size: Size(320, height),
            );
            expect(_key('trip-details-header'), findsOneWidget);
            final toggle = _key('trip-details-summary-toggle');
            await tester.ensureVisible(toggle);
            await tester.pump();
            await _open(tester);
            await tester.pump(const Duration(milliseconds: 400));
            final earnings = _key('trip-details-earnings-row');
            expect(earnings, findsOneWidget);
            await tester.ensureVisible(earnings);
            await tester.pump(const Duration(milliseconds: 400));
            expect(_text(tester, 'trip-details-earnings-row'), contains('|'));
            if (text == 1.0 || text == 3.12) {
              await _shot(
                tester,
                'n2-fr-320x${height.toInt()}-t$text-earnings',
              );
            }
            // Down to the end of the page and back to the top.
            final list = find.byType(Scrollable).first;
            await tester.drag(list, const Offset(0, -4000));
            await tester.pump(const Duration(milliseconds: 400));
            await tester.drag(list, const Offset(0, 8000));
            await tester.pump(const Duration(milliseconds: 400));
          } finally {
            FlutterError.onError = previous;
          }
          expect(stripes, isEmpty);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
