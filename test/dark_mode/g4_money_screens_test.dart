import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/live/live_income_statement.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/earning%20stats/earning_stats.dart';
import 'package:movera/presentation/driver/my%20bank/add%20new%20account/add_new_account.dart';
import 'package:movera/presentation/driver/my%20bank/bank_details_form.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:movera/presentation/driver/my%20wallet/recent_payouts.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:movera/presentation/driver/my%20wallet/year_statement.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_money_colours.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bank_details/bank_fake_server.dart';
import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';

/// Dark mode G4 (plan DARK-MODE-DRIVER-PLAN-2026-12-30): earnings, payouts,
/// wallet and bank read in light AND dark, with the app's own two themes.
/// Only colours moved: every amount, word and handler is as before (their
/// own tests, unchanged, say so).
void main() {
  setUpAll(() async {
    await loadDesignFonts();
    // Pictures only (as G1): the app's own text (Roboto) in Inter, so the
    // owner sees words, not the test font's boxes.
    if (Platform.environment['DARK_SHOTS'] != null) {
      final roboto = FontLoader('Roboto');
      for (final w in ['400', '500', '600']) {
        roboto.addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await roboto.load();
      // Earning stats asks Google Fonts for Poppins (family "Poppins_<w>").
      for (final (w, file) in const [
        ('regular', '400'),
        ('500', '500'),
        ('600', '600'),
        ('700', '600'),
      ]) {
        await (FontLoader('Poppins_$w')..addFont(
              Future.value(
                ByteData.sublistView(
                  File('assets/fonts/inter/Inter-$file.ttf').readAsBytesSync(),
                ),
              ),
            ))
            .load();
      }
    }
  });

  Map<String, Object?> money(int minor) => BankServer.money(minor);

  Map<String, Object?> week(
    String start,
    String end, {
    required int payout,
    bool paid = true,
    int? other,
  }) => {
    'payoutId': 'PY-$start',
    'driverId': 'D1',
    'amount': money(payout),
    'status': paid ? 'paid' : 'pending',
    'periodStart': '${start}T00:00:00Z',
    'periodEnd': '${end}T00:00:00Z',
    'createdAt': '${end}T01:00:00Z',
    'source': 'weekly',
    'tripCount': 30,
    'lines': <Object>[],
    'breakdown': {
      'rides': money(payout),
      'tips': money(0),
      'ridesAndTips': money(payout),
      'other': ?(other == null ? null : money(other)),
      'cashReceived': money(0),
      'moveraGets': money(payout ~/ 5),
    },
    'adjustments': <Object>[],
    if (paid) 'paidAt': '${end}T07:00:00Z',
  };

  final weeks = [
    week('2026-12-14', '2026-12-21', payout: 621500, paid: false),
    week('2026-12-07', '2026-12-14', payout: 590400, other: -6000),
    week('2026-11-30', '2026-12-07', payout: 450225),
  ];

  late BankServer server;
  Map<String, Object?> account = {};
  final now = DateTime.now().toUtc();

  Future<http.Response> answer(http.Request r) async {
    final path = r.url.path;
    http.Response json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );
    if (path.endsWith('/driver/payouts/week')) {
      return http.Response('{"code":"x"}', 404);
    }
    if (path.endsWith('/driver/payouts')) {
      return json({
        'items': weeks,
        'nextCursor': null,
        'nextPayoutLocal': '2026-12-28T08:00',
      });
    }
    if (path.endsWith('/driver/payout-account') && account.isNotEmpty) {
      return json(account);
    }
    if (path.endsWith('/driver/earnings')) {
      return json({
        'driverId': 'D1',
        'period': 'week',
        'currency': 'SEK',
        'currencies': ['SEK'],
        'periods': [
          {
            'periodStart': now
                .subtract(const Duration(days: 2))
                .toIso8601String(),
            'periodEnd': now.add(const Duration(days: 5)).toIso8601String(),
            'tripCount': 3,
            'gross': money(600000),
            'commission': money(114000),
            'tips': money(0),
            'adjustments': money(0),
            'cashCollected': money(124000),
            'net': money(486000),
          },
        ],
        'moveraBalance': {
          'owedToMovera': money(24800),
          'moveraOwesYou': money(0),
        },
      });
    }
    return server.answer(r);
  }

  void serve() {
    final client = MockClient(answer);
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final origin = Uri.parse('https://api.test.movera.se');
    final live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: ApiClient(client: client, baseUri: origin, tokens: tokens),
      location: _NoGps(),
    );
    LiveDriverServices.instance = live;
    addTearDown(() async {
      LiveDriverServices.instance = null;
      await live.dispose();
    });
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
    Money.zoneCurrency = 'SEK';
    server = BankServer();
    account = {};
    bankZone({'mode': 'stripe'});
  });
  tearDown(() {
    Money.forgetZone();
    bankZone({'mode': 'stripe'});
  });

  Future<void> settle(WidgetTester t) async {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  /// Pictures for the owner when DARK_SHOTS is set to a folder (never CI).
  final shots = Platform.environment['DARK_SHOTS'];

  /// Dark reads (4.5:1, icons 3:1). Light is today exactly (Fable 2026-12-30,
  /// answer (a)): a text that reads below that TODAY is named in
  /// [lightToday] with its ratio, for light only ("light as it is today;
  /// owner decides"); a new light failure is still red. [darkToo]: the two
  /// named exceptions that are drawn the same in both modes.
  /// [bothModes]: the status pill (see [pillWords]).
  Future<void> readable(
    WidgetTester t,
    Widget page, {
    required String shot,
    Map<String, String> lightToday = const {},
    Map<String, String> darkToo = const {},
    Set<String> bothModes = const {},
    Size size = const Size(393, 1400),
  }) async {
    serve();
    final issues = <ContrastIssue>[];
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      issues.addAll(
        await contrastIssuesIn(
          t,
          (_) => page,
          mode: mode,
          light: moveraLightTheme(),
          dark: moveraDarkTheme(),
          size: size,
          settle: settle,
        ),
      );
      await _shot(t, shots, '$shot-${mode.name}');
    }
    final unexpected = [
      for (final i in issues)
        if (!bothModes.contains(i.text) &&
            !darkToo.containsKey(i.text) &&
            (i.mode == ThemeMode.dark || !lightToday.containsKey(i.text)))
          i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  // The two named dark exceptions (Fable 2026-12-30).
  const blueButton =
      'white on the brand blue kit button, the same in both '
      'modes (3.39:1 today)';
  const chevron = 'decoration, not information (a chevron glyph)';
  const today = 'light as it is today; owner decides';

  testWidgets('Wallet', (t) async {
    await readable(
      t,
      const WalletScreen(),
      shot: 'g4-wallet',
      lightToday: {
        'Settled in your next payout.': '4.19:1 (777C86 on white) $today',
        'No payout account connected': '4.19:1 (777C86 on white) $today',
        'Waiting': '4.06:1 (B0700B on white) $today',
        'Paid': '4.05:1 (2F8F55 on white) $today',
      },
      darkToo: {'See more payouts': blueButton},
    );
  });

  testWidgets('Recent payouts', (t) async {
    await readable(
      t,
      RecentPayoutsScreen(
        items: [for (final w in weeks) DriverPayout.tryParse(w)!],
      ),
      shot: 'g4-payouts',
      lightToday: {
        '14 Dec': '4.19:1 (777C86 on white) $today',
        '7 Dec': '4.19:1 (777C86 on white) $today',
        'Waiting': '4.06:1 (B0700B on white) $today',
        'Paid': '4.05:1 (2F8F55 on white) $today',
      },
    );
  });

  testWidgets('Payout week (paid, with Other)', (t) async {
    await readable(
      t,
      PayoutWeekScreen(
        weeks: [for (final w in weeks) DriverPayout.tryParse(w)!],
        index: 1,
      ),
      shot: 'g4-payout-week-paid',
      lightToday: {
        'Paid out': '4.19:1 (777C86 on white) $today',
        'Sent to your bank account 14 Dec.': '4.19:1 (777C86 on white) $today',
        '30 trips': '4.19:1 (777C86 on white) $today',
        'Paid 14 Dec': '4.05:1 (2F8F55 on white) $today',
      },
    );
  });

  testWidgets('Payout week (waiting)', (t) async {
    await readable(
      t,
      PayoutWeekScreen(
        weeks: [for (final w in weeks) DriverPayout.tryParse(w)!],
        index: 0,
      ),
      shot: 'g4-payout-week-waiting',
      lightToday: {
        'To be paid': '4.19:1 (777C86 on white) $today',
        '30 trips': '4.19:1 (777C86 on white) $today',
        'Waiting': '4.06:1 (B0700B on white) $today',
      },
    );
  });

  testWidgets('Year statement', (t) async {
    await readable(
      t,
      YearStatementScreen(
        source: LiveIncomeStatement(api: _statementApi()),
        now: DateTime(2027, 2, 1),
      ),
      shot: 'g4-year-statement',
      lightToday: {
        '1024 rides': '4.19:1 (777C86 on white) $today',
        '182 450,00 kr · 1024 rides': '4.19:1 (777C86 on white) $today',
      },
      darkToo: {'Share': blueButton, 'icon U+E246': chevron},
    );
  });

  for (final status in ['none', 'active']) {
    testWidgets('My bank, Stripe zone ($status)', (t) async {
      account = {
        'status': status,
        'heldBalance': money(status == 'none' ? 124050 : 0),
        'nextPayoutAt': status == 'none' ? null : '2026-12-28T08:00:00Z',
      };
      await readable(
        t,
        const MyBank(),
        shot: 'g4-bank-stripe-$status',
        lightToday: {tr.payoutAddBankBody: '4.19:1 (777C86 on white) $today'},
        darkToo: {'Add bank': blueButton},
      );
    });
  }

  // The pause box, both forms: a bank change (PayoutBankHoldLine) and
  // Movera's pause (PayoutPauseLine).
  for (final (name, more) in [
    (
      'bank-hold',
      <String, Object?>{
        'bankHold': {'until': '2027-01-19T10:00:00.000Z', 'newLast4': '2222'},
      },
    ),
    (
      'paused',
      <String, Object?>{
        'payoutPause': {'reason': 'left_company'},
      },
    ),
  ]) {
    testWidgets('My bank, payouts paused ($name)', (t) async {
      account = {
        'status': 'active',
        'heldBalance': money(0),
        'nextPayoutAt': '2027-01-25T08:00:00Z',
        ...more,
      };
      await readable(t, const MyBank(), shot: 'g4-bank-$name');
      final key = name == 'paused' ? 'payout-paused' : 'payout-bank-hold';
      expect(find.byKey(ValueKey<String>(key)), findsOneWidget);
    });
  }

  test('the payout chips: their words read on their ground, both modes', () {
    for (final c in [MoneyColours.light, MoneyColours.dark]) {
      expect(
        contrastRatio(c.paidChipText, c.paidChip),
        greaterThanOrEqualTo(minimumContrast),
      );
      expect(
        contrastRatio(c.payoutSubtle, c.payoutTile),
        greaterThanOrEqualTo(minimumContrast),
      );
      expect(
        contrastRatio(c.pauseText, c.pauseGround),
        greaterThanOrEqualTo(minimumContrast),
      );
    }
  });

  for (final state in ['none', 'in_review', 'refused', 'approved']) {
    testWidgets('My bank, typed zone ($state)', (t) async {
      bankZone(typedZone);
      server.bank = {
        'state': state,
        'status': state == 'none' ? 'none' : 'saved',
        if (state != 'none') ...{'last4': '7466', 'bankName': 'SEB'},
        'waitingPayouts': [money(50000)],
      };
      await readable(
        t,
        const MyBank(),
        shot: 'g4-bank-typed-$state',
        // The ring falls outside the 1 px padded pill onto the page; the
        // pill's words are measured on their own ground below.
        bothModes: pillWords,
      );
    });
  }

  test('the bank status pill: white words read on each ground, both modes', () {
    for (final c in [MoneyColours.light, MoneyColours.dark]) {
      for (final ground in [c.bankStatusPillGrey, c.bankStatusPillRed]) {
        expect(
          contrastRatio(c.onPill, ground),
          greaterThanOrEqualTo(minimumContrast),
          reason: 'white on $ground',
        );
      }
    }
  });

  testWidgets('Bank details form', (t) async {
    bankZone(typedZone);
    await readable(
      t,
      BankDetailsForm(save: (_, _) async {}),
      shot: 'g4-bank-form',
      darkToo: {'Save details': blueButton},
    );
  });

  testWidgets('Add bank account', (t) async {
    const muted = '3.15:1 (8A9390 on white) $today';
    const hint = '1.96:1 (B4BBB8 on white) $today';
    await readable(
      t,
      const AddNewAccount(),
      shot: 'g4-add-bank',
      lightToday: {
        'International': '2.84:1 (8A9390 on F2F3F3) $today',
        'ACCOUNT': muted,
        'Holder': muted,
        'Bank': muted,
        'Clearing': muted,
        'Account': muted,
        'The bank is found from the clearing number.': muted,
        'Demo: account not saved or sent to a bank': muted,
        'Full name': hint,
        '—': hint,
        '8327-9': hint,
        '123 456 789-0': hint,
      },
    );
  });

  testWidgets('Earning stats', (t) async {
    const second = '3.19:1 (909090 on white) $today';
    const label = '2.52:1 (A3A3A3 on white) $today';
    // The old screen sizes itself with ScreenUtil, as the app does. Its
    // rides are sample data (not part of G4).
    await readable(
      t,
      ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, _) => const EarningStatsScreen(),
      ),
      shot: 'g4-earning-stats',
      lightToday: {
        'Movera demo': second,
        '-': second,
        'Sample distance': second,
        '—': second,
        'Sample': second,
        'Pickup from': label,
        'Drop off location': label,
      },
    );
  });
}

