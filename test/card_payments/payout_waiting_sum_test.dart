import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';

import '../design/design_pages_harness.dart';

/// Owner 2026-12-25: while bank payouts are off in the driver's zone "the
/// driver sees the sum that waits, not 0". The server's own sum
/// (`heldBalance`) shows on My bank for an active account too, never beside
/// a sentence that says the payouts are paused by Movera or that the money
/// goes to his fleet (also `payout_pause_words_test.dart`).
Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['WAITING_SHOTS'];
  if (dir == null) return;
  // ignore: invalid_use_of_protected_member
  final layer = t.binding.renderViews.first.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(
      t.binding.renderViews.first.paintBounds,
      pixelRatio: 2,
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _fonts() async {
  await loadDesignFonts();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  // The pause line has no font of its own.
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold']) {
    final file = File('$root/bin/cache/artifacts/material_fonts/Roboto-$w.ttf');
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await loader.load();
}

final _hold = PayoutBankHold(
  until: DateTime.utc(2026, 12, 28, 10),
  newLast4: '2222',
);
final _held = find.byKey(const ValueKey<String>('payout-held'));

void main() {
  setUpAll(_fonts);
  tearDown(DriverAppTexts.reset);

  Future<void> show(
    WidgetTester t, {
    int held = 124050,
    PayoutBankHold? bankHold,
    PayoutPause? pause,
    DateTime? next,
    double text = 1,
    Size size = const Size(390, 300),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PayoutAccountCard(
              load: () async => DriverPayoutAccount(
                status: PayoutAccountStatus.active,
                heldBalance: Money(minorUnits: held, currency: 'SEK'),
                nextPayoutAt: next,
                bankHold: bankHold,
                pause: pause,
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  for (final (language, words) in const [
    ('en', 'Waiting for you'),
    ('sv', 'Väntar på dig'),
    ('fr', 'En attente pour vous'),
  ]) {
    testWidgets('bank added, no payout day: the waiting sum ($language)', (
      t,
    ) async {
      DriverAppTexts.language = language;
      await show(t);
      await _shot(t, 'no-day-$language');
      expect(find.byKey(const ValueKey('payout-active')), findsOneWidget);
      expect(_held, findsOneWidget);
      expect(find.text(words), findsOneWidget);
      expect(find.text('1 240,50 kr'), findsOneWidget);
    });

    testWidgets('320 wide, the largest text: nothing is cut ($language)', (
      t,
    ) async {
      DriverAppTexts.language = language;
      await show(t, text: 3.12, size: const Size(320, 900), bankHold: _hold);
      expect(t.takeException(), isNull);
      for (final one in [words, '1 240,50 kr']) {
        final text = find.text(one);
        expect(text, findsOneWidget);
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
      }
    });
  }

  testWidgets('paused after a bank change: the reason and the sum', (t) async {
    DriverAppTexts.language = 'en';
    await show(t, bankHold: _hold);
    await _shot(t, 'bank-change-en');
    expect(find.byKey(const ValueKey('payout-bank-hold')), findsOneWidget);
    expect(find.text('1 240,50 kr'), findsOneWidget);
  });

  testWidgets('nothing waits: no line, never "0 kr"', (t) async {
    DriverAppTexts.language = 'en';
    await show(t, held: 0);
    expect(_held, findsNothing);
    expect(find.textContaining('Waiting for you'), findsNothing);
    await show(t, held: 0, next: DateTime.utc(2026, 12, 28, 8));
    await _shot(t, 'next-day-en');
    expect(_held, findsNothing);
    expect(find.text('Next payout'), findsOneWidget);
  });

  testWidgets('paused by Movera or after a fleet: no sum', (t) async {
    DriverAppTexts.language = 'en';
    for (final pause in PayoutPause.values) {
      await show(t, pause: pause);
      expect(find.byKey(const ValueKey('payout-paused')), findsOneWidget);
      expect(_held, findsNothing);
      // Also when a bank change pause runs at the same time.
      await show(t, pause: pause, bankHold: _hold);
      expect(_held, findsNothing);
    }
  });
}
