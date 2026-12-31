// The Home in the new look (owner, approved 26 Dec): white round buttons and
// island, Safety over the position button, Google's logo at the left edge,
// a round hollow for the radar in a sheet with straight corners, four new
// icons. The numbers are the approved picture's (3 px = 1 pt, 402 pt wide).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/presentation/driver/home/components/driver_sheet_nav.dart';
import 'package:movera/presentation/driver/home/components/home_bar_icons.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/radar_edge_dash.dart';

import '_home.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

/// What is painted of a round button.
Rect _painted(WidgetTester tester, Finder button) => tester.getRect(
  find.descendant(of: button, matching: find.byType(HomeTopSurface)),
);

Finder get _safety => _key('home-safety-button');
Finder get _position => _key('driver-location-zoom');

bool _takesTouch(WidgetTester tester, Finder target, Offset at) {
  final inside = find.descendant(of: target, matching: find.byType(InkWell));
  final box = tester.renderObject(inside);
  return tester.hitTestOnBinding(at).path.any((e) => e.target == box);
}

Matcher _near(Rect r) => isA<Rect>()
    .having((x) => x.left, 'left', closeTo(r.left, .05))
    .having((x) => x.top, 'top', closeTo(r.top, .05))
    .having((x) => x.right, 'right', closeTo(r.right, .05))
    .having((x) => x.bottom, 'bottom', closeTo(r.bottom, .05));

/// Home on the picture's phone.
Future<void> _home(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  double text = 1,
  List<Map<String, dynamic>> reminders = const [],
  bool hold = false,
}) async {
  await pumpHome(
    tester,
    size: size,
    text: text,
    reminders: reminders,
    hold: hold,
  );
  if (size.height > 700) {
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    await frames(tester, 6);
  }
}

