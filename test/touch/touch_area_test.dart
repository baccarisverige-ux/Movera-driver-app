// Owner 2026-12-23 20:57 (ANSWERS, 3A item 2): a driver taps with one hand
// in a car. Every button the walk found under 44 x 44 gets a touch area of
// at least 44 high, without a change to what is drawn. The touch area is
// measured by hit tests: the points above and below the button's middle
// that still reach one of its own tap handlers.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../large_text_walk/large_text_live_pages.dart';
import '../large_text_walk/large_text_pages.dart';
import '../../integration_test/headless_map_platform.dart';

/// The height a finger can hit [target] in: from its middle, up and down,
/// while a hit test still reaches a tap handler around it (no larger than
/// 100 high, so a whole-page handler does not count).
double touchHeight(WidgetTester t, Finder target) {
  final handlers = <RenderObject>{};
  final element = target.evaluate().first;
  element.visitAncestorElements((ancestor) {
    final w = ancestor.widget;
    final taps =
        (w is GestureDetector && w.onTap != null) ||
        (w is InkResponse && w.onTap != null);
    final box = ancestor.findRenderObject();
    if (taps && box is RenderBox && box.size.height <= 100) {
      ancestor.visitChildElements((c) {
        final r = c.findRenderObject();
        if (r != null) handlers.add(r);
      });
      handlers.add(box);
    }
    return true;
  });
  final middle = t.getCenter(target);
  bool hits(double dy) {
    final result = HitTestResult();
    t.binding.hitTestInView(result, middle.translate(0, dy), t.view.viewId);
    return result.path.any((e) => handlers.contains(e.target));
  }

  var up = 0.0;
  while (up < 40 && hits(-(up + 0.5))) {
    up += 0.5;
  }
  var down = 0.0;
  while (down < 40 && hits(down + 0.5)) {
    down += 0.5;
  }
  return up + down;
}

void main() {
  setUpAll(() => GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform());
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  final cases = <(String, List<String> Function())>[
    ('RideHistory', () => [tr.today, tr.week, tr.month]),
    ('ScheduledRides', () => [tr.schedRequestsTab, tr.schedAcceptedTab]),
    ('Promotions', () => [tr.preview, tr.promoSavedTab]),
  ];
  for (final language in const ['sv', 'fr', 'en']) {
    for (final width in const [320.0, 390.0]) {
      for (final (page, labels) in cases) {
        testWidgets('$page $language ${width.toInt()}: tabs 44 high', (
          t,
        ) async {
          DriverAppTexts.language = language;
          t.view.physicalSize = Size(width, 844) * 3;
          t.view.devicePixelRatio = 3;
          addTearDown(t.view.reset);
          await t.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: ScreenUtilInit(
                designSize: const Size(390, 844),
                builder: (_, _) => {...demoPages, ...livePages}[page]!(),
              ),
            ),
          );
          for (var i = 0; i < 10; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          for (final label in labels()) {
            final h = touchHeight(t, find.text(label).first);
            expect(h, greaterThanOrEqualTo(44), reason: '$page "$label"');
          }
        });
      }
    }
  }
}
