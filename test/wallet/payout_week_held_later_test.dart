import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/payout_breakdown.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// movera-contracts #255 ("Held, sent later"): `PayoutBreakdown.held?:
/// { amount, state: held | sent }` = the part of a paid payout's card
/// transfer held out (an open dispute or money not yet settled) and sent
/// in a later transfer. `held`: some is still held (amount = still held);
/// `sent`: all of it went out later (amount = sent later). Absent when
/// nothing was held. What he gets (`DriverPayout.toBePaid`, "Paid out")
/// also takes off `held.amount` while the state is `held`, so it matches
/// the bank. The week detail says it on a line: "Held, sent later:
/// {amount}" / "Sent later: {amount}". The `payout_sent` notice may carry
/// `data.held` with a body naming it: the body is shown as the server
/// sent it.
///
/// The REAL flow: Wallet reads GET /driver/payouts, the driver opens the
/// week (GET /driver/payouts/week).
void main() {
  LiveDriverServices? live;
  Map<String, dynamic> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };

  // Payout.amount = ridesAndTips 530 − cash 30 = 500 kr; 40 kr of its
  // card transfer held out (state held) or sent later (state sent).
  Map<String, dynamic> week({String? held}) => {
    'payoutId': 'PY-3',
    'driverId': 'D1',
    'amount': money(50000),
    'status': 'paid',
    'periodStart': '2026-12-07T00:00:00Z',
    'periodEnd': '2026-12-14T00:00:00Z',
    'createdAt': '2026-12-14T01:00:00Z',
    'source': 'weekly',
    'tripCount': 5,
    'lines': [],
    'summary': {'driverGets': money(53000), 'moveraGets': money(8000)},
    'breakdown': {
      'rides': money(50000),
      'tips': money(3000),
      'ridesAndTips': money(53000),
      'cashReceived': money(3000),
      'held': ?(held == null ? null : {'amount': money(4000), 'state': held}),
      'moveraGets': money(8000),
    },
    'adjustments': [],
    'paidAt': '2026-12-15T07:00:00Z',
  };

  void serve(Map<String, dynamic> item) {
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    http.Response json(Object body, [int code = 200]) => http.Response(
      jsonEncode(body),
      code,
      headers: {'content-type': 'application/json'},
    );
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/driver/payouts/week')) return json(item);
      if (path.endsWith('/driver/payouts')) {
        return json({
          'items': [item],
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
    await live?.dispose();
    live = null;
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  String textOf(WidgetTester tester, Finder f) {
    expect(f, findsOneWidget);
    return tester
        .widgetList<Text>(
          find.descendant(of: f, matching: find.byType(Text), matchRoot: true),
        )
        .map((t) => t.data ?? t.textSpan!.toPlainText())
        .join(' ');
  }

  test('breakdown.held is read; "Paid out" takes it off only while held', () {
    final held = DriverPayout.tryParse(week(held: 'held'))!;
    expect(held.breakdown!.held!.state, PayoutHeldState.held);
    expect(held.breakdown!.held!.amount.minorUnits, 4000);
    expect(held.toBePaid.minorUnits, 46000);
    final sent = DriverPayout.tryParse(week(held: 'sent'))!;
    expect(sent.breakdown!.held!.state, PayoutHeldState.sent);
    expect(sent.toBePaid.minorUnits, 50000);
    final none = DriverPayout.tryParse(week())!;
    expect(none.breakdown!.held, isNull);
    expect(none.toBePaid.minorUnits, 50000);
    // An unknown state is not guessed.
    expect(
      PayoutHeld.tryParse({'amount': money(4000), 'state': 'lost'}),
      isNull,
    );
  });

  for (final (lang, state, line, gets) in [
    ('en', 'held', 'Held, sent later: ', 46000),
    ('en', 'sent', 'Sent later: ', 50000),
    ('sv', 'held', 'Hålls kvar, skickas senare: ', 46000),
    ('sv', 'sent', 'Skickat senare: ', 50000),
    ('fr', 'held', 'Retenu, envoyé plus tard : ', 46000),
    ('fr', 'sent', 'Envoyé plus tard : ', 50000),
  ]) {
    testWidgets('real flow ($lang): a paid week whose transfer was $state '
        'shows "$line{amount}" and what reached the bank', (tester) async {
      await tester.runAsync(() => DriverLanguage.choose(lang));
      addTearDown(DriverLanguage.resetForTest);
      serve(week(held: state));
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(390 * 2, 1600 * 2);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: WalletScreen()));
      await settle(tester);
      final title = switch (lang) {
        'sv' => 'Utbetalt',
        'fr' => null,
        _ => 'Paid out',
      };
      final shown = Money(minorUnits: gets, currency: 'SEK').formatted;
      final card = find.byKey(
        const ValueKey<String>('wallet-week-row-2026-12-07T00:00:00.000Z'),
      );
      final cardText = textOf(
        tester,
        find.descendant(
          of: card,
          matching: find.byKey(const ValueKey<String>('wallet-week-payout')),
        ),
      );
      // New design (wwal7): the row shows the amount and its status word.
      expect(cardText, shown);
      expect(
        find.descendant(
          of: card,
          matching: find.byKey(const ValueKey<String>('wallet-week-status')),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(card);
      await tester.tap(card);
      await settle(tester);
      final total = textOf(
        tester,
        find.byKey(const ValueKey<String>('wallet-week-total')),
      );
      // The same amount as the row; the week page keeps its title.
      expect(total, endsWith(' $cardText'));
      if (title != null) expect(total, '$title $shown');
      final amount = const Money(minorUnits: 4000, currency: 'SEK').formatted;
      expect(
        textOf(tester, find.byKey(const ValueKey<String>('wallet-week-held'))),
        '$line$amount',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    });
  }

  testWidgets('real flow: a week with nothing held has no held line', (
    tester,
  ) async {
    await tester.runAsync(() => DriverLanguage.choose('en'));
    addTearDown(DriverLanguage.resetForTest);
    serve(week());
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(390 * 2, 1600 * 2);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: WalletScreen()));
    await settle(tester);
    final card = find.byKey(
      const ValueKey<String>('wallet-week-row-2026-12-07T00:00:00.000Z'),
    );
    await tester.ensureVisible(card);
    await tester.tap(card);
    await settle(tester);
    expect(find.byKey(const ValueKey<String>('wallet-week-total')), findsOne);
    expect(
      find.byKey(const ValueKey<String>('wallet-week-held')),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
  });

  test('payout_sent with data.held: the body is shown as the server sent '
      'it, never put together on the phone', () {
    const body =
        'Vi har skickat 460,00 kr till ditt bankkonto. 40,00 kr hålls kvar '
        'och skickas senare.';
    final notice = ServerNotification.fromJson({
      'notificationId': 'n-held',
      'kind': 'payout_sent',
      'title': 'Utbetalning skickad',
      'body': body,
      'at': '2026-12-15T07:00:00Z',
      'read': false,
      'group': 'money',
      'data': {'held': money(4000)},
    });
    expect(notice.group, NoticeGroup.money);
    final tile = NoticeTileData.server(notice);
    expect(tile.title, 'Utbetalning skickad');
    expect(tile.body, body);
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
