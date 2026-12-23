import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payments/card_method.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:movera/presentation/driver/ride%20history/ride_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/trip_options_way.dart';

/// Contract v0.18.229 `appPaymentMethods.viewers.driver` / `.driverTexts`
/// (P2 step K4, Fable K4 GO with 4 corrections): a ride paid with Klarna,
/// Revolut Pay or Link reaches the driver as paymentMethod "card" (every card
/// rule applies) plus appPaymentMethod; only the words change to "Paid in the
/// app – collect nothing". The method name line stays "Card".
///
/// Fails before (d4a06e18): no lib/core/payments/paid_in_app.dart, no
/// paidInAppCollectNothing texts, no TripHistoryRecord.appPaymentMethod.
Map<String, dynamic> _offer(Map<String, dynamic> extra) => {
  'offerId': 'o1',
  'tripId': 'trp_app',
  'kind': 'exclusive',
  'status': 'open',
  'version': 1,
  'expiresAt': DateTime.now()
      .add(const Duration(seconds: 15))
      .toUtc()
      .toIso8601String(),
  'fare': {'amountMinor': 8810, 'currency': 'SEK'},
  'source': 'system',
  'pickup': {'address': 'Tegnérgatan', 'lat': 59.3335, 'lng': 18.0610},
  'dropoff': {'address': 'Odengatan', 'lat': 59.3428, 'lng': 18.0475},
  'categoryId': 'comfort',
  'pickupEtaSeconds': 180,
  'pickupMeters': 900,
  'tripSeconds': 720,
  'tripMeters': 5200,
  ...extra,
};

Map<String, dynamic> _item(String id, String method, String? app, String at) =>
    {
      'tripId': id,
      'status': 'completed',
      'categoryId': 'standard',
      'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'Sergels torg $id'},
      'dropoff': {'lat': 59.31, 'lng': 18.07, 'address': 'Medborgarplatsen'},
      'paymentMethod': method,
      'appPaymentMethod': ?app,
      'rider': {'firstName': 'Anna'},
      'createdAt': at,
      'endedAt': at,
      'distanceMeters': 6800,
      'earned': {'amountMinor': 21000, 'currency': 'SEK'},
    };

WaybillRecord _waybill(String tripId) => WaybillRecord(
  tripId: tripId,
  statusLabel: WaybillRecord.currentTrip,
  issuedAt: DateTime(2026, 12, 17, 12),
  fare: '210,00 kr',
  service: 'Movera',
  riderName: 'Anna',
  pickup: 'A',
  dropoff: 'B',
  source: WaybillRecord.moveraRadarSource,
  driverName: WaybillRecord.demoDriverName,
  vehicle: WaybillRecord.vehicleUnavailable,
  licensePlate: WaybillRecord.plateUnavailable,
  passengerCapacity: 4,
);

