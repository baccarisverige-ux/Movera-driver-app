import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/ride/pickup_pin.dart';
import 'package:movera/presentation/driver/accept%20ride/pickup_pin_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L-PIN-BOX-WIDE: on a phone 320 points wide the four code boxes fit, with
/// the same distance on both sides, also with large text. At 360 and wider
/// nothing changes.
/// The real Roboto, as test/cash/cash_amount_large_text_test.dart.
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
  double width,
  double scale, {
  bool roboto = false,
}) async {
  t.view.physicalSize = Size(width, 640);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: roboto ? ThemeData(fontFamily: 'Roboto') : null,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: PickupPinSheet(
          submit: (_) async => const PickupPinOutcome(PickupPinResult.wrong),
        ),
      ),
    ),
  );
  await t.pump();
}

Rect _box(WidgetTester t, int i) =>
    t.getRect(find.byKey(ValueKey('pickup-pin-box-$i')));

void main() {
  for (final scale in [1.0, 2.0, 3.12]) {
    testWidgets('320 wide, text $scale: the four boxes fit, centred', (
      t,
    ) async {
      await _open(t, 320, scale);
      final left = _box(t, 0).left;
      final right = 320 - _box(t, 3).right;
      expect(left, greaterThanOrEqualTo(0));
      expect(right, greaterThanOrEqualTo(0));
      expect((left - right).abs(), lessThan(0.5));
      expect(t.takeException(), isNull);
    });
  }

  for (final width in [360.0, 412.0]) {
    testWidgets('$width wide: boxes unchanged (64 wide, 12 apart)', (t) async {
      await _open(t, width, 1);
      for (var i = 0; i < 4; i++) {
        expect(_box(t, i).width, 64);
        expect(_box(t, i).height, 76);
      }
      expect(_box(t, 1).left - _box(t, 0).right, 12);
      expect(t.takeException(), isNull);
    });
  }

  group('real font', () {
    setUpAll(_fonts);
    setUp(() => SharedPreferences.setMockInitialValues({}));
    tearDown(() => DriverLanguage.choose('en'));

    for (final width in [320.0, 360.0, 375.0, 390.0, 412.0]) {
      testWidgets('$width wide, text 3.12: the dots are whole in their boxes', (
        t,
      ) async {
        await _open(t, width, 3.12, roboto: true);
        await t.enterText(
          find.byKey(const ValueKey('pickup-pin-field')),
          '123',
        );
        await t.pump();
        for (var i = 0; i < 3; i++) {
          final box = _box(t, i);
          final dot = find.descendant(
            of: find.byKey(ValueKey('pickup-pin-box-$i')),
            matching: find.byType(RichText),
          );
          final p = t.renderObject<RenderParagraph>(dot);
          final r = t.getRect(dot);
          expect(p.didExceedMaxLines, isFalse, reason: 'dot $i cut');
          // The dot's own line is inside its paragraph (not squeezed).
          final line = p
              .getBoxesForSelection(
                const TextSelection(baseOffset: 0, extentOffset: 1),
              )
              .single;
          expect(line.top, greaterThanOrEqualTo(-0.5), reason: 'dot $i');
          expect(
            line.bottom,
            lessThanOrEqualTo(p.size.height + 0.5),
            reason: 'dot $i squeezed',
          );
          expect(r.top, greaterThanOrEqualTo(box.top), reason: 'dot $i');
          expect(r.bottom, lessThanOrEqualTo(box.bottom), reason: 'dot $i');
          expect(r.left, greaterThanOrEqualTo(box.left), reason: 'dot $i');
          expect(r.right, lessThanOrEqualTo(box.right), reason: 'dot $i');
        }
        expect(t.takeException(), isNull);
      });
    }

    for (final width in [320.0, 375.0, 390.0]) {
      for (final scale in [1.0, 2.0, 3.12]) {
        testWidgets('fr $width wide, text $scale: the title never breaks '
            'inside a word', (t) async {
          await DriverLanguage.choose('fr');
          await _open(t, width, scale, roboto: true);
          final title = find.text('Code du passager');
          expect(title, findsOneWidget);
          final p = t.renderObject<RenderParagraph>(title);
          final text = p.text.toPlainText();
          for (final m in RegExp(r'\S+').allMatches(text)) {
            final tops = p
                .getBoxesForSelection(
                  TextSelection(baseOffset: m.start, extentOffset: m.end),
                )
                .map((b) => b.top.round())
                .toSet();
            expect(tops.length, 1, reason: '"${m.group(0)}" broken');
          }
        });
      }
    }
  });
}
