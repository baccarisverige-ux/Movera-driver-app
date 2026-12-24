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
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/account/fleet_actions.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:movera/widgets/movera_page.dart';

/// Server #444: a fleet's driver is not paid himself, and a driver who left
/// a fleet with money earned there has his payouts paused
/// (`payoutPause { reason }`, optional). The app promised weekly payouts, a
/// date and "all of it is paid out when you add your bank". Words: Fable 3,
/// 2026-12-22.
const _words = {
  'en': (
    toFleet: "The money from your card rides goes to your fleet.",
    named: "The money from your card rides goes to your fleet, Nord AB.",
    left:
        "Your payouts are paused. You are no longer in the fleet. The money from your card rides there goes to the fleet, and Movera is checking it first. Questions? Contact Movera support.",
    paused: "Your payouts are paused. Contact Movera support.",
    leave:
        "Leave Nord AB? The money from your card rides here stays with the fleet. If a payout is still open, your payouts are paused until Movera has checked it. To join another fleet you need a new code.",
    under: "You drive for a fleet",
  ),
  'sv': (
    toFleet: "Pengarna från dina kortresor går till ditt åkeri.",
    named: "Pengarna från dina kortresor går till ditt åkeri, Nord AB.",
    left:
        "Dina utbetalningar är pausade. Du är inte längre med i åkeriet. Pengarna från dina kortresor där går till åkeriet, och Movera kontrollerar det först. Frågor? Kontakta Movera support.",
    paused: "Dina utbetalningar är pausade. Kontakta Movera support.",
    leave:
        "Lämna Nord AB? Pengarna från dina kortresor här stannar hos åkeriet. Om en utbetalning fortfarande är öppen pausas dina utbetalningar tills Movera har kontrollerat den. För att gå med i ett annat åkeri behöver du en ny kod.",
    under: "Du kör för ett åkeri",
  ),
  'fr': (
    toFleet: "L'argent de vos courses par carte revient à votre flotte.",
    named: "L'argent de vos courses par carte revient à votre flotte, Nord AB.",
    left:
        "Vos versements sont suspendus. Vous ne faites plus partie de la flotte. L'argent de vos courses par carte dans cette flotte revient à la flotte, et Movera le vérifie d'abord. Des questions ? Contactez l'assistance Movera.",
    paused: "Vos versements sont suspendus. Contactez l'assistance Movera.",
    leave:
        "Quitter Nord AB ? L'argent de vos courses par carte ici reste à la flotte. Si un versement est encore en cours, vos versements sont suspendus jusqu'à ce que Movera l'ait vérifié. Pour rejoindre une autre flotte, il vous faut un nouveau code.",
    under: "Vous conduisez pour une flotte",
  ),
};

/// The server's answers of one test.
class _Server {
  String status = 'active';
  int held = 0;
  String? pause;
  Object? bankHold;
  bool accountDown = false;

  Map<String, dynamic> profile = {};

  /// A date in both answers: also from a server that still sends one.
  bool date = true;

  http.Response answer(http.Request request) {
    Object? body;
    final path = request.url.path;
    if (path.endsWith('/driver/payout-account')) {
      if (accountDown) return http.Response('{}', 500);
      body = {
        'status': status,
        'heldBalance': {'amountMinor': held, 'currency': 'SEK'},
        'nextPayoutAt': date ? '2026-12-28T07:00:00Z' : null,
        if (pause != null) 'payoutPause': {'reason': pause},
        if (bankHold != null) 'bankHold': bankHold,
      };
    } else if (path.endsWith('/driver/payouts')) {
      body = {
        'items': <Object>[],
        'nextCursor': null,
        if (date) 'nextPayoutLocal': '2026-12-28T08:00',
      };
    } else if (path.endsWith('/driver/earnings')) {
      body = {
        'currency': 'SEK',
        'currencies': ['SEK'],
        'periods': <Object>[],
      };
    } else if (!path.contains('fleet')) {
      body = profile;
    } else {
      body = {
        'fleet': {
          'fleetId': 'flt_1',
          'name': 'Nord AB',
          'country': 'SE',
          'ownerDriverId': 'drv_9',
          'ownerName': 'Eva Nord',
          'status': 'approved',
          'driverCount': 1,
          'vehicleCount': 0,
          'version': 3,
        },
        'drivers': <Object>[],
        'vehicles': <Object>[],
        'invitations': <Object>[],
      };
    }
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

class _NoGps implements DriverLocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['PAUSE_SHOTS'];
  if (dir == null) return;
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await loader.load();
}

Finder _key(String key) => find.byKey(ValueKey<String>(key));

void main() {
  LiveDriverServices? live;
  late _Server server;

  setUpAll(_fonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = _Server();
  });
  tearDown(() async {
    DriverAppTexts.reset();
    LiveDriverServices.instance = null;
    Money.forgetZone();
    await live?.dispose();
    live = null;
  });