/// The words of the bank row's status pill.
const pillWords = {'Needed', 'In review', 'Rejected', 'Approved'};

/// The picture of the whole pumped app (the outer RepaintBoundary).
Future<void> _shot(WidgetTester t, String? dir, String name) async {
  if (dir == null) return;
  final render = t.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await t.runAsync(() async {
    final image = await render.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

ApiClient _statementApi() {
  Map<String, Object?> m(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };
  Map<String, Object?> totals() => {
    'rides': 1024,
    'grossFares': m(22130000),
    'tips': m(321000),
    'bonuses': m(220000),
    'adjustments': m(0),
    'pickupPay': m(0),
    'feeShare': m(0),
    'moveraCommission': m(4426000),
    'moveraFees': m(0),
    'netEarnings': m(18245000),
    'cashCollectedByDriver': m(1840000),
    'paidOutByMovera': m(16405000),
  };
  return ApiClient(
    client: MockClient((request) async {
      final year = int.parse(request.url.queryParameters['year']!);
      return http.Response(
        jsonEncode({
          'year': year,
          'detail': request.url.queryParameters['detail'],
          'items': [
            {
              'kind': 'driver',
              'payeeId': 'drv_1',
              'name': 'Test Driver',
              'orgNumber': null,
              'address': null,
              'country': 'SE',
              'currency': 'SEK',
              'bank': null,
              'driverIds': ['drv_1'],
              ...totals(),
              'quarters': [
                {'quarter': 4, ...totals()},
              ],
              'months': [
                {'month': '$year-12', ...totals(), 'days': <Object>[]},
              ],
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );
}

class _NoGps implements DriverLocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
