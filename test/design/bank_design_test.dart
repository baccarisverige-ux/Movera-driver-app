import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bank_details/bank_fake_server.dart';
import 'rides_b_harness.dart';

/// The driver's bank page as the owner approved it (driver-bank-14 and 11),
/// in three languages, at normal and at large text, also on a narrow phone:
/// nothing runs over, and its pictures when DESIGN_SHOTS is set.
void main() {
  setUpAll(() async {
    await loadDesignFonts();
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/inter/Inter-700.ttf'))).load();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    bankZone(typedZone);
  });
  tearDown(() {
    bankZone({'mode': 'stripe'});
    DriverAppTexts.language = 'en';
  });

  Future<GlobalKey> open(
    WidgetTester t,
    BankServer server,
    Widget page, {
    required double scale,
    required double width,
    Map<String, Object?>? profile,
  }) async {
    final key = GlobalKey();
    await openBank(
      t,
      server,
      page,
      profile: profile,
      size: Size(width, 852),
      around: (app) => RepaintBoundary(
        key: key,
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQueryData(
              size: Size(width, 852),
              textScaler: TextScaler.linear(scale),
              padding: const EdgeInsets.only(top: 59, bottom: 34),
              viewPadding: const EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: app,
          ),
        ),
      ),
    );
    return key;
  }

  BankServer server(String state) => BankServer()
    ..bank = {
      'state': state,
      if (state != 'none') ...{'last4': '7466', 'bankName': 'SEB'},
      'waitingPayouts': [BankServer.money(50000)],
    }
    ..nextPayoutLocal = state == 'approved' ? '2026-12-29T08:00' : null
    ..weeks = [
      BankServer.week('2026-12-14', 20000),
      BankServer.week('2026-12-07', 18000),
      BankServer.week('2026-11-30', 12000),
      BankServer.week('2026-11-23', 286025, paid: '2026-12-01'),
      BankServer.week('2026-11-16', 407500, paid: '2026-11-24'),
      BankServer.week('2026-11-09', 334060, paid: '2026-11-17'),
    ];

  for (final language in const ['fr', 'sv', 'en']) {
    for (final (scale, width, size) in const [
      (1.0, 393.0, 'normal'),
      (2.0, 393.0, 'large'),
      (2.0, 320.0, 'large-narrow'),
    ]) {
      final name = '$language-$size';
      for (final state in const ['none', 'in_review', 'refused', 'approved']) {
        testWidgets('page, $state, $name', (t) async {
          DriverAppTexts.language = language;
          final key = await open(
            t,
            server(state),
            const MyBank(),
            scale: scale,
            width: width,
          );
          expect(t.takeException(), isNull);
          expect(
            find.byKey(const ValueKey<String>('bank-pill')),
            findsOneWidget,
          );
          await designShot(t, key, 'bank-$state-$name');
        });
      }

      testWidgets('a company\'s driver taps the bank, $name', (t) async {
        DriverAppTexts.language = language;
        final key = await open(
          t,
          server('none'),
          const MyBank(),
          scale: scale,
          width: width,
          profile: driverProfile('member'),
        );
        expect(t.takeException(), isNull);
        await designShot(t, key, 'bank-member-$name');
        final edit = find.byKey(const ValueKey<String>('bank-edit'));
        await t.ensureVisible(edit);
        await t.tap(edit);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        final note = find.byKey(const ValueKey<String>('bank-note'));
        expect(note, findsOneWidget);
        // The whole sentence is on the screen, also at large text.
        expect(t.getRect(note).bottom, lessThanOrEqualTo(852));
        expect(t.getRect(note).top, greaterThan(59));
        await designShot(t, key, 'bank-member-said-$name');
      });

      testWidgets('form, $name', (t) async {
        DriverAppTexts.language = language;
        final key = await open(
          t,
          server('none'),
          const MyBank(),
          scale: scale,
          width: width,
        );
        final edit = find.byKey(const ValueKey<String>('bank-edit'));
        await t.ensureVisible(edit);
        await t.tap(edit);
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const ValueKey<String>('bank-field-iban')),
          'SE4550000000058398257466',
        );
        await t.enterText(
          find.byKey(const ValueKey<String>('bank-field-holder')),
          'Alex Exempel',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await designShot(t, key, 'bank-form-$name');
      });

      testWidgets('paid weeks, $name', (t) async {
        DriverAppTexts.language = language;
        final key = await open(
          t,
          server('approved'),
          const WalletScreen(),
          scale: scale,
          width: width,
        );
        final more = find.byKey(
          const ValueKey<String>('wallet-see-more-payouts'),
        );
        await t.ensureVisible(more);
        await t.tap(more);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.textContaining('00'), findsWidgets);
        await designShot(t, key, 'bank-paid-$name');
      });
    }
  }
}