  /// [role]: his place in the fleet on the phone's profile; null: no fleet.
  Future<void> open(
    WidgetTester t,
    Widget Function(DriverAccountSession) page, {
    String? role,
    String type = 'driver',
    String fleetName = 'Nord AB',
    double text = 1,
    Size size = const Size(390, 844),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final client = MockClient((r) async => server.answer(r));
    final origin = Uri.parse('https://api.test.movera.se');
    final api = ApiClient(client: client, baseUri: origin, tokens: tokens);
    await live?.dispose();
    LiveDriverServices.instance = live = LiveDriverServices(
      client: client,
      origin: origin,
      tokens: tokens,
      api: api,
      location: _NoGps(),
    );
    final account = DriverAccountSession(
      repository: DriverAccountRepository(api),
    );
    server.profile = {
      'driverId': 'drv_1',
      'version': 1,
      'firstName': 'Nils',
      'accountType': type,
      if (role != null) ...{
        'fleet': {
          'fleetId': 'flt_1',
          'name': fleetName,
          'role': role,
          'status': 'approved',
        },
        'payoutTo': type == 'fleet' ? 'self' : 'fleet',
      },
    };
    account.replace(DriverAccount.fromJson(server.profile));
    final session = DriverSessionController();
    addTearDown(session.dispose);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      DriverRuntimeScope(
        session: session,
        homeBuilder: () => const SizedBox(),
        account: account,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(text)),
            child: child!,
          ),
          home: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => page(account),
          ),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Widget bank(DriverAccountSession _) => const MyBank();
  Widget wallet(DriverAccountSession _) => const WalletScreen();
  Widget fleet(DriverAccountSession a) => MyFleetScreen(account: a);

  void noPromise() {
    for (final words in const [
      'paid every week',
      'Next payout',
      'December',
      'Dec',
      'No automatic payout',
      'Payout date is not available',
      'all of it is paid out',
      'Waiting for you',
      'Add bank to get paid',
    ]) {
      expect(find.textContaining(words), findsNothing, reason: words);
    }
  }

  void noFleetMoney() {
    for (final words in const ['card rides goes', 'card rides there']) {
      expect(find.textContaining(words), findsNothing, reason: words);
    }
  }

