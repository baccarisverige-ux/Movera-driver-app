import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:movera/presentation/driver/my%20wallet/recent_payouts.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A 8: "See more payouts" stopped at the 10 newest weeks, because the
/// server's `nextCursor` was thrown away. Recent payouts reads the older
/// pages when the driver reaches the end of the list.
void main() {
  // Not URL-safe on purpose: it must arrive exactly as the server gave it.
  const cursor = 'older+/=&1';
  late LiveDriverServices live;
  late List<Uri> asked;
  late Object? firstCursor;
  late FutureOr<http.Response> Function() older;

  http.Response json(Object body, [int code = 200]) => http.Response(
    jsonEncode(body),
    code,
    headers: {'content-type': 'application/json'},
  );

  /// The week [back] weeks before 14 December 2026.
  Map<String, dynamic> week(int back, {String currency = 'SEK'}) {
    final start = DateTime.utc(2026, 12, 14 - 7 * back);
    Map<String, dynamic> money(int minor) => {
      'amountMinor': minor,
      'currency': currency,
    };
    return {
      'amount': money(100000 + back),
      'status': 'paid',
      'periodStart': start.toIso8601String(),
      'periodEnd': start.add(const Duration(days: 7)).toIso8601String(),
      'tripCount': 30,
      'breakdown': {
        'rides': money(100000 + back),
        'tips': money(0),
        'ridesAndTips': money(100000 + back),
        'cashReceived': money(0),
        'moveraGets': money(20000),
      },
      'adjustments': <Object>[],
    };
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Money.zoneCurrency = 'SEK';
    asked = [];
    firstCursor = cursor;
    // The 10th week again (a payout made between the two reads moves the
    // page), the same week in another currency, and two older weeks.
    older = () => json({
      'items': [week(9), week(9, currency: 'EUR'), week(10), week(11)],
      'nextCursor': null,
    });
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/driver/payouts/week')) {
        return json({'code': 'not_found'}, 404);
      }
      if (path.endsWith('/driver/payouts')) {
        asked.add(request.url);
        if (request.url.queryParameters.containsKey('cursor')) return older();
        return json({
          'items': [for (var i = 0; i < 10; i++) week(i)],
          'nextCursor': firstCursor,
        });
      }
      if (path.endsWith('/driver/earnings')) {
        return json({
          'currency': 'SEK',
          'currencies': ['SEK'],
          'periods': <Object>[],
        });
      }
      return json({'items': <Object>[]});
    });
    live = LiveDriverServices(
      client: client,
      origin: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
      api: ApiClient(
        client: client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: tokens,
      ),
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
  });
  tearDown(() async {
    LiveDriverServices.instance = null;
    Money.forgetZone();
    await live.dispose();
  });

  Future<void> frames(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> open(WidgetTester t, {double height = 520}) async {
    t.view.physicalSize = Size(393, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: WalletScreen()));
    await frames(t);
    await t.tap(find.byKey(const ValueKey('wallet-see-more-payouts')));
    await frames(t);
    expect(find.byType(RecentPayoutsScreen), findsOneWidget);
  }

  Future<void> toEnd(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.drag(
        find.byType(RecentPayoutsScreen),
        const Offset(0, -900),
        warnIfMissed: false,
      );
      await frames(t);
    }
  }

  final weeks = find.byWidgetPredicate((w) {
    final key = w.key;
    return key is ValueKey<String> && key.value.startsWith('payouts-week-');
  });
  List<String?> cursors() => [
    for (final uri in asked) uri.queryParameters['cursor'],
  ];

  testWidgets('the end of the list reads the older page once: 13 weeks', (
    t,
  ) async {
    await open(t);
    expect(weeks, findsNWidgets(10));
    // Nothing older is asked before the end of the list.
    expect(cursors(), [null]);
    await toEnd(t);
    expect(weeks, findsNWidgets(13));
    expect(cursors(), [null, cursor]);
    // Newest first, the older weeks after the ones already shown.
    final tops = [
      for (final e in weeks.evaluate()) t.getTopLeft(find.byWidget(e.widget)),
    ];
    expect([...tops]..sort((a, b) => a.dy.compareTo(b.dy)), tops);
    // The end again: nothing more is asked.
    await t.drag(find.byType(RecentPayoutsScreen), const Offset(0, 600));
    await frames(t);
    await toEnd(t);
    expect(cursors(), [null, cursor]);
    expect(find.byType(MoveraLoadingLine), findsNothing);
  });

  testWidgets('a week of the older page opens with every week read so far', (
    t,
  ) async {
    await open(t);
    await toEnd(t);
    await t.tap(
      find.descendant(of: weeks.last, matching: find.byType(MoveraMoneyRow)),
    );
    await frames(t);
    final page = t.widget<PayoutWeekScreen>(find.byType(PayoutWeekScreen));
    expect(page.weeks, hasLength(13));
    expect(page.index, 12);
  });

  testWidgets('a tall phone shows the end at once: the older page is read', (
    t,
  ) async {
    await open(t, height: 1600);
    expect(weeks, findsNWidgets(13));
    expect(cursors(), [null, cursor]);
  });

  testWidgets('no nextCursor: nothing more is asked', (t) async {
    firstCursor = null;
    await open(t);
    await toEnd(t);
    expect(weeks, findsNWidgets(10));
    expect(cursors(), [null]);
  });

  testWidgets('a quiet loading line while the older page is read', (t) async {
    final answer = Completer<http.Response>();
    older = () => answer.future;
    await open(t);
    await toEnd(t);
    expect(find.byType(MoveraLoadingLine), findsOneWidget);
    expect(weeks, findsNWidgets(10));
    expect(cursors(), [null, cursor]);
    answer.complete(json({'items': <Object>[], 'nextCursor': null}));
    await frames(t);
    expect(find.byType(MoveraLoadingLine), findsNothing);
    expect(weeks, findsNWidgets(10));
  });

  testWidgets('a failed read keeps the 10 weeks and shows Retry', (t) async {
    final good = older;
    older = () => json({'code': 'internal'}, 500);
    await open(t);
    await toEnd(t);
    expect(weeks, findsNWidgets(10));
    expect(find.text(tr.walletLiveUnavailable), findsOneWidget);
    expect(find.text(tr.retry), findsOneWidget);
    // Only Retry asks again, not the scrolling.
    final before = asked.length;
    await toEnd(t);
    expect(asked, hasLength(before));
    older = good;
    await t.tap(find.text(tr.retry));
    await frames(t);
    expect(weeks, findsNWidgets(13));
    expect(find.text(tr.walletLiveUnavailable), findsNothing);
    expect(asked, hasLength(before + 1));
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
