import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';

/// L-CASH-AMOUNT-LARGE-TEXT: with the largest text on the smallest phone
/// (320 x 568, text 3.12) the driver sees the whole amount to collect above
/// "Finish ride", without scrolling. With normal text nothing changes.
/// The real Roboto (as test/safety/shield_cash_pin_test.dart): the test
/// font is far wider and would squeeze every amount.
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

Future<void> _open(WidgetTester t, Size size, double text) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: CashCollectSheet(
            fare: '589,00 kr',
            cash: '529,00 kr',
            riderName: 'Alva',
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Finder _key(String k) => find.byKey(ValueKey<String>(k));

void main() {
  setUpAll(_fonts);

  for (final size in const [Size(320, 568), Size(320, 640)]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()} text 3.12: the '
        'whole amount is on the first screen, above the button', (t) async {
      await _open(t, size, 3.12);
      final amount = t.getRect(_key('cash-collect-case'));
      final button = t.getRect(_key('cash-complete-ride'));
      final view = t.getRect(_key('cash-collect-scroll'));
      expect(amount.top, greaterThanOrEqualTo(view.top));
      expect(amount.bottom, lessThanOrEqualTo(view.bottom));
      expect(amount.bottom, lessThanOrEqualTo(button.top));
      expect(button.bottom, lessThanOrEqualTo(size.height));
      expect(t.takeException(), isNull);
    });
  }

  for (final size in const [Size(320, 568), Size(375, 667), Size(390, 844)]) {
    testWidgets('${size.width.toInt()}x${size.height.toInt()} normal text: '
        'the sheet opens at its top, as before', (t) async {
      await _open(t, size, 1);
      final scroll = t.widget<SingleChildScrollView>(
        _key('cash-collect-scroll'),
      );
      expect(scroll.controller?.offset ?? 0, 0);
      expect(
        t.getRect(_key('cash-collect-title')).top,
        greaterThan(t.getRect(_key('cash-collect-scroll')).top),
      );
    });
  }
  testWidgets('320x568 text 3.12: the amount is one line, never smaller than '
      'at normal text', (t) async {
    await _open(t, const Size(320, 568), 1);
    final normal = t.getRect(_key('cash-collect-amount')).height;
    await _open(t, const Size(320, 568), 3.12);
    final amount = t.getRect(_key('cash-collect-amount'));
    expect(amount.height, greaterThanOrEqualTo(normal));
    expect(amount.height, lessThan(normal * 2.5), reason: 'one line');
  });

  testWidgets('text 2.0: the order is as before (title, then the amount)', (
    t,
  ) async {
    await _open(t, const Size(320, 568), 2.0);
    expect(
      t.getRect(_key('cash-collect-title')).top,
      lessThan(t.getRect(_key('cash-collect-case')).top),
    );
  });
}
