import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L-CASH-AMOUNT-LARGE-TEXT: from text 2.0 up the driver sees the whole
/// amount to collect above "Finish ride", without scrolling, in sv, fr and
/// en. At 1.95 and below every place is as on driver train D (f6b3320d),
/// checked against the numbers measured there.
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

Future<void> _open(
  WidgetTester t,
  Size size,
  double text, [
  String lang = 'en',
]) async {
  SharedPreferences.setMockInitialValues({});
  await DriverLanguage.choose(lang);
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

String _at(WidgetTester t, String k) {
  final r = t.getRect(_key(k));
  return [
    r.left,
    r.top,
    r.right,
    r.bottom,
  ].map((v) => v.toStringAsFixed(1)).join(',');
}

/// Measured on driver train D (f6b3320d) where the whole amount box was
/// on the first screen: title, subtitle, amount box, amount and "Finish
/// ride" (left, top, right, bottom). These must not move by one point.
const _before = <String, String>{
  'sv 375x667 1.0':
      '22.0,263.0,353.0,291.0 22.0,297.0,353.0,317.0 22.0,333.0,353.0,516.0 94.4,426.0,280.6,477.0 22.0,545.0,353.0,599.0',
  'sv 390x844 1.0':
      '22.0,440.0,368.0,468.0 22.0,474.0,368.0,494.0 22.0,510.0,368.0,693.0 101.9,603.0,288.1,654.0 22.0,722.0,368.0,776.0',
  'sv 390x844 1.95':
      '22.0,265.3,368.0,319.3 22.0,325.3,368.0,405.3 22.0,421.3,368.0,678.0 38.0,535.3,352.0,618.0 22.0,707.0,368.0,776.0',
  'fr 375x667 1.0':
      '22.0,263.0,353.0,291.0 22.0,297.0,353.0,317.0 22.0,333.0,353.0,516.0 94.4,426.0,280.6,477.0 22.0,545.0,353.0,599.0',
  'fr 390x844 1.0':
      '22.0,440.0,368.0,468.0 22.0,474.0,368.0,494.0 22.0,510.0,368.0,693.0 101.9,603.0,288.1,654.0 22.0,722.0,368.0,776.0',
  'en 320x568 1.0':
      '22.0,168.3,298.0,196.3 22.0,202.3,298.0,222.3 22.0,238.3,298.0,421.3 66.9,331.3,253.1,382.3 22.0,446.0,298.0,500.0',
  'en 375x667 1.0':
      '22.0,263.0,353.0,291.0 22.0,297.0,353.0,317.0 22.0,333.0,353.0,516.0 94.4,426.0,280.6,477.0 22.0,545.0,353.0,599.0',
  'en 390x844 1.0':
      '22.0,440.0,368.0,468.0 22.0,474.0,368.0,494.0 22.0,510.0,368.0,693.0 101.9,603.0,288.1,654.0 22.0,722.0,368.0,776.0',
  'en 390x844 1.95':
      '22.0,265.3,368.0,319.3 22.0,325.3,368.0,405.3 22.0,421.3,368.0,678.0 38.0,535.3,352.0,618.0 22.0,707.0,368.0,776.0',
  'en 390x844 2.0':
      '22.0,259.8,368.0,314.8 22.0,320.8,368.0,402.8 22.0,418.8,368.0,677.0 38.0,533.8,352.0,616.0 22.0,706.0,368.0,776.0',
};

// L-OFFER-TEST-TOLERANT: 320 x 640 is back (train D tested it; job 7 lost it).
const _sizes = [Size(320, 568), Size(320, 640), Size(375, 667), Size(390, 844)];
const _langs = ['sv', 'fr', 'en'];

String _name(Size s) => '${s.width.toInt()}x${s.height.toInt()}';

/// Every word of [k]'s text on one line: no break inside a word.
void _wholeWords(WidgetTester t, Finder f, String what) {
  final p = t.renderObject<RenderParagraph>(
    find.descendant(of: f, matching: find.byType(RichText)).first,
  );
  final text = p.text.toPlainText();
  for (final m in RegExp(r'\S+').allMatches(text)) {
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: m.start, extentOffset: m.end),
    );
    final tops = boxes.map((b) => b.top.round()).toSet();
    expect(tops.length, 1, reason: '$what: "${m.group(0)}" broken');
  }
}

void main() {
  setUpAll(_fonts);

  for (final lang in _langs) {
    for (final size in _sizes) {
      for (final text in const [1.0, 1.95, 2.0, 2.01, 3.12]) {
        final key = '$lang ${_name(size)} $text';
        final before = _before[key];
        if (before != null) {
          testWidgets('$key: amount in view on train D, every place as '
              'there', (t) async {
            await _open(t, size, text, lang);
            final now = [
              'cash-collect-title',
              'cash-collect-subtitle',
              'cash-collect-case',
              'cash-collect-amount',
              'cash-complete-ride',
            ].map((k) => _at(t, k)).join(' ');
            expect(now, before);
            expect(t.takeException(), isNull);
          });
          continue;
        }
        testWidgets('$key: the whole amount on the first screen, above the '
            'button', (t) async {
          await _open(t, size, text, lang);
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
    }
  }

  for (final size in _sizes) {
    for (final text in const [1.0, 1.95, 2.0, 3.12]) {
      testWidgets('fr ${_name(size)} text $text: the title never breaks '
          'inside a word', (t) async {
        await _open(t, size, text, 'fr');
        _wholeWords(t, _key('cash-collect-title'), 'title');
      });
    }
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
}
