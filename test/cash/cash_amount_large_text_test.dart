import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/presentation/driver/accept%20ride/cash_collect_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ride_sheet/ride_letters.dart';

/// L-CASH-AMOUNT-LARGE-TEXT: from text 2.0 up the driver sees the whole
/// amount to collect above "Finish ride", without scrolling, in sv, fr and
/// en. The places below are those of the page the owner approved on
/// 24 December 2026 (wcash1.png), measured when it was built.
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
  await loadRideLetters();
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

/// Measured on the approved page, on the phones and text sizes where the
/// whole amount box was always on the first screen: title, subtitle, amount box, amount and "Finish
/// ride" (left, top, right, bottom). These must not move by one point.
const _before = <String, String>{
  'sv 375x667 1.0':
      '20.0,297.0,355.0,327.0 92.0,523.0,283.0,565.0 20.0,379.0,355.0,501.0 126.0,426.5,308.8,473.5 138.3,601.0,359.0,651.0',
  'sv 390x844 1.0':
      '20.0,474.0,370.0,504.0 101.0,700.0,289.0,742.0 20.0,556.0,370.0,678.0 126.0,603.5,308.8,650.5 143.3,778.0,374.0,828.0',
  'sv 390x844 1.95':
      '20.0,246.6,370.0,364.6 44.0,644.1,346.0,767.1 20.0,416.6,370.0,622.1 38.0,528.6,352.0,608.1 143.3,742.0,374.0,828.0',
  'fr 375x667 1.0':
      '20.0,297.0,355.0,327.0 92.0,523.0,283.0,565.0 20.0,379.0,355.0,501.0 126.0,426.5,308.8,473.5 138.3,601.0,359.0,651.0',
  'fr 390x844 1.0':
      '20.0,474.0,370.0,504.0 98.0,700.0,292.0,742.0 20.0,556.0,370.0,678.0 126.0,603.5,308.8,650.5 143.3,778.0,374.0,828.0',
  'en 320x568 1.0':
      '20.0,198.0,300.0,228.0 74.0,424.0,246.0,466.0 20.0,280.0,300.0,402.0 98.0,327.5,280.8,374.5 120.0,502.0,304.0,552.0',
  'en 375x667 1.0':
      '20.0,318.0,355.0,348.0 31.6,544.0,343.4,565.0 20.0,400.0,355.0,522.0 126.0,447.5,308.8,494.5 138.3,601.0,359.0,651.0',
  'en 390x844 1.0':
      '20.0,495.0,370.0,525.0 39.1,721.0,350.9,742.0 20.0,577.0,370.0,699.0 126.0,624.5,308.8,671.5 143.3,778.0,374.0,828.0',
  'en 390x844 1.95':
      '20.0,285.5,370.0,344.5 32.0,624.0,358.0,706.0 20.0,396.5,370.0,602.0 38.0,508.5,352.0,588.0 143.3,742.0,374.0,828.0',
  'en 390x844 2.0':
      '20.0,279.8,370.0,339.8 26.0,620.0,364.0,704.0 20.0,391.8,370.0,598.0 38.0,504.8,352.0,584.0 143.3,740.0,374.0,828.0',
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
          testWidgets('$key: amount in view, every place as on the '
              'approved page', (t) async {
            await _open(t, size, text, lang);
            final now = [
              'cash-collect-title',
              'cash-collect-subtitle',
              'cash-collect-case',
              'cash-collect-amount',
              'cash-complete-ride',
            ].map((k) => _at(t, k)).join(' ');
            expect(now, before);
            final amount = t.getRect(_key('cash-collect-case'));
            final view = t.getRect(_key('cash-collect-scroll'));
            expect(amount.top, greaterThanOrEqualTo(view.top));
            expect(amount.bottom, lessThanOrEqualTo(view.bottom + .5));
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
