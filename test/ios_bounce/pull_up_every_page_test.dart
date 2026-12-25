// Owner 2026-12-25: the pull at the end is in every vertical list, page and
// sheet. Every page the large text walk knows is pulled up at its end, on an
// iPhone and on a small one.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/movera_scroll_behavior.dart';
import 'package:movera/core/pull_up_end.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../integration_test/headless_map_platform.dart';
import '../design/design_pages_harness.dart';
import '../large_text_walk/large_text_live_pages.dart';
import '../large_text_walk/large_text_pages.dart';

/// Pages with nothing that scrolls up and down.
const _noList = <String>{};

void main() {
  setUpAll(() async {
    await loadDesignFonts();
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(ScheduledRideStore.reset);

  for (final entry in {...demoPages, ...livePages}.entries) {
    for (final size in const [Size(320, 568), Size(393, 852)]) {
      testWidgets('${entry.key} ${size.width.toInt()}', (t) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final felt = <String>[];
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              felt.add('${call.arguments}'.split('.').last);
            }
            return null;
          },
        );
        final old = FlutterError.onError;
        FlutterError.onError = (details) {
          // Not what this test is about (see large_text_walk).
          if (!details.exceptionAsString().contains('overflowed')) {
            old?.call(details);
          }
        };
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final shot = GlobalKey();
        await t.pumpWidget(
          RepaintBoundary(
            key: shot,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              scrollBehavior: const MoveraScrollBehavior(),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: ScreenUtilInit(
                designSize: const Size(375, 812),
                builder: (_, _) => entry.value(),
              ),
            ),
          ),
        );
        for (var i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }

        final lists = <ScrollableState>[
          for (final e in find.byType(PullUpEnd).hitTestable().evaluate())
            e.findAncestorStateOfType<ScrollableState>()!,
        ].where((s) => s.position.physics.allowUserScrolling).toList();
        if (lists.isEmpty) {
          expect(_noList, contains(entry.key));
        } else {
          expect(_noList, isNot(contains(entry.key)));
          final list = lists.reduce(
            (a, b) =>
                a.position.viewportDimension >= b.position.viewportDimension
                ? a
                : b,
          );
          for (var i = 0; i < 3; i++) {
            list.position.jumpTo(list.position.maxScrollExtent);
            await t.pump(const Duration(milliseconds: 100));
          }
          final end = list.position.pixels;
          final box = list.context.findRenderObject()! as RenderBox;
          final room = box.localToGlobal(Offset.zero) & box.size;
          final finger = await t.startGesture(
            Offset(room.left + 30, room.center.dy),
          );
          // The ring is at the bottom of the page, not in the middle of it.
          if (entry.key != 'PayoutCard') {
            expect(room.bottom, greaterThan(size.height - 100));
          }
          var way = 0;
          for (; way < 400 && !felt.contains('mediumImpact'); way += 5) {
            await finger.moveBy(const Offset(0, -5));
            await t.pump(const Duration(milliseconds: 4));
            if (way == 230 && size.width == 393) {
              await designShot(t, shot, 'pull-${entry.key}');
            }
          }
          expect(felt.where((f) => f != 'lightImpact'), [
            'selectionClick',
            'selectionClick',
            'selectionClick',
            'mediumImpact',
          ], reason: '$way $room');
          expect(list.position.pixels, end);
          expect(box.localToGlobal(Offset.zero) & box.size, room);
          for (var i = 0; i < 16; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          await finger.up();
          await t.pump(const Duration(milliseconds: 100));
          expect(list.position.pixels, end);
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 2));
        FlutterError.onError = old;
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