void main() {
  group('the round buttons and the island', () {
    testWidgets('39.3 pt high, 16 from the sides, Safety 14.3 over the '
        'position button', (tester) async {
      await _home(tester);
      final menu = find.ancestor(
        of: find.byType(HomeMenuIcon),
        matching: find.byType(HomeTopButton),
      );
      final search = find.ancestor(
        of: find.byType(HomeSearchIcon),
        matching: find.byType(HomeTopButton),
      );
      expect(
        _painted(tester, menu),
        _near(const Rect.fromLTWH(16, 73, 39.3, 39.3)),
      );
      expect(
        _painted(tester, search),
        _near(const Rect.fromLTWH(402 - 16 - 39.3, 73, 39.3, 39.3)),
      );
      final island = tester.getRect(_key('home-island'));
      expect(island.center.dx, closeTo(201, .05));
      // New Year design 1 (owner 29 Dec 2026): the money island, 152 wide.
      expect(island.width, closeTo(152, .05));
      expect(island.height, closeTo(39.3, .05));
      expect(HomeIslandLook.words.fontSize, closeTo(13.5 * 1.1 * 1.12, .01));

      final position = _painted(tester, _position);
      expect(
        position,
        _near(
          const Rect.fromLTWH(402 - 16 - 39.3, 874 - 138 - 39.3, 39.3, 39.3),
        ),
      );
      final safety = _painted(tester, _safety);
      expect(safety.size.width, closeTo(39.3, .05));
      expect(safety.center.dx, closeTo(position.center.dx, .05));
      expect(position.top - safety.bottom, closeTo(14.3, .05));
      await close(tester);
    });

    testWidgets('pure white, no gradient, no rim, a soft shadow', (
      tester,
    ) async {
      await _home(tester);
      final surfaces = find.byType(HomeTopSurface);
      expect(surfaces, findsNWidgets(5), reason: 'four buttons, one island');
      for (final e in surfaces.evaluate()) {
        final look =
            tester
                    .widget<DecoratedBox>(
                      find
                          .descendant(
                            of: find.byElementPredicate((x) => x == e),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration;
        expect(look.color, const Color(0xFFFFFFFF));
        expect(look.gradient, isNull);
        // T18 (owner 27 Dec): a thin light grey edge.
        expect(look.border, Border.all(color: HomeIslandLook.edge, width: .5));
        expect(look.boxShadow, isNotEmpty);
        expect(
          find.descendant(
            of: find.byElementPredicate((x) => x == e),
            matching: find.byWidgetPredicate(
              (w) => w is CustomPaint && w.foregroundPainter != null,
            ),
          ),
          findsNothing,
          reason: 'no line round it without an offer',
        );
      }
      await close(tester);
    });

    for (final (size, text) in const [
      (Size(402, 874), 1.0),
      (Size(402, 874), 2.0),
      (Size(320, 568), 1.0),
      (Size(320, 568), 3.0),
    ]) {
      testWidgets('Safety and position take touches of their own, $size, '
          'text $text', (tester) async {
        for (final (reminders, hold) in [
          (const <Map<String, dynamic>>[], false),
          (newDriver, false),
          (newDriver, true),
        ]) {
          await _home(
            tester,
            size: size,
            text: text,
            reminders: reminders,
            hold: hold,
          );
          if (hold) {
            // The radar's tap opened the sheet that says why.
            unawaited(panel(tester).close());
            await frames(tester, 12);
          }
          final safety = tester.getRect(_safety);
          final position = tester.getRect(_position);
          for (final (name, target, touch) in [
            ('safety', _safety, safety),
            ('position', _position, position),
          ]) {
            expect(touch.width, greaterThanOrEqualTo(44), reason: name);
            expect(touch.height, greaterThanOrEqualTo(44), reason: name);
            for (final at in [
              touch.center,
              touch.topLeft + const Offset(1, 1),
              touch.topRight + const Offset(-1, 1),
              touch.bottomLeft + const Offset(1, -1),
              touch.bottomRight + const Offset(-1, -1),
            ]) {
              expect(
                _takesTouch(tester, target, at),
                isTrue,
                reason: '$name $at',
              );
            }
          }
          expect(safety.overlaps(position), isFalse);
          final radar = tester.getRect(_key('trip-radar-touch-target'));
          expect(radar.overlaps(position), isFalse);
          expect(tester.takeException(), isNull);
          await close(tester);
        }
      });
    }

    for (final width in const [320.0, 360.0, 402.0, 430.0]) {
      testWidgets('Google\'s logo 16 from the left edge, $width', (
        tester,
      ) async {
        await _home(tester, size: Size(width, 760));
        final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
        // Google draws its logo about 5 pt inside the padding.
        expect(map.padding.left + 5, closeTo(16, .5));
        await close(tester);
      });
    }
  });

  group('the sheet', () {
    // As drawn on the picture's phone: 402 wide, the dock 108 high.
    const size = Size(402, 108);
    Path at(double depth) =>
        RadarSheetClipper(notchDepth: depth, cornerRadius: 0).getClip(size);

    test('a round hollow with the radar\'s own middle, radius 60', () {
      final path = at(58);
      // The radar's middle: 2 pt over the sheet's straight edge.
      const middle = Offset(201, -2);
      for (var deg = 12; deg <= 168; deg += 3) {
        final way = Offset(
          math.cos(deg * math.pi / 180),
          math.sin(deg * math.pi / 180),
        );
        final inside = middle + way * 59.6, outside = middle + way * 60.4;
        if (inside.dy < 9) continue; // the round joint to the edge
        expect(path.contains(inside), isFalse, reason: '$deg: hollow');
        expect(path.contains(outside), isTrue, reason: '$deg: sheet');
      }
      expect(path.contains(const Offset(201, 57.7)), isFalse);
      expect(path.contains(const Offset(201, 58.3)), isTrue);
      // The joint: 11.3 pt round, its end on the straight edge.
      final joint = math.sqrt(71.3 * 71.3 - 13.3 * 13.3);
      for (final side in const [-1, 1]) {
        final from = Offset(201 + side * joint, 11.3);
        expect(path.contains(from + const Offset(0, -11.0)), isTrue);
        final corner = from + Offset(-side * 8.6, -8.6);
        expect(path.contains(corner), isFalse, reason: 'rounded, no point');
      }
    });

    test('straight corners, and flat once the sheet covers it', () {
      final path = at(58);
      expect(path.contains(const Offset(.3, .3)), isTrue);
      expect(path.contains(const Offset(401.7, .3)), isTrue);
      final flat = at(0);
      expect(flat.contains(const Offset(201, .3)), isTrue);
      // Always smaller on the way, never a jump.
      double wide(double depth) {
        final p = at(depth);
        var most = 0.0;
        for (var x = 0.0; x < 90; x += .25) {
          if (!p.contains(Offset(201 + x, .2))) most = x;
        }
        return most;
      }

      var last = wide(58);
      for (var depth = 57.0; depth >= 0; depth--) {
        final next = wide(depth);
        expect(next, lessThanOrEqualTo(last), reason: '$depth');
        expect(last - next, lessThan(10), reason: '$depth');
        last = next;
      }
    });

    test('the line and the moving light run on the same edge', () {
      final edge = radarSheetTopEdge(size, notchDepth: 58);
      final line = radarSheetTopEdge(size, notchDepth: 58, outset: .4);
      expect(
        line.computeMetrics().single.length,
        closeTo(edge.computeMetrics().single.length, 1.5),
      );
      for (final metric in line.computeMetrics()) {
        for (var d = 1.0; d < metric.length; d += 2) {
          final p = metric.getTangentForOffset(d)!.position;
          expect(at(58).contains(p), isFalse, reason: 'outside the sheet');
        }
      }
      final sheet = at(58);
      for (final metric in edge.computeMetrics()) {
        for (var d = 3.0; d < metric.length - 3; d += 2) {
          final t = metric.getTangentForOffset(d)!;
          final n = Offset(-t.vector.dy, t.vector.dx) * .3;
          expect(sheet.contains(t.position + n), isTrue, reason: '$d');
          expect(sheet.contains(t.position - n), isFalse, reason: '$d');
        }
      }
    });

    testWidgets('closed and open: straight corners, one thin line, no old '
        'shadow under it', (tester) async {
      await _home(tester);
      List<RadarSheetClipper> shapes() => [
        for (final w in tester.widgetList<PhysicalShape>(
          find.byType(PhysicalShape),
        ))
          if (w.clipper case final RadarSheetClipper c) c,
        for (final w in tester.widgetList<ClipPath>(find.byType(ClipPath)))
          if (w.clipper case final RadarSheetClipper c) c,
      ];
      // T18 (owner 27 Dec): the bar under the sheet is flat and white,
      // no notch; only the sheet keeps the shape.
      expect(shapes(), hasLength(1), reason: 'the sheet');
      for (final s in shapes()) {
        expect(s.cornerRadius, 0);
        expect(s.notchDepth, 0);
      }
      final line = tester.widget<RadarSheetOutline>(
        find.byType(RadarSheetOutline),
      );
      // Null: the mode's sheet edge (dark mode G1), today's in light.
      expect(line.color, isNull);
      expect(MoveraTokens.light.sheetEdge, const Color(0xFFC8CED7));
      expect(RadarSheetOutline.edgeLine, .8);
      await open(tester);
      for (final s in shapes()) {
        expect(s.cornerRadius, 0, reason: 'open');
        expect(s.notchDepth, 0);
      }
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    // T18 (owner 27 Dec): two icons on the flat bar; Route and Chat left
    // it, the Wallet and Scheduled rides are in the keypad's window.
    testWidgets('the two bar icons, closed and open, at their places', (
      tester,
    ) async {
      await _home(tester);
      for (final way in ['closed', 'open']) {
        final bar = tester.getRect(
          find.byKey(const ValueKey<String>('home-flat-bar')),
        );
        for (final (key, x) in [
          ('home-bar-arrows-icon', bar.left + HomeBarLook.side),
          ('home-bar-keypad-icon', bar.right - HomeBarLook.side),
        ]) {
          final box = tester.getRect(find.byKey(ValueKey<String>(key)));
          expect(box.width, closeTo(HomeBarLook.icon, .05), reason: way);
          expect(box.center.dx, closeTo(x, .6), reason: '$key $way');
          expect(box.center.dy, closeTo(bar.top + 38, .6), reason: key);
        }
        for (final asset in const [
          AppAssets.homeDockRoute,
          AppAssets.homeDockCard,
          AppAssets.homeDockChat,
          AppAssets.homeDockCalendar,
        ]) {
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is Image &&
                  w.image is AssetImage &&
                  (w.image as AssetImage).assetName == asset,
            ),
            findsNothing,
            reason: '$asset $way',
          );
        }
        await open(tester);
      }
      await close(tester);
    });
  });
}
