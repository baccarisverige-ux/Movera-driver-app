import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';

/// L-CASH-AMOUNT-LARGE-TEXT: with the largest text on the smallest phone
/// (320 x 568, text 3.12) the driver sees the whole amount to collect above
/// "Finish ride", without scrolling. With normal text nothing changes.
Future<void> _open(WidgetTester t, Size size, double text) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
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
}
