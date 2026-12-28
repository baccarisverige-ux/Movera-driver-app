// Owner 24 Dec 01:34 (SPEC-BUILD "NO BLACK STRIP on any screen"): no page has
// the black strip any more. Every page goes up to the screen's edge in its own
// colour, with the status-bar inset given back to it. Every frame of a page
// coming and going is looked at here, pixel by pixel: never black at the top.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/ride/pickup_pin.dart';
import 'package:movera/presentation/driver/accept%20ride/pickup_pin_sheet.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/presentation/driver/content/stale_position_banner.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/widgets/movera_modal_sheet.dart';
import 'package:movera/widgets/navigation_transition.dart';

import 'home_top_harness.dart';

const _pageColour = Color(0xFFFF00FF);
const _pageKey = ValueKey<String>('test-page');
const _width = 402;

/// Only write the pictures, judge nothing.
const _onlyLook = bool.fromEnvironment('TOP_ONLY_LOOK');

class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => const Material(
    key: _pageKey,
    color: _pageColour,
    child: SizedBox.expand(child: Text('Page')),
  );
}

class _Frame {
  _Frame(this.bytes);

  final ByteData bytes;

  int _at(int x, int y) => bytes.getUint32((y * _width + x) * 4);
  bool black(int x, int y) => _at(x, y) >> 8 == 0;

  /// The page itself (dimmed a little or not).
  bool page(int x, int y) {
    final c = _at(x, y);
    return (c >> 24 & 0xFF) > 150 && (c >> 16 & 0xFF) < 30;
  }
}

Future<_Frame> _look(WidgetTester tester, String name) async {
  late ByteData raw;
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')))
        .toImage();
    raw = (await image.toByteData())!;
    if (topShots.isNotEmpty) {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    }
    image.dispose();
  });
  return _Frame(raw);
}

/// Nothing black at the top in this frame, the page starts at the very top
/// edge (its own colour behind the time), and the time, signal and battery
/// are dark over a light page.
Future<void> _check(WidgetTester tester, String name, {double top = 62}) async {
  final frame = await _look(tester, name);
  if (_onlyLook) return;
  var black = 0;
  for (var x = 6; x < _width - 6; x++) {
    for (final y in [1, 4, top ~/ 2, top.toInt() - 2, top.toInt() + 10]) {
      if (frame.black(x, y)) black++;
    }
  }
  expect(black, 0, reason: '$name: black at the top');
  final page = find.byKey(_pageKey);
  if (page.evaluate().isNotEmpty) {
    expect(
      tester.getTopLeft(page).dy,
      0,
      reason: '$name: page not at the edge',
    );
  }
  final island = find.byKey(const ValueKey<String>('home-island'));
  if (island.evaluate().isNotEmpty) {
    expect(tester.getTopLeft(island).dy, top + 14, reason: '$name: Home moved');
  }
  if (frame.page(_width ~/ 2, top ~/ 2)) {
    expect(statusIcons(), Brightness.dark, reason: '$name: status bar text');
  }
}

/// The page's own content starts under the time: the inset is given back.
void _insetGivenBack(WidgetTester tester, double top) {
  final page = find.byKey(_pageKey);
  if (page.evaluate().isEmpty) return;
  expect(
    MediaQuery.paddingOf(tester.element(find.text('Page'))).top,
    top,
    reason: 'the page pads for the time itself, once',
  );
}