Widget _history(Future<List<TripHistoryRecord>> Function() load) =>
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, __) =>
          MaterialApp(home: DriverRideHistory(loadHistory: load)),
    );

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(430, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() {
    PaidInApp.reset();
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
    Money.zoneCurrency = 'SEK';
  });
  tearDown(() {
    PaidInApp.reset();
    DriverAppTexts.reset();
  });

  group('helpers', () {
    test(
      'the three app methods; isCardPaymentMethod unchanged (never "klarna")',
      () {
        expect(appPaymentMethods, {'klarna', 'revolut_pay', 'link'});
        for (final m in ['klarna', 'revolut_pay', 'link']) {
          expect(isAppPaymentMethod(m), isTrue);
          expect(isCardPaymentMethod(m), isFalse, reason: m);
        }
        expect(isAppPaymentMethod('card'), isFalse);
        expect(isAppPaymentMethod(null), isFalse);
      },
    );

    test(
      'appPaymentMethodOf: only with paymentMethod "card"; the cash rule wins',
      () {
        expect(
          appPaymentMethodOf({
            'paymentMethod': 'card',
            'appPaymentMethod': 'klarna',
          }),
          'klarna',
        );
        expect(
          appPaymentMethodOf({
            'paymentMethod': 'card',
            'appPaymentMethod': 'link',
            'cashToCollect': {'amountMinor': 0, 'currency': 'SEK'},
          }),
          'link',
        );
        // A stray method id is never treated as paid in the app.
        expect(
          appPaymentMethodOf({
            'paymentMethod': 'klarna',
            'appPaymentMethod': 'klarna',
          }),
          isNull,
        );
        expect(
          appPaymentMethodOf({
            'paymentMethod': 'cash',
            'appPaymentMethod': 'klarna',
          }),
          isNull,
        );
        expect(
          appPaymentMethodOf({
            'paymentMethod': 'card',
            'appPaymentMethod': 'swish',
          }),
          isNull,
        );
        // Cash to collect above 0, or a cash trip: the old flow, never "collect nothing".
        expect(
          appPaymentMethodOf({
            'paymentMethod': 'card',
            'appPaymentMethod': 'klarna',
            'cashToCollect': {'amountMinor': 5000, 'currency': 'SEK'},
          }),
          isNull,
        );
        expect(
          appPaymentMethodOf({
            'paymentMethod': 'card',
            'appPaymentMethod': 'klarna',
            'paidByCash': true,
          }),
          isNull,
        );
      },
    );

    test(
      'the texts are contract.json#appPaymentMethods.driverTexts word for word (en / sv / fr)',
      () {
        final contract =
            jsonDecode(File('contracts/contract.json').readAsStringSync())
                as Map<String, dynamic>;
        final texts =
            (contract['appPaymentMethods'] as Map)['driverTexts'] as Map;
        for (final lang in ['en', 'sv', 'fr']) {
          DriverAppTexts.language = lang;
          expect(
            collectNothingText('klarna'),
            (texts['paidInAppCollectNothing'] as Map)[lang],
            reason: lang,
          );
          expect(
            collectNothingSubText('link'),
            (texts['paidInAppCollectNothingSub'] as Map)[lang],
            reason: lang,
          );
          expect(
            collectNothingText(null),
            tr.paidByCardCollectNothing,
            reason: lang,
          );
          expect(
            collectNothingSubText('card'),
            tr.paidByCardCollectNothingSub,
            reason: lang,
          );
        }
      },
    );
  });

  group('the registry (correction 3)', () {
    test(
      'note / of; a card projection without appPaymentMethod removes the entry; a partial answer changes nothing',
      () {
        expect(
          PaidInApp.note('t1', {
            'paymentMethod': 'card',
            'appPaymentMethod': 'klarna',
          }),
          'klarna',
        );
        expect(PaidInApp.of('t1'), 'klarna');
        PaidInApp.note('t1', {'status': 'arrived'});
        expect(PaidInApp.of('t1'), 'klarna');
        // Switched from Klarna to the saved card: no longer "paid in the app".
        PaidInApp.note('t1', {'paymentMethod': 'card'});
        expect(PaidInApp.of('t1'), isNull);
      },
    );

    test('bounded: at most 50 trips, the oldest goes first', () {
      for (var i = 0; i < 60; i++) {
        PaidInApp.note('t$i', {
          'paymentMethod': 'card',
          'appPaymentMethod': 'link',
        });
      }
      expect(PaidInApp.of('t0'), isNull);
      expect(PaidInApp.of('t9'), isNull);
      expect(PaidInApp.of('t10'), 'link');
      expect(PaidInApp.of('t59'), 'link');
    });

    test(
      'current(): null without an active trip, the active trip\'s method, null after it ended; reset forgets all',
      () {
        PaidInApp.note('t1', {
          'paymentMethod': 'card',
          'appPaymentMethod': 'revolut_pay',
        });
        expect(PaidInApp.current(), isNull);
        PaidInApp.active('t1');
        expect(PaidInApp.current(), 'revolut_pay');
        PaidInApp.ended('t1');
        expect(PaidInApp.current(), isNull);
        PaidInApp.active('t1');
        PaidInApp.reset();
        expect(PaidInApp.current(), isNull);
        expect(PaidInApp.of('t1'), isNull);
      },
    );

    test(
      'an offer from the server ("card" + revolut_pay, cash 0) is a card offer and noted as revolut_pay',
      () {
        final offer = OfferWire.parse(
          _offer({
            'paymentMethod': 'card',
            'appPaymentMethod': 'revolut_pay',
            'cashToCollect': {'amountMinor': 0, 'currency': 'SEK'},
          }),
        );
        expect(offer.paymentMethod, 'card');
        expect(isCardPaymentMethod(offer.paymentMethod), isTrue);
        expect(PaidInApp.of('trp_app'), 'revolut_pay');
        // An older server (no appPaymentMethod): nothing noted.
        PaidInApp.reset();
        OfferWire.parse(_offer({'paymentMethod': 'card'}));
        expect(PaidInApp.of('trp_app'), isNull);
      },
    );

    test(
      'ride history detail (helper level; the page is P1c\'s): the record\'s method gives the words',
      () {
        const app = TripHistoryRecord(
          tripId: 'h1',
          riderName: 'Anna',
          whenLabel: '',
          pickup: 'A',
          dropoff: 'B',
          fare: '210,00 kr',
          category: 'Standard',
          paymentMethod: 'card',
          appPaymentMethod: 'link',
        );
        const card = TripHistoryRecord(
          tripId: 'h2',
          riderName: 'Anna',
          whenLabel: '',
          pickup: 'A',
          dropoff: 'B',
          fare: '210,00 kr',
          category: 'Standard',
          paymentMethod: 'card',
        );
        expect(app.paidByCard, isTrue);
        expect(
          collectNothingText(app.appPaymentMethod),
          'Paid in the app – collect nothing',
        );
        expect(
          collectNothingText(card.appPaymentMethod),
          'Paid by card – collect nothing',
        );
        expect(
          paymentMethodText(app.paymentMethod),
          tr.paymentCard,
          reason: 'the method name line stays "Card"',
        );
      },
    );
  });

  group('the trip commands store (correction 4)', () {
    LiveTripCommands commands() => LiveTripCommands(
      api: ApiClient(
        client: MockClient((_) async => http.Response('{}', 200)),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    );
    Map<String, dynamic> p(int version, Map<String, dynamic> extra) => {
      'tripId': 'trp_o',
      'version': version,
      'status': 'driver_to_pickup',
      ...extra,
    };

    test(
      'observe: set with card + klarna; a partial projection (no paymentMethod key) leaves it; card without it removes it',
      () {
        final trips = commands()
          ..observe(
            p(3, {'paymentMethod': 'card', 'appPaymentMethod': 'klarna'}),
          );
        expect(PaidInApp.of('trp_o'), 'klarna');
        trips.observe(p(4, {}));
        expect(PaidInApp.of('trp_o'), 'klarna');
        trips.observe(p(5, {'paymentMethod': 'card'}));
        expect(PaidInApp.of('trp_o'), isNull);
        trips.observe(
          p(6, {'paymentMethod': 'card', 'appPaymentMethod': 'link'}),
        );
        trips.observe(p(7, {'paymentMethod': 'cash'}));
        expect(PaidInApp.of('trp_o'), isNull);
      },
    );

    test(
      'an older projection refused by the version guard never reaches the registry',
      () {
        final trips = commands()..observe(p(5, {'paymentMethod': 'card'}));
        trips.observe(
          p(4, {'paymentMethod': 'card', 'appPaymentMethod': 'klarna'}),
        );
        expect(PaidInApp.of('trp_o'), isNull);
        trips.observe(
          p(6, {'paymentMethod': 'card', 'appPaymentMethod': 'klarna'}),
        );
        trips.observe(p(5, {'paymentMethod': 'card'}));
        expect(PaidInApp.of('trp_o'), 'klarna');
      },
    );

    test('a terminal projection ends the active trip (current() null)', () {
      PaidInApp.active('trp_o');
      final trips = commands()
        ..observe(
          p(3, {'paymentMethod': 'card', 'appPaymentMethod': 'klarna'}),
        );
      expect(PaidInApp.current(), 'klarna');
      trips.observe({...p(4, {}), 'status': 'completed'});
      expect(PaidInApp.current(), isNull);
    });
  });

  group('screens', () {
    testWidgets(
      'collect sheet: a Klarna trip says "Paid in the app – collect nothing" + its sub-line; a card trip the old words',
      (tester) async {
        PaidInApp.note('trp_k', {
          'paymentMethod': 'card',
          'appPaymentMethod': 'klarna',
        });
        for (final (trip, title, sub) in [
          (
            'trp_k',
            'Paid in the app – collect nothing',
            'The rider paid in the app with Klarna, Revolut Pay or Link. Take no money from the rider.',
          ),
          (
            'trp_c',
            'Paid by card – collect nothing',
            'The rider paid in the app. Take no money from the rider.',
          ),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: CashCollectSheet(
                  fare: '80,00 kr',
                  cash: '0,00 kr',
                  riderName: 'Anna',
                  live: true,
                  paidByCard: true,
                  tripId: trip,
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text(title), findsOneWidget, reason: trip);
          expect(find.text(sub), findsOneWidget, reason: trip);
          expect(find.byKey(const ValueKey('cash-collect-case')), findsNothing);
        }
      },
    );

    testWidgets(
      'ride history row from the server: link → "Paid in the app"; card → "Paid by card"; the name line stays "Card"',
      (tester) async {
        _phone(tester);
        final now = DateTime.now().toUtc();
        final api = ApiClient(
          client: MockClient(
            (request) async => http.Response(
              jsonEncode({
                'items': [
                  _item('app-ride', 'card', 'link', now.toIso8601String()),
                  _item(
                    'card-ride',
                    'card',
                    null,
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
        final appRow = find.byKey(const ValueKey<String>('app-ride')).first;
        final cardRow = find.byKey(const ValueKey<String>('card-ride')).first;
        expect(
          find.descendant(
            of: appRow,
            matching: find.text('Paid in the app – collect nothing'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: appRow, matching: find.textContaining('· Card')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: cardRow,
            matching: find.text('Paid by card – collect nothing'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: cardRow,
            matching: find.text('Paid in the app – collect nothing'),
          ),
          findsNothing,
        );
      },
    );
  });

  group('stored history (correction 2: survives a restart)', () {
    test(
      'an old stored row without the field still loads (appPaymentMethod null); an unknown value reads as null',
      () async {
        SharedPreferences.setMockInitialValues({
          PrefsTripHistoryRepository.key: jsonEncode([
            {
              'tripId': 'old',
              'riderName': 'Anna',
              'whenLabel': '1/12/2026, 10:00',
              'pickup': 'A',
              'dropoff': 'B',
              'fare': '210,00 kr',
              'category': 'Standard',
              'paymentMethod': 'card',
              'status': 'completed',
              'completedAt': '2026-12-01T09:00:00Z',
            },
            {
              'tripId': 'odd',
              'riderName': 'Anna',
              'whenLabel': '1/12/2026, 11:00',
              'pickup': 'A',
              'dropoff': 'B',
              'fare': '210,00 kr',
              'category': 'Standard',
              'paymentMethod': 'card',
              'appPaymentMethod': 'swish',
              'status': 'completed',
              'completedAt': '2026-12-01T10:00:00Z',
            },
          ]),
        });
        final rows = await PrefsTripHistoryRepository().list();
        expect(rows.map((r) => r.tripId).toSet(), {'old', 'odd'});
        expect(rows.every((r) => r.appPaymentMethod == null), isTrue);
      },
    );

    test(
      'written only for a card trip the server named; a cash trip never gets it',
      () async {
        PaidInApp.note('k1', {
          'paymentMethod': 'card',
          'appPaymentMethod': 'klarna',
        });
        PaidInApp.note('c1', {
          'paymentMethod': 'card',
          'appPaymentMethod': 'klarna',
        });
        final repo = PrefsTripHistoryRepository();
        await repo.archive(_waybill('k1'), paymentMethod: 'card');
        await repo.archive(_waybill('c1'), paymentMethod: 'cash');
        await repo.archive(_waybill('p1'), paymentMethod: 'card');
        await PrefsTripHistoryRepository.settle();
        final prefs = await SharedPreferences.getInstance();
        final raw = jsonDecode(
          prefs.getString(PrefsTripHistoryRepository.key)!,
        );
        final rows = ((raw is Map ? raw['rows'] ?? raw['trips'] : raw) as List)
            .cast<Map>();
        Map row(String id) => rows.firstWhere((r) => r['tripId'] == id);
        expect(row('k1')['appPaymentMethod'], 'klarna');
        expect(row('c1').containsKey('appPaymentMethod'), isFalse);
        expect(row('p1').containsKey('appPaymentMethod'), isFalse);
      },
    );

    testWidgets(
      'after a "restart" (new repository, empty registry) the stored Klarna ride still says "Paid in the app"',
      (tester) async {
        _phone(tester);
        PaidInApp.note('k2', {
          'paymentMethod': 'card',
          'appPaymentMethod': 'klarna',
        });
        await tester.runAsync(() async {
          await PrefsTripHistoryRepository().archive(
            _waybill('k2'),
            paymentMethod: 'card',
            completedAt: DateTime.now(),
          );
          await PrefsTripHistoryRepository.settle();
        });
        PaidInApp.reset();
        final rows = await tester.runAsync(
          () => PrefsTripHistoryRepository().list(),
        );
        expect(rows!.single.appPaymentMethod, 'klarna');
        await tester.pumpWidget(_history(() async => rows));
        await tester.pumpAndSettle();
        expect(find.text('Paid in the app – collect nothing'), findsOneWidget);
        expect(find.text('Paid by card – collect nothing'), findsNothing);
      },
    );
  });

  group(
    'K4 fix 1: the island on the normal path (offer → accept → trip screen, no home read)',
    () {
      final previous = DriverRuntimeConfig.current;
      setUp(() {
        DriverRuntimeConfig.current = const DriverRuntimeConfig(
          externalRouting: false,
          liveMapTicker: false,
          reservationPopup: false,
          islandHint: false,
          simulatedArrival: true,
          skipAccountActivation: false,
        );
      });
      tearDown(() => DriverRuntimeConfig.current = previous);

      LiveTripCommands commands() => LiveTripCommands(
        api: ApiClient(
          client: MockClient((_) async => http.Response('{}', 200)),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      );
      Widget island() => MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            height: 220,
            child: AdaptiveTripIsland(
              status: 'To pickup',
              address: 'Sveavägen 20',
              detail: 'Picking up Anna',
              eta: '2 min',
              progress: .4,
              waitingMessage: 'Waiting for Anna',
              lastTripLabel: '120 kr',
              paidByCard: true,
              onRadar: () {},
              onMenu: () {},
              onSearch: () {},
              onHistory: () {},
              onRoute: () {},
              onSafety: () {},
              onWait: () {},
            ),
          ),
        ),
      );
      Future<void> openTools(WidgetTester tester) async {
        openIslandTools(tester);
        await tester.pumpAndSettle();
      }

      for (final (label, extra, words) in [
        (
          'klarna',
          {'appPaymentMethod': 'klarna'},
          'Paid in the app – collect nothing',
        ),
        ('plain card', <String, dynamic>{}, 'Paid by card – collect nothing'),
      ]) {
        testWidgets(
          '$label: the offer, then the accept answer through observe (no PaidInApp.active call) → "$words"',
          (tester) async {
            final offer = OfferWire.parse(
              _offer({
                'paymentMethod': 'card',
                'cashToCollect': {'amountMinor': 0, 'currency': 'SEK'},
                ...extra,
              }),
            );
            expect(offer.paymentMethod, 'card');
            final trips = commands()
              ..observe({
                'tripId': 'trp_app',
                'version': 2,
                'status': 'accepted',
                'kind': 'live',
                'paymentMethod': 'card',
                ...extra,
              });
            await tester.pumpWidget(island());
            await tester.pump(const Duration(seconds: 1));
            await openTools(tester);
            expect(find.text(words), findsOneWidget);
            // The ride ends: no active trip any more.
            trips.observe({
              'tripId': 'trp_app',
              'version': 3,
              'status': 'completed',
              'paymentMethod': 'card',
              ...extra,
            });
            expect(PaidInApp.current(), isNull);
            await tester.pumpWidget(const SizedBox());
          },
        );
      }

      test(
        'a held booked ride (scheduled, accepted) or a queued next trip is not the active trip',
        () {
          final trips = commands()
            ..observe({
              'tripId': 'held',
              'version': 1,
              'status': 'accepted',
              'kind': 'scheduled',
              'paymentMethod': 'card',
              'appPaymentMethod': 'klarna',
            })
            ..observe({
              'tripId': 'next',
              'version': 1,
              'status': 'accepted',
              'kind': 'live',
              'nextAfterTripId': 'x',
              'paymentMethod': 'card',
              'appPaymentMethod': 'link',
            });
          expect(trips.activeTripId, isNull);
          expect(PaidInApp.current(), isNull);
        },
      );
    },
  );

  group('K4 fix 2: a re-save after a restart keeps the stored app method', () {
    Future<Map> stored(String id) async {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonDecode(prefs.getString(PrefsTripHistoryRepository.key)!);
      final rows = ((raw is Map ? raw['rows'] ?? raw['trips'] : raw) as List)
          .cast<Map>();
      return rows.firstWhere((r) => r['tripId'] == id);
    }

    test(
      'stored klarna → restart → authoritative save as card keeps klarna; as cash drops it',
      () async {
        PaidInApp.note('k3', {
          'paymentMethod': 'card',
          'appPaymentMethod': 'klarna',
        });
        await PrefsTripHistoryRepository().archive(
          _waybill('k3'),
          paymentMethod: 'card',
        );
        await PrefsTripHistoryRepository.settle();
        PaidInApp.reset();
        await PrefsTripHistoryRepository().archive(
          _waybill('k3'),
          paymentMethod: 'card',
          authoritative: true,
        );
        await PrefsTripHistoryRepository.settle();
        expect((await stored('k3'))['appPaymentMethod'], 'klarna');
        await PrefsTripHistoryRepository().archive(
          _waybill('k3'),
          paymentMethod: 'cash',
          authoritative: true,
        );
        await PrefsTripHistoryRepository.settle();
        expect((await stored('k3')).containsKey('appPaymentMethod'), isFalse);
      },
    );

    test(
      'this run saw the ride as plain card (switched to the saved card): the stored klarna is not written again',
      () async {
        PaidInApp.note('k4', {
          'paymentMethod': 'card',
          'appPaymentMethod': 'klarna',
        });
        await PrefsTripHistoryRepository().archive(
          _waybill('k4'),
          paymentMethod: 'card',
        );
        await PrefsTripHistoryRepository.settle();
        PaidInApp.reset();
        PaidInApp.note('k4', {'paymentMethod': 'card'});
        await PrefsTripHistoryRepository().archive(
          _waybill('k4'),
          paymentMethod: 'card',
          authoritative: true,
        );
        await PrefsTripHistoryRepository.settle();
        expect((await stored('k4')).containsKey('appPaymentMethod'), isFalse);
      },
    );
  });
}
