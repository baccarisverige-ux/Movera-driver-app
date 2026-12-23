// 3A item 3 (owner 2026-12-23): texts under 4.5 and icons under 3 against
// what is behind them, on every page of the walk, in sv, fr and en.
//
// The colour of a text is the colour the code gives it (Flutter's own pixel
// check reads thin letters too pale). The colour behind it is the commonest
// pixel just around its box on the real picture.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../large_text_walk/large_text_live_pages.dart';
import '../large_text_walk/large_text_pages.dart';

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

String hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// The first colour a span gives to visible text.
Color? _spanColor(InlineSpan span, Color? inherited) {
  final own = span.style?.color ?? inherited;
  if (span is TextSpan) {
    if ((span.text ?? '').trim().isNotEmpty) return own;
    for (final child in span.children ?? const <InlineSpan>[]) {
      final c = _spanColor(child, own);
      if (c != null) return c;
    }
  }
  return null;
}

String _plain(InlineSpan s) => s.toPlainText().replaceAll('\n', ' ').trim();

/// Pages with text under the line, as `page: text colour on background ratio`.
Future<List<String>> lowContrast(WidgetTester t, String page) async {
  final root = t.binding.rootElement!;
  final image = await t.runAsync(() async {
    final layer = root.renderObject!.debugLayer! as OffsetLayer;
    return layer.toImage(
      Offset.zero & t.view.physicalSize / t.view.devicePixelRatio,
      pixelRatio: 1,
    );
  });
  final bytes = (await t.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
  ))!;
  final w = image!.width, h = image.height;
  Color px(int x, int y) {
    final i = (y * w + x) * 4;
    return Color.fromARGB(
      255,
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    );
  }

  final found = <String>[];
  void visit(RenderObject r) {
    if (r is RenderParagraph && r.attached && r.hasSize) {
      final span = r.text;
      final text = _plain(span);
      final color = _spanColor(span, null);
      final family = span.style?.fontFamily ?? '';
      final icon = family.contains('Icons') || family.contains('icon');
      final box = MatrixUtils.transformRect(
        r.getTransformTo(null),
        Offset.zero & r.size,
      );
      final rect = box.intersect(
        Offset.zero & Size(w.toDouble(), h.toDouble()),
      );
      if (color != null && text.isNotEmpty && !rect.isEmpty && color.a > 0.05) {
        // The commonest pixel of a ring 2 px around the box is what is
        // behind the text (inside the box the letters can be the commonest).
        final counts = <int, int>{};
        final ring = rect.inflate(2);
        void count(int x, int y) {
          if (x < 0 || y < 0 || x >= w || y >= h) return;
          final c = px(x, y).toARGB32();
          counts[c] = (counts[c] ?? 0) + 1;
        }

        for (var x = ring.left.floor(); x <= ring.right.ceil(); x++) {
          count(x, ring.top.floor());
          count(x, ring.bottom.ceil());
        }
        for (var y = ring.top.floor(); y <= ring.bottom.ceil(); y++) {
          count(ring.left.floor(), y);
          count(ring.right.ceil(), y);
        }
        if (counts.isNotEmpty) {
          final back = Color(
            counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key,
          );
          final shown = Color.alphaBlend(color, back);
          final ratio = contrast(shown, back);
          final least = icon ? 3.0 : 4.5;
          if (ratio < least - 0.005) {
            found.add(
              '$page\t${icon ? 'icon' : 'text'}\t${ratio.toStringAsFixed(2)}'
              '\t${hex(shown)} on ${hex(back)}'
              '\t${icon ? 'U+${text.runes.first.toRadixString(16)}' : text.substring(0, math.min(50, text.length))}',
            );
          }
        }
      }
    }
    r.visitChildren(visit);
  }

  visit(root.renderObject!);
  return found;
}

/// Not held to the line (WCAG 1.4.3 leaves out inactive controls and pure
/// decoration), each by page and its colour on its ground:
const _notHeld = {
  // Inactive buttons, before the form is filled in.
  'SignIn #A6A7A9 on #F0F0F1',
  'JoinFleet #FFFFFF on #F0F0F1',
  'MyFleetNoFleet #FFFFFF on #F0F0F1',
  'AddCar #8A8A8A on #E6E6E6',
  // The unlit "88" behind the lit numbers of the counter.
  'ScheduledRides #21392D on #1B2C25',
};

/// Owner questions in the report (REPORT.md, 3A item 3), held until he
/// answers: example text inside empty fields, and the heat colours of the
/// Analytics preview, which carry the meaning.
const _askedOwner = {
  'SignIn #9AA79F on #FFFFFF',
  'JoinFleet #9AA79F on #F6F7F5',
  'MyFleetNoFleet #9AA79F on #F6F7F5',
  'AddNewAccount #B4BBB8 on #FFFFFF',
  'Analytics #98A49F on #F7FBFA',
  'Analytics #65A98B on #F7FBFA',
  'Analytics #737F7A on #F3F5F4',
  // Documents keeps the mockup's colours, pinned by
  // live_documents_redesign_test.dart ("the mockup colours").
  'LiveDocuments #8A8A8A on #FFFFFF',
  'LiveDocuments #1F9D55 on #FFFFFF',
};

void main() {
  setUpAll(() {
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final pages = {...demoPages, ...livePages};
  for (final language in const ['sv', 'fr', 'en']) {
    for (final e in pages.entries) {
      testWidgets('${e.key} $language: texts 4.5, icons 3', (t) async {
        DriverAppTexts.language = language;
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: ScreenUtilInit(
              designSize: const Size(390, 844),
              builder: (_, _) => e.value(),
            ),
          ),
        );
        for (var i = 0; i < 20; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        final low = [
          for (final line in await lowContrast(t, e.key))
            if (!{
              ..._notHeld,
              ..._askedOwner,
            }.contains('${line.split('\t')[0]} ${line.split('\t')[3]}'))
              line,
        ];
        for (final line in low) {
          // ignore: avoid_print
          print('LOW\t$language\t$line');
        }
        expect(low, isEmpty);
      });
    }
  }
}