Future<void> _walk(WidgetTester tester, String name, {double top = 62}) async {
  await tester.pump();
  for (var ms = 0; ms <= 600; ms += 50) {
    final at = ms.toString().padLeft(3, '0');
    await _check(tester, '$name-$at', top: top);
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  final routes = <String, Route<dynamic> Function()>{
    'material': () => MaterialPageRoute<void>(builder: (_) => const _Page()),
    'right-to-left': () => RightToLeftTransition(const _Page()),
    'menu-page': () => driverMenuRouteForTest(const _Page()),
    'trip': () => ActiveRideTransition(const _Page()),
  };

  for (final (top, online) in [(62.0, false), (59.0, false), (62.0, true)]) {
    for (final entry in routes.entries) {
      final name = '${entry.key}-${top.toInt()}${online ? '-online' : ''}';
      testWidgets('iPhone: no black strip while a page comes and goes: $name', (
        tester,
      ) async {
        final (nav, session) = await pumpTop(tester, top: top);
        session.setOnline(online);
        await topFrames(tester, 3);
        nav.currentState!.push(entry.value()).ignore();
        await _walk(tester, '$name-forward', top: top);
        _insetGivenBack(tester, top);
        expect(find.text("You're online"), findsNothing);
        nav.currentState!.pop();
        await _walk(tester, '$name-back', top: top);
        expect(find.byKey(_pageKey), findsNothing);
        await endTop(tester);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    if (online) continue;
    testWidgets('iPhone: finger swipe back, given up, then done: $top', (
      tester,
    ) async {
      final (nav, _) = await pumpTop(tester, top: top);
      nav.currentState!.push(routes['material']!()).ignore();
      await topFrames(tester, 10);
      for (final (name, steps) in [('given-up', 4), ('done', 7)]) {
        final finger = await tester.startGesture(const Offset(3, 400));
        for (var i = 0; i < steps; i++) {
          await finger.moveBy(const Offset(40, 0));
          await tester.pump(const Duration(milliseconds: 100));
          await _check(tester, 'swipe-${top.toInt()}-$name-drag$i', top: top);
        }
        await tester.pump(const Duration(milliseconds: 300));
        await finger.up();
        await _walk(tester, 'swipe-${top.toInt()}-$name-end', top: top);
      }
      expect(find.byKey(_pageKey), findsNothing);
      await endTop(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('Android: no black strip in any frame', (tester) async {
    final (nav, _) = await pumpTop(tester, top: 24);
    nav.currentState!.push(routes['material']!()).ignore();
    await tester.pump();
    for (var ms = 0; ms <= 500; ms += 50) {
      await _check(tester, 'android-forward-$ms', top: 24);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _check(tester, 'android-there', top: 24);
    nav.currentState!.pop();
    await topFrames(tester, 8);
    await _check(tester, 'android-home', top: 24);
    await endTop(tester);
  });

  testWidgets('a page from below has no black band on its top edge', (
    tester,
  ) async {
    final (nav, _) = await pumpTop(tester);
    nav.currentState!.push(BottomToTopTransition(const _Page())).ignore();
    Future<void> walk(String name) async {
      await tester.pump();
      for (var ms = 0; ms <= 400; ms += 50) {
        final frame = await _look(tester, 'up-$name-$ms');
        for (var y = 1; y < 860; y += 3) {
          expect(frame.black(300, y), isFalse, reason: '$name $ms ms, y $y');
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await walk('forward');
    nav.currentState!.pop();
    await walk('back');
    await endTop(tester);
  });

  testWidgets('the menu and a dialog over Home bring no strip', (tester) async {
    final (nav, _) = await pumpTop(tester);
    tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
    await _walk(tester, 'drawer');
    nav.currentState!.pop();
    await _walk(tester, 'drawer-closing');
    unawaited(
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => const AlertDialog(title: Text('Question')),
      ),
    );
    await _walk(tester, 'dialog');
    await endTop(tester);
  });

  testWidgets('a sheet still ends under the time', (tester) async {
    final (nav, session) = await pumpTop(tester);
    session.setOnline(true);
    nav.currentState!.push(routes['trip']!()).ignore();
    await topFrames(tester, 5);
    final page = tester.element(find.byKey(_pageKey));
    const tall = SizedBox(key: ValueKey('tall'), height: 2000);
    for (final open in <void Function()>[
      () => showModalBottomSheet<void>(
        context: page,
        isScrollControlled: true,
        builder: (_) => tall,
      ).ignore(),
      () => showMoveraModalSheet<void>(
        context: page,
        heightFactor: 1,
        builder: (_) => tall,
      ).ignore(),
    ]) {
      open();
      await topFrames(tester, 6);
      expect(tester.getTopLeft(find.byKey(const ValueKey('tall'))).dy, 62);
      nav.currentState!.pop();
      await topFrames(tester, 5);
    }
    showPickupPinSheet(
      page,
      submit: (_) => Completer<PickupPinOutcome>().future,
    ).ignore();
    await topFrames(tester, 6);
    final sheet = find.byKey(const ValueKey('pickup-pin-screen'));
    expect(tester.getTopLeft(sheet).dy, greaterThanOrEqualTo(62));
    await endTop(tester);
  });

  testWidgets('Home itself: neither the Radar list nor the map has a strip, '
      'in the first frame and after', (tester) async {
    final map = ValueNotifier(true);
    await pumpTop(
      tester,
      home: ValueListenableBuilder<bool>(
        valueListenable: map,
        builder: (_, value, _) => HomeEdgeFrame(
          map: value,
          child: value
              ? const ColoredBox(color: Color(0xFFCDEBCB))
              : const _Page(),
        ),
      ),
    );
    await _check(tester, 'home-map');
    for (final value in [false, true]) {
      map.value = value;
      await tester.pump();
      await _check(tester, 'home-${value ? 'map' : 'list'}-first');
      await tester.pump(const Duration(milliseconds: 50));
      await _check(tester, 'home-${value ? 'map' : 'list'}-then');
    }
    await endTop(tester);
  });

  testWidgets('"Your position is old" stays, under the time, on a page', (
    tester,
  ) async {
    final (nav, _) = await pumpTop(tester);
    nav.currentState!.push(routes['material']!()).ignore();
    await topFrames(tester, 10);
    StalePositionWarning.instance.stale.value = true;
    addTearDown(() => StalePositionWarning.instance.stale.value = false);
    await topFrames(tester, 3);
    final banner = find.byType(StalePositionBanner);
    expect(banner, findsOneWidget);
    expect(
      tester.getTopLeft(banner).dy,
      0,
      reason: 'its colour behind the time',
    );
    expect(
      tester.getTopLeft(find.byKey(_pageKey)).dy,
      tester.getBottomLeft(banner).dy,
      reason: 'the page starts under it',
    );
    await endTop(tester);
  });
}