  for (final (page, name) in [(bank, 'My bank'), (wallet, 'Wallet')]) {
    for (final status in const ['active', 'none']) {
      testWidgets(
        '$name, bank $status, a fleet\'s driver: who gets the money',
        (t) async {
          server
            ..status = status
            ..held = 12000;
          await open(t, page, role: 'member');
          expect(find.text(_words['en']!.named), findsOneWidget);
          expect(
            find.textContaining(_words['en']!.under),
            name == 'My bank' ? findsOneWidget : findsNothing,
          );
          noPromise();
          await _shot(t, '$name-fleet-$status');
          await open(t, page, role: 'member', fleetName: '');
          expect(find.text(_words['en']!.toFleet), findsOneWidget);
        },
      );

      testWidgets('$name, bank $status, paused: why, and no date', (t) async {
        server
          ..status = status
          ..held = 12000
          ..pause = 'left_company';
        await open(t, page);
        expect(find.text(_words['en']!.left), findsOneWidget);
        noPromise();
        await _shot(t, '$name-left-$status');
        for (final reason in const ['admin', 'a_new_one']) {
          server.pause = reason;
          await open(t, page);
          expect(find.text(_words['en']!.paused), findsOneWidget);
          noPromise();
        }
        await _shot(t, '$name-admin-$status');
      });
    }

    testWidgets('$name: a pause wins over the end of a bank change', (t) async {
      server
        ..pause = 'admin'
        ..bankHold = {'until': '2026-12-25T10:00:00Z', 'newLast4': '1234'};
      await open(t, page);
      expect(find.text(_words['en']!.paused), findsOneWidget);
      expect(_key('payout-bank-hold'), findsNothing);
      noPromise();
    });

    testWidgets('$name: a new fleet, still paused for the old one', (t) async {
      server.pause = 'left_company';
      await open(t, page, role: 'member');
      expect(find.text(_words['en']!.named), findsOneWidget);
      expect(find.text(_words['en']!.left), findsOneWidget);
      noPromise();
    });

    testWidgets('$name: a fleet owner never reads the money sentences', (
      t,
    ) async {
      for (final type in const ['fleet', 'driver']) {
        server.pause = null;
        await open(t, page, role: 'owner', type: type);
        noFleetMoney();
        expect(find.textContaining('Next payout'), findsOneWidget);
        server.pause = 'left_company';
        await open(t, page, role: 'owner', type: type);
        noFleetMoney();
        expect(find.text(_words['en']!.paused), findsOneWidget);
      }
    });

    testWidgets('$name: no pause sent, no fleet: as before', (t) async {
      await open(t, page);
      noFleetMoney();
      expect(_key('payout-paused'), findsNothing);
      expect(find.textContaining('Next payout'), findsOneWidget);
    });

    for (final MapEntry(key: language, value: w) in _words.entries) {
      testWidgets('$name fits 320 with the largest text ($language)', (
        t,
      ) async {
        for (final (pause, role, words) in [
          ('left_company', null, w.left),
          ('admin', null, w.paused),
          (null, 'member', w.named),
        ]) {
          DriverAppTexts.language = language;
          server.pause = pause;
          await open(
            t,
            page,
            role: role,
            text: 3.12,
            size: const Size(320, 568),
          );
          final text = find.text(words);
          expect(text, findsOneWidget);
          await t.ensureVisible(text);
          await t.pump();
          final box = t.getRect(text);
          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(320));
          expect(
            t
                .renderObject<RenderParagraph>(
                  find.descendant(of: text, matching: find.byType(RichText)),
                )
                .didExceedMaxLines,
            isFalse,
          );
          expect(t.takeException(), isNull);
          await _shot(t, '$name-$language-${pause ?? 'fleet'}-largest');
          // The page scrolls to its very end: the last line can be read.
          final scroll = find.byType(Scrollable).first;
          final position = t.state<ScrollableState>(scroll).position;
          position.jumpTo(position.maxScrollExtent);
          await t.pump();
          position.jumpTo(position.maxScrollExtent);
          await t.pump();
          expect(position.extentAfter, 0);
          final view = t.getRect(scroll);
          expect(view.bottom, lessThanOrEqualTo(568));
          expect(t.getRect(text).bottom, lessThanOrEqualTo(view.bottom));
          expect(t.takeException(), isNull);
        }
      });
    }
  }

  testWidgets('Wallet: the account read fails: the strip as before', (t) async {
    server.accountDown = true;
    await open(t, wallet);
    expect(_key('payout-paused'), findsNothing);
    expect(find.textContaining('Next payout'), findsOneWidget);
  });

  for (final MapEntry(key: language, value: w) in _words.entries) {
    testWidgets('Leave: what happens to his money ($language)', (t) async {
      DriverAppTexts.language = language;
      await open(t, fleet, role: 'member');
      await t.scrollUntilVisible(
        _key('fleet-leave'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pump();
      await t.tap(_key('fleet-leave'));
      await t.pumpAndSettle();
      expect(find.text(w.leave), findsOneWidget);
      await _shot(t, 'leave-$language');

      // The question alone: at this size the page behind it has its own
      // overflow, which was there before.
      await open(
        t,
        (_) => Builder(
          builder: (context) => TextButton(
            onPressed: () => confirmAccountAction(
              context,
              question: tr.fleetLeaveQ('Nord AB'),
              yes: tr.fleetLeave,
            ),
            child: const Text('ask'),
          ),
        ),
        text: 3.12,
        size: const Size(320, 568),
      );
      await t.tap(find.text('ask'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final text = find.text(w.leave);
      // Every line is there: the text keeps its full height and scrolls.
      final paragraph = t.renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)),
      );
      expect(
        paragraph.size.height,
        closeTo(paragraph.getMaxIntrinsicHeight(paragraph.size.width), 1),
      );
      expect(t.getRect(text).right, lessThanOrEqualTo(320));
      await _shot(t, 'leave-$language-largest');
      final view = find.descendant(
        of: find.byType(MoveraSheet),
        matching: find.byType(SingleChildScrollView),
      );
      expect(t.getRect(text).bottom, greaterThan(t.getRect(view).bottom));
      await t.drag(view, const Offset(0, -3000));
      await t.pumpAndSettle();
      // The thousandth is the rounding of the sum of the heights.
      expect(
        t.getRect(text).bottom,
        lessThanOrEqualTo(t.getRect(view).bottom + .001),
      );
      await _shot(t, 'leave-$language-largest-end');
      await t.tap(find.byType(MoveraButton).last);
      await t.pumpAndSettle();
      expect(text, findsNothing);
    });
  }

  testWidgets('My fleet: the owner has no Leave and no such question', (
    t,
  ) async {
    await open(
      t,
      fleet,
      role: 'owner',
      type: 'fleet',
      size: const Size(390, 1800),
    );
    expect(find.textContaining('Nord AB'), findsWidgets);
    expect(_key('fleet-leave'), findsNothing);
    noFleetMoney();
  });
}
