import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/payout_breakdown.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/recent_payouts.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// DRIVER-WALLET-PAYOUT-DETAILS (owner 2026-12-14, approved mockups
/// Rules/mockups/driver-wallet-payouts-2026-12-14 wallet-1..4): each week
/// of "Senaste utbetalningar" shows the status chip, Körningar och dricks,
/// Övrigt (only when sent, + green / − red), Movera får, Utbetalas /
/// Utbetalt; tap opens the week detail (‹ week ›, trips, lines, Övrigt
/// list, cash, debt, bold total, status card). Server numbers only.
void main() {
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };

  Map<String, dynamic> week({
    required String start,
    required String end,
    required int trips,
    required int rides,
    required int tips,
    int? other,
    List<Map<String, dynamic>> adjustments = const [],
    required int cash,
    Map<String, dynamic>? debt,
    required int payout,
    required int movera,
    bool paid = false,
    String? paidAt,
    String? due,
  }) => {
    'payoutId': 'PY-$start',
    'driverId': 'D1',
    'amount': money(payout),
    'status': paid ? 'paid' : 'pending',
    'periodStart': '${start}T00:00:00Z',
    'periodEnd': '${end}T00:00:00Z',
    'createdAt': '${end}T01:00:00Z',
    'source': 'weekly',
    'tripCount': trips,
    'lines': [],
    'summary': {'driverGets': money(rides + tips), 'moveraGets': money(movera)},
    'breakdown': {
      'rides': money(rides),
      'tips': money(tips),
      'ridesAndTips': money(rides + tips),
      'other': ?(other == null ? null : money(other)),
      'cashReceived': money(cash),
      'debt': ?debt,
      'moveraGets': money(movera),
    },
    'adjustments': adjustments,
    'paidAt': ?paidAt,
    'payoutDueLocal': ?due,
  };

  final weeks = [
    week(
      start: '2026-12-07',
      end: '2026-12-14',
      trips: 9,
      rides: 51500,
      tips: 5000,
      other: 2000,
      adjustments: [
        {
          'adjustmentId': 'ADJ1',
          'type': 'dispute',
          'label': 'Kortbetalning bestriden',
          'tripId': 'T12',
          'tripDate': '2026-12-12T10:00:00Z',
          'amount': money(-3000),
          'createdAt': '2026-12-13T10:00:00Z',
        },
        {
          'adjustmentId': 'ADJ2',
          'type': 'bonus',
          'label': 'Helgbonus',
          'amount': money(5000),
          'createdAt': '2026-12-13T10:00:00Z',
        },
      ],
      cash: 35600,
      debt: {'amount': money(0), 'state': 'settled'},
      payout: 22900,
      movera: 10081,
      due: '2026-12-21T08:00',
    ),
    week(
      start: '2026-11-30',
      end: '2026-12-07',
      trips: 31,
      rides: 302491,
      tips: 0,
      other: -3000,
      adjustments: [
        {
          'adjustmentId': 'ADJ3',
          'type': 'dispute',
          'label': 'Kortbetalning bestriden',
          'tripId': 'T3',
          'tripDate': '2026-12-03T10:00:00Z',
          'amount': money(-3000),
          'createdAt': '2026-12-04T10:00:00Z',
        },
      ],
      cash: 120000,
      debt: {'amount': money(-12000), 'state': 'fromLastWeek'},
      // contract.json#driverPayoutDetails.sum: Payout.amount = 3 024,91 −
      // 30,00 − 1 200,00; last week's debt (−120,00) is not in it: he
      // gets (and is shown) 1 674,91 kr, the transfer.
      payout: 179491,
      movera: 46809,
      paid: true,
      paidAt: '2026-12-08T07:00:00Z',
    ),
    week(
      start: '2026-11-23',
      end: '2026-11-30',
      trips: 12,
      rides: 98000,
      tips: 0,
      cash: 110000,
      debt: {'amount': money(12000), 'state': 'carried'},
      payout: 0,
      movera: 15140,
      paid: true,
      paidAt: '2026-12-01T07:00:00Z',
    ),
  ];

  group('parse', () {
    test('breakdown, adjustments, paidAt, payoutDueLocal', () {
      final p = DriverPayout.tryParse(weeks[0])!;
      expect(p.breakdown!.ridesAndTips.formatted, '565,00 kr');
      expect(signedMoney(p.breakdown!.other!), '+20,00 kr');
      expect(p.breakdown!.debt!.state, PayoutDebtState.settled);
      expect(p.adjustments.map((a) => a.type), [
        PayoutAdjustmentType.dispute,
        PayoutAdjustmentType.bonus,
      ]);
      expect(signedMoney(p.adjustments.first.amount), '−30,00 kr');
      expect(p.adjustments.first.tripId, 'T12');
      expect(p.payoutDueLocal, DateTime.utc(2026, 12, 21, 8));
      final paid = DriverPayout.tryParse(weeks[1])!;
      expect(paid.paidAt, DateTime.utc(2026, 12, 8, 7));
    });

    test('older server (no breakdown): null, list empty', () {
      final old = Map<String, dynamic>.from(weeks[0])
        ..remove('breakdown')
        ..remove('adjustments');
      final p = DriverPayout.tryParse(old)!;
      expect(p.breakdown, isNull);
      expect(p.adjustments, isEmpty);
    });

    test('a broken line or an unknown type is dropped, never guessed', () {
      expect(PayoutBreakdown.tryParse({'rides': money(1)}), isNull);
      expect(
        PayoutAdjustment.parseList([
          {'adjustmentId': 'A', 'type': 'gift', 'amount': money(1)},
          {'adjustmentId': 'B', 'type': 'bonus', 'amount': money(1)},
        ]).map((a) => a.id),
        ['B'],
      );
      expect(PayoutDebt.tryParse({'amount': money(1), 'state': 'x'}), isNull);
    });
  });

  group('wallet weeks', () {
    late LiveDriverServices live;
    final asked = <Uri>[];

    void serve(List<Map<String, dynamic>> items) {
      asked.clear();
      final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
      http.Response json(Object body, [int code = 200]) => http.Response(
        jsonEncode(body),
        code,
        headers: {'content-type': 'application/json'},
      );
      final client = MockClient((request) async {
        asked.add(request.url);
        final path = request.url.path;
        if (path.endsWith('/driver/payouts/week')) {
          final start = request.url.queryParameters['periodStart']!;
          final hit = items.where(
            (w) => DateTime.parse(
              w['periodStart'] as String,
            ).isAtSameMomentAs(DateTime.parse(start)),
          );
          return hit.isEmpty
              ? json({'code': 'not_found'}, 404)
              : json(hit.first);
        }
        if (path.endsWith('/driver/payouts')) {
          return json({
            'items': items,
            'nextCursor': null,
            'nextPayoutLocal': '2026-12-21T08:00',
          });
        }
        if (path.endsWith('/driver/earnings')) {
          return json({
            'currency': 'SEK',
            'currencies': ['SEK'],
            'periods': [],
          });
        }
        return json({'items': []});
      });
      final api = ApiClient(
        client: client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
      );
      live = LiveDriverServices(
        client: client,
        origin: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
        api: api,
        location: _NoGps(),
      );
      LiveDriverServices.instance = live;
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      Money.zoneCurrency = 'SEK';
    });
    tearDown(() async {
      LiveDriverServices.instance = null;
      Money.forgetZone();
      await live.dispose();
    });

    Future<GlobalKey> open(WidgetTester tester) async {
      final boundary = GlobalKey();
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(390 * 2, 1600 * 2);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(key: boundary, child: const WalletScreen()),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      return boundary;
    }

    String textOf(WidgetTester tester, Finder f) {
      expect(f, findsOneWidget);
      return tester
          .widgetList<Text>(
            find.descendant(
              of: f,
              matching: find.byType(Text),
              matchRoot: true,
            ),
          )
          .map((t) => t.data ?? t.textSpan!.toPlainText())
          .join(' ');
    }

    Finder inWeek(String start, String key) => find.descendant(
      of: find.byKey(
        ValueKey<String>('wallet-week-row-${start}T00:00:00.000Z'),
      ),
      matching: find.byKey(ValueKey<String>(key)),
    );

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> shot(WidgetTester tester, GlobalKey b, String name) async {
      final dir = Platform.environment['MOVERA_SHOT_DIR'];
      if (dir == null) return;
      final render =
          b.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$dir/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    testWidgets('sv: the week cards as the mockup wallet-1', (tester) async {
      if (Platform.environment['MOVERA_SHOT_DIR'] != null) {
        await tester.runAsync(_loadFonts);
      }
      await tester.runAsync(() => DriverLanguage.choose('sv'));
      addTearDown(DriverLanguage.resetForTest);
      serve(weeks);
      final b = await open(tester);
      const w0 = '2026-12-07';
      const w1 = '2026-11-30';
      // New design (wwal7): the wallet rows show what the week card's
      // payout line showed, with the status word.
      Finder row(String start) => find.byKey(
        ValueKey<String>('wallet-week-row-${start}T00:00:00.000Z'),
      );
      expect(textOf(tester, inWeek(w0, 'wallet-week-payout')), '229,00 kr');
      expect(textOf(tester, inWeek(w0, 'wallet-week-status')), 'Väntar');
      expect(textOf(tester, inWeek(w1, 'wallet-week-payout')), '1 674,91 kr');
      expect(textOf(tester, inWeek(w1, 'wallet-week-status')), 'Utbetald');
      expect(row(w0), findsOneWidget);
      // The old two-line card is not shown for a week with lines.
      expect(
        find.byKey(const ValueKey<String>('wallet-payout-driver-gets')),
        findsNothing,
      );
      await shot(tester, b, 'driver-wallet-weeks-sv');
      // Recent payouts (wall2 9): every week, its day and status word.
      await tester.tap(find.byKey(const ValueKey('wallet-see-more-payouts')));
      await settle(tester);
      Finder recent(String start) =>
          find.byKey(ValueKey<String>('payouts-week-${start}T00:00:00.000Z'));
      String inRecent(String start) => textOf(tester, recent(start));
      expect(inRecent(w0), contains('229,00 kr'));
      expect(inRecent(w0), contains('Väntar'));
      expect(inRecent(w0), contains('21 dec.'));
      expect(inRecent(w1), contains('1 674,91 kr'));
      expect(inRecent(w1), contains('Utbetald'));
      expect(inRecent(w1), contains('8 dec.'));
      expect(recent('2026-11-23'), findsOneWidget);
      // The week page carries the card's lines: rides and tips 565,00 kr
      // (515 + 50), Övrigt +20,00 kr, Movera's part 100,81 kr, 229,00 kr.
      await tester.tap(
        find.descendant(of: recent(w0), matching: find.byType(MoveraMoneyRow)),
      );
      await settle(tester);
      // New design (wall2 10): "9 trips" stands inside the Rides row; it
      // keeps its own key and check.
      String line(String k) {
        final all = textOf(tester, find.byKey(ValueKey<String>(k)));
        if (k == 'wallet-week-trips' || k != 'wallet-week-rides') return all;
        final trips = textOf(
          tester,
          find.byKey(const ValueKey<String>('wallet-week-trips')),
        );
        return all.replaceFirst(' $trips', '');
      }

      expect(line('wallet-week-rides'), 'Körningar 515,00 kr');
      expect(line('wallet-week-tips'), 'Dricks 50,00 kr');
      expect(line('wallet-week-other-line'), 'Övrigt +20,00 kr');
      expect(line('wallet-week-movera-fee'), 'Moveras avgift 100,81 kr');
      expect(line('wallet-week-total'), 'Utbetalas 229,00 kr');
      // Paid week: Utbetalt; Övrigt red minus.
      await tester.tap(find.byKey(const ValueKey('wallet-week-older')));
      await settle(tester);
      expect(line('wallet-week-total'), 'Utbetalt 1 674,91 kr');
      final minus = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('wallet-week-other-line')),
          matching: find.text('−30,00 kr'),
        ),
      );
      // New design: the shared red (#C2352A).
      expect(minus.style!.color, MoveraPageColors.red);
      // No adjustments → no Övrigt line.
      await tester.tap(find.byKey(const ValueKey('wallet-week-older')));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('wallet-week-other-line')),
        findsNothing,
      );
    });

    testWidgets('sv: tap → week detail, Övrigt list, ‹ › weeks', (
      tester,
    ) async {
      if (Platform.environment['MOVERA_SHOT_DIR'] != null) {
        await tester.runAsync(_loadFonts);
      }
      await tester.runAsync(() => DriverLanguage.choose('sv'));
      addTearDown(DriverLanguage.resetForTest);
      serve(weeks);
      await open(tester);
      final card = find.byKey(
        const ValueKey<String>('wallet-week-row-2026-12-07T00:00:00.000Z'),
      );
      await tester.ensureVisible(card);
      await tester.tap(card);
      await settle(tester);
      expect(find.byKey(const ValueKey<String>('wallet-week-range')), findsOne);
      expect(
        asked.any(
          (u) =>
              u.path.endsWith('/driver/payouts/week') &&
              u.queryParameters['periodStart'] == '2026-12-07T00:00:00.000Z',
        ),
        isTrue,
      );
      // New design (wall2 10): "9 trips" stands inside the Rides row; it
      // keeps its own key and check.
      String line(String k) {
        final all = textOf(tester, find.byKey(ValueKey<String>(k)));
        if (k == 'wallet-week-trips' || k != 'wallet-week-rides') return all;
        final trips = textOf(
          tester,
          find.byKey(const ValueKey<String>('wallet-week-trips')),
        );
        return all.replaceFirst(' $trips', '');
      }

      expect(line('wallet-week-trips'), '9 resor');
      expect(line('wallet-week-rides'), 'Körningar 515,00 kr');
      expect(line('wallet-week-tips'), 'Dricks 50,00 kr');
      expect(line('wallet-week-other-line'), 'Övrigt +20,00 kr');
      expect(line('wallet-week-cash'), 'Kontant mottaget −356,00 kr');
      expect(
        line('wallet-week-debt'),
        'Du är skyldig Movera · reglerat 0,00 kr',
      );
      expect(line('wallet-week-total'), 'Utbetalas 229,00 kr');
      expect(line('wallet-week-movera-fee'), 'Moveras avgift 100,81 kr');
      expect(
        line('wallet-week-note'),
        'Betalas ut till ditt bankkonto mån 21 dec. 08:00.',
      );
      expect(
        find.byKey(const ValueKey('wallet-week-other-list')),
        findsNothing,
      );
      await _shotRoute(tester, 'driver-wallet-week-sv');
      await tester.tap(find.byKey(const ValueKey('wallet-week-other-toggle')));
      await settle(tester);
      expect(
        line('wallet-week-adj-ADJ1'),
        'Tvist, resa 12 dec. Kortbetalning bestriden −30,00 kr',
      );
      expect(line('wallet-week-adj-ADJ2'), 'Bonus Helgbonus +50,00 kr');
      await _shotRoute(tester, 'driver-wallet-week-other-sv');
      // › is off on the newest week; ‹ goes to the older, paid week.
      await tester.tap(find.byKey(const ValueKey('wallet-week-newer')));
      await settle(tester);
      expect(line('wallet-week-range'), contains('7 dec'));
      await tester.tap(find.byKey(const ValueKey('wallet-week-older')));
      await settle(tester);
      expect(line('wallet-week-range'), '30 nov. – 6 dec.');
      expect(line('wallet-week-total'), 'Utbetalt 1 674,91 kr');
      expect(
        line('wallet-week-debt'),
        'Skuld till Movera (förra veckan) −120,00 kr',
      );
      expect(line('wallet-week-note'), 'Skickat till ditt bankkonto 8 dec..');
      await _shotRoute(tester, 'driver-wallet-week-paid-sv');
      await tester.tap(find.byKey(const ValueKey('wallet-week-older')));
      await settle(tester);
      expect(
        line('wallet-week-debt'),
        'Du är skyldig Movera · flyttas till nästa vecka +120,00 kr',
      );
      expect(
        find.byKey(const ValueKey('wallet-week-other-line')),
        findsNothing,
      );
    });

    for (final lang in const ['en', 'fr']) {
      testWidgets('$lang texts', (tester) async {
        await tester.runAsync(() => DriverLanguage.choose(lang));
        addTearDown(DriverLanguage.resetForTest);
        serve(weeks);
        await open(tester);
        // New design (wwal7, wall2 9): rows say Paid / Waiting; Recent
        // payouts has every week; the week page keeps its words.
        final want = {
          'en': ['Paid', 'Waiting', 'To be paid', 'Paid out'],
          'fr': ['Versé', 'En attente', 'À verser', 'Versé'],
        }[lang]!;
        expect(find.text(want[0]), findsOneWidget);
        expect(find.text(want[1]), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('wallet-see-more-payouts')));
        await settle(tester);
        expect(find.text(want[0]), findsNWidgets(2));
        expect(find.text(want[1]), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byKey(
              const ValueKey('payouts-week-2026-12-07T00:00:00.000Z'),
            ),
            matching: find.byType(MoveraMoneyRow),
          ),
        );
        await settle(tester);
        expect(
          textOf(tester, find.byKey(const ValueKey('wallet-week-total'))),
          startsWith(want[2]),
        );
        expect(
          find.text(lang == 'en' ? 'Cash received' : 'Espèces reçues'),
          findsOneWidget,
        );
        expect(find.text(lang == 'en' ? '9 trips' : '9 courses'), findsOne);
      });
    }

    // v0.18.226 P1 step 5 (contract finish.refund.reasons.driverWeek, Fable
    // A'): a rider refund taken back for the driver's fault is an existing
    // "correction" item with the server's words; this app needs no code.
    testWidgets('sv: a rider refund taken back is its own Övrigt line', (
      tester,
    ) async {
      await tester.runAsync(() => DriverLanguage.choose('sv'));
      addTearDown(DriverLanguage.resetForTest);
      serve([
        week(
          start: '2026-12-14',
          end: '2026-12-21',
          trips: 3,
          rides: 60000,
          tips: 0,
          other: -1200,
          adjustments: [
            {
              'adjustmentId': 'rft_rfd_1',
              'type': 'correction',
              'label': 'Återbetalning till resenären (din del)',
              'tripId': 'T7',
              'tripDate': '2026-12-15T10:00:00Z',
              'amount': money(-1200),
              'createdAt': '2026-12-16T10:00:00Z',
            },
          ],
          cash: 0,
          payout: 58800,
          movera: 15000,
        ),
      ]);
      await open(tester);
      final card = find.byKey(
        const ValueKey<String>('wallet-week-row-2026-12-14T00:00:00.000Z'),
      );
      await tester.ensureVisible(card);
      await tester.tap(card);
      await settle(tester);
      // New design (wall2 10): "9 trips" stands inside the Rides row; it
      // keeps its own key and check.
      String line(String k) {
        final all = textOf(tester, find.byKey(ValueKey<String>(k)));
        if (k == 'wallet-week-trips' || k != 'wallet-week-rides') return all;
        final trips = textOf(
          tester,
          find.byKey(const ValueKey<String>('wallet-week-trips')),
        );
        return all.replaceFirst(' $trips', '');
      }

      expect(line('wallet-week-other-line'), 'Övrigt −12,00 kr');
      await tester.tap(find.byKey(const ValueKey('wallet-week-other-toggle')));
      await settle(tester);
      expect(
        line('wallet-week-adj-rft_rfd_1'),
        contains('Återbetalning till resenären (din del) −12,00 kr'),
      );
      expect(line('wallet-week-total'), 'Utbetalas 588,00 kr');
    });

    testWidgets('week read fails → the list copy stays', (tester) async {
      await tester.runAsync(() => DriverLanguage.choose('en'));
      addTearDown(DriverLanguage.resetForTest);
      // The week endpoint answers 404 for a week not in its list.
      serve([weeks[0]]);
      await open(tester);
      final card = find.byKey(
        const ValueKey<String>('wallet-week-row-2026-12-07T00:00:00.000Z'),
      );
      await tester.ensureVisible(card);
      await tester.tap(card);
      await settle(tester);
      // New design (wall2 10): the amount in the hero and on the total.
      expect(find.text('229,00 kr'), findsNWidgets(2));
      expect(
        textOf(tester, find.byKey(const ValueKey('wallet-week-total'))),
        endsWith('229,00 kr'),
      );
    });
  });
}

Future<void> _shotRoute(WidgetTester tester, String name) async {
  final dir = Platform.environment['MOVERA_SHOT_DIR'];
  if (dir == null) return;
  final r = tester.renderObject<RenderRepaintBoundary>(
    find
        .ancestor(
          of: find.byType(Scaffold).last,
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final image = await r.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

class _NoGps implements DriverLocationRepository {
  @override
  Future<DriverLocation> getCurrentPosition() =>
      Completer<DriverLocation>().future;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

/// Screenshots only: real glyphs instead of the test font.
Future<void> _loadFonts() async {
  ByteData bytes(String path) =>
      ByteData.sublistView(File(path).readAsBytesSync());
  const dejavu = '/usr/share/fonts/truetype/dejavu';
  await (FontLoader('Roboto')
        ..addFont(Future.value(bytes('$dejavu/DejaVuSans.ttf')))
        ..addFont(Future.value(bytes('$dejavu/DejaVuSans-Bold.ttf'))))
      .load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            bytes(
              '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ),
          ),
        ))
        .load();
  }
}
