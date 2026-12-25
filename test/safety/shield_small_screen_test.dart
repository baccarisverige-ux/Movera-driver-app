import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/completion_journal.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/headless_map_platform.dart';
import '../ride_sheet/ride_letters.dart';

/// Safety (L-SHIELD-UNDER-OFFER, L-SHIELD-SHEET-UP, Fable 3, 2026-12-22): the
/// shield with Call 112 can be seen and tapped in every frame while a rider
/// is fetched or on board. An offer card lay on it, and it left when the
/// sheet was pulled up. `SHIELD_SHOTS=dir` writes pictures.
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

Future<void> _shot(WidgetTester t, String name) async {
  final dir = Platform.environment['SHIELD_SHOTS'];
  if (dir == null) return;
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  await t.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// The whole of [f] is on the screen, and a finger anywhere on it (near its
/// edges too) reaches it: nothing lies on top.
bool _free(WidgetTester t, Finder f) {
  if (f.evaluate().length != 1) return false;
  final box = t.renderObject<RenderBox>(f);
  final r = t.getRect(f);
  final screen = Offset.zero & (t.view.physicalSize / t.view.devicePixelRatio);
  if (r.top < screen.top ||
      r.left < screen.left ||
      r.right > screen.right ||
      r.bottom > screen.bottom) {
    return false;
  }
  return [
    r.center,
    r.topCenter + const Offset(0, 5),
    r.bottomCenter - const Offset(0, 5),
    r.centerLeft + const Offset(5, 0),
    r.centerRight - const Offset(5, 0),
  ].every((p) {
    final hit = HitTestResult();
    t.binding.hitTestInView(hit, p, t.view.viewId);
    return hit.path.any((e) => e.target == box);
  });
}

/// The shields a finger reaches now.
List<Finder> _shields(WidgetTester t) => [
  for (final key in const [
    'active-ride-safety-button',
    'active-ride-safety-above-offer',
    // Decision 319: the open sheet's own safety button.
    'ride-sheet-safety',
  ])
    if (_free(t, find.byKey(ValueKey<String>(key))))
      find.byKey(ValueKey<String>(key)),
];

Finder _key(String key) => find.byKey(ValueKey<String>(key));

void main() {
  setUpAll(_fonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CompletionJournal.resetForTesting();
    IslandMessages.reset();
  });

  Future<void> open(
    WidgetTester t,
    Size size,
    double text,
    ActiveRideStage stage,
  ) async {
    final maps = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = maps);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 20);
    t.view.viewPadding = const FakeViewPadding(top: 20);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final realtime = MemoryDriverRealtime();
    addTearDown(realtime.dispose);
    await t.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          home: AcceptRide(
            tripId: 't1',
            riderName: 'Alva',
            initialStage: stage,
            activeRideRepository: MemoryActiveRideRepository(),
            realtime: realtime,
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> close(WidgetTester t) async {
    // Other rows of the page overflow with the largest text; not this test.
    while (t.takeException() != null) {}
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    while (t.takeException() != null) {}
  }

  for (final size in const [
    Size(320, 568),
    Size(320, 640),
    Size(375, 667),
    Size(390, 844),
  ]) {
    for (final text in const [1.0, 3.12]) {
      final name = '${size.width.toInt()}x${size.height.toInt()} text x$text';

      for (final stage in ActiveRideStage.values) {
        testWidgets('sheet from down to fully up, $name, ${stage.name}', (
          t,
        ) async {
          await open(t, size, text, stage);
          expect(_key('on-trip-radar-layer'), findsNothing);
          final panel = t
              .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
              .last
              .controller!;
          // A finger pulls it up and lets go at the top.
          final seen = <double>{};
          Future<void> frame() async {
            await t.pump(const Duration(milliseconds: 16));
            seen.add(panel.panelPosition);
            // Owner 2026-12-25: none floats over the open sheet.
            expect(_key('active-ride-safety-above-sheet'), findsNothing);
          }

          await frame();
          expect(_free(t, _key('active-ride-safety-button')), isTrue);
          final finger = await t.startGesture(Offset(90, size.height - 40));
          for (var i = 0; i < 45 && panel.panelPosition < 0.999; i++) {
            await finger.moveBy(const Offset(0, -14));
            await frame();
          }
          await finger.up();
          for (var i = 0; i < 40; i++) {
            await frame();
          }
          expect(seen.length, greaterThan(8), reason: 'it did move');
          await _shot(t, 'sheet-up-${stage.name}-$name');
          expect(panel.panelPosition, closeTo(1, 0.001));
          // Its own is in the row; with a small phone or large text he scrolls
          // to it.
          await t.ensureVisible(_key('ride-sheet-safety'));
          await t.pump(const Duration(milliseconds: 100));
          await t.tap(_shields(t).single);
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          expect(find.byType(SafetyToolKits), findsOneWidget);
          await close(t);
        });
      }

      // A finger on its way to the shield when the offer comes: where the
      // shield was, "Match next" may never be. The x may be there (the owner
      // chose it at the top right, wnext1, 24 Dec), but a tap on it in the
      // first half second must refuse nothing.
      for (final up in const [0, 1, 2]) {
        testWidgets('no offer button where the shield was, $name, sheet '
            '${const ['down', 'in the middle', 'fully up'][up]}', (t) async {
          await open(t, size, text, ActiveRideStage.onTrip);
          final panel = t
              .widgetList<SlidingUpPanel>(find.byType(SlidingUpPanel))
              .last;
          if (up == 1) panel.controller!.panelPosition = panel.snapPoint!;
          if (up == 2) {
            final finger = await t.startGesture(Offset(90, size.height - 40));
            for (
              var i = 0;
              i < 45 && panel.controller!.panelPosition < 0.999;
              i++
            ) {
              await finger.moveBy(const Offset(0, -14));
              await t.pump(const Duration(milliseconds: 16));
            }
            await finger.up();
          }
          final layer = _key('on-trip-radar-layer');
          // The open sheet's own, scrolled to where it is out of sight.
          if (up > 0) {
            for (var i = 0; i < 20; i++) {
              await t.pump(const Duration(milliseconds: 16));
            }
            await t.ensureVisible(_key('ride-sheet-safety'));
            await t.pump();
          }
          Rect? last;
          for (var i = 0; i < 400 && layer.evaluate().isEmpty; i++) {
            last = t.getRect(_shields(t).first);
            await t.pump(const Duration(milliseconds: 16));
          }
          expect(layer, findsOneWidget);
          expect(last, isNotNull);
          final finger = last!.inflate(8);
          // From the first frame of the card until it has settled.
          for (var i = 0; i < 40; i++) {
            final match = t.getRect(_key('on-trip-radar-match-next'));
            expect(
              finger.overlaps(match),
              isFalse,
              reason: 'match-next $match, the shield was at $last',
            );
            // The finger lands: right away, and again just inside the half
            // second. The offer stays both times.
            if (i == 0 || i == 28) {
              await t.tapAt(last.center);
              await t.tap(_key('on-trip-radar-deny'), warnIfMissed: false);
              await t.pump();
              expect(layer, findsOneWidget, reason: 'refused at frame $i');
              expect(_key('on-trip-radar-deny'), findsOneWidget);
            }
            await t.pump(const Duration(milliseconds: 16));
          }
          await close(t);
        });
      }

      testWidgets('an offer during the ride, $name', (t) async {
        await open(t, size, text, ActiveRideStage.onTrip);
        final layer = _key('on-trip-radar-layer');
        for (var i = 0; i < 60 && layer.evaluate().isEmpty; i++) {
          expect(_shields(t), isNotEmpty);
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(layer, findsOneWidget);
        await t.pump(const Duration(milliseconds: 300));
        await _shot(t, 'offer-$name');
        final shield = _shields(t);
        expect(shield, isNotEmpty, reason: 'the offer card lies on the shield');
        final deny = _key('on-trip-radar-deny');
        final accept = _key('on-trip-radar-match-next');
        // The card's own buttons and the count-down stay whole.
        expect(_free(t, deny), isTrue);
        expect(_free(t, accept), isTrue);
        // Owner 24 Dec (wnext1): the ring with the seconds.
        final count = find.byKey(const ValueKey('exclusive-timer-text'));
        final card = t.getRect(_key('on-trip-radar-offer-button'));
        final counted = t.getRect(count);
        expect(card.contains(counted.topLeft), isTrue);
        expect(card.contains(counted.bottomRight), isTrue);
        expect(count.hitTestable(), findsOneWidget);
        expect(
          t
              .renderObject<RenderParagraph>(
                find.descendant(of: count, matching: find.byType(RichText)),
              )
              .didExceedMaxLines,
          isFalse,
          reason: 'the seconds are cut off',
        );
        // No finger takes the offer while it reaches for the shield.
        final at = t.getRect(shield.first);
        expect(card.top - at.bottom, greaterThanOrEqualTo(8));
        await t.tapAt(at.bottomCenter - const Offset(0, 2));
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        expect(find.byType(SafetyToolKits), findsOneWidget);
        await close(t);
      });
    }
  }
}
