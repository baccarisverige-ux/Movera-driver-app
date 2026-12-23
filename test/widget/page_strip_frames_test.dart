// Owner 2026-12-23: the black strip of the other screens "came back, but
// slowly", "half on it, after that the other half". The strip belongs to
// its page: every frame of a page coming and going is looked at here, pixel
// by pixel.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/ride/pickup_pin.dart';
import 'package:movera/presentation/driver/accept%20ride/pickup_pin_sheet.dart';
import 'package:movera/presentation/driver/content/home_top_edge.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:movera/widgets/movera_modal_sheet.dart';
import 'package:movera/widgets/navigation_transition.dart';

import 'home_top_harness.dart';

const _pageColour = Color(0xFFFF00FF);
const _pageKey = ValueKey<String>('test-page');
const _width = 402;
const _height = 874;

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

/// The strip is exactly as wide as the page under it, the page starts right
/// below it, and the status bar text is white once the strip is behind it.
Future<void> _check(
  WidgetTester tester,
  String name, {
  double top = 62,
  double label = 0,
}) async {
  final frame = await _look(tester, name);
  if (_onlyLook) return;
  var wrong = 0;
  for (var x = 6; x < _width - 6; x++) {
    // Near an edge the page's shadow and soft pixels are not counted.
    final near = [for (var i = -5; i <= 5; i++) frame.page(x + i, 300)];
    if (near.toSet().length > 1) continue;
    for (final y in [4, top ~/ 2, top.toInt() - 2]) {
      if (frame.black(x, y) != near.first) wrong++;
    }
  }
  expect(wrong, 0, reason: '$name: strip and page are not one piece');
  final page = find.byKey(_pageKey);
  if (page.evaluate().isNotEmpty) {
    expect(
      tester.getTopLeft(page).dy,
      top + label,
      reason: '$name: page jumped',
    );
  }
  final island = find.byKey(const ValueKey<String>('home-island'));
  if (island.evaluate().isNotEmpty) {
    expect(tester.getTopLeft(island).dy, top + 14, reason: '$name: Home moved');
  }
  final middle = [
    for (var i = -5; i <= 5; i++) frame.black(_width ~/ 2 + i, top ~/ 2),
  ];
  if (middle.toSet().length == 1) {
    expect(
      statusIcons(),
      middle.first ? Brightness.light : Brightness.dark,
      reason: '$name: status bar text',
    );
  }
}

Future<void> _walk(
  WidgetTester tester,
  String name, {
  double top = 62,
  double label = 0,
}) async {
  await tester.pump();
  for (var ms = 0; ms <= 600; ms += 50) {
    final at = ms.toString().padLeft(3, '0');
    await _check(tester, '$name-$at', top: top, label: label);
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
      testWidgets('iPhone: the strip comes and goes with its page: $name', (
        tester,
      ) async {
        final (nav, session) = await pumpTop(tester, top: top);
        session.setOnline(online);
        await topFrames(tester, 3);
        final label = online ? 18.0 : 0.0;
        nav.currentState!.push(entry.value()).ignore();
        await _walk(tester, '$name-forward', top: top, label: label);
        nav.currentState!.pop();
        await _walk(tester, '$name-back', top: top, label: label);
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

  testWidgets('Android: the page has its strip in every frame', (tester) async {
    final (nav, _) = await pumpTop(tester, top: 24);
    nav.currentState!.push(routes['material']!()).ignore();
    await tester.pump();
    for (var ms = 0; ms <= 500; ms += 50) {
      await _look(tester, 'android-forward-$ms');
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _check(tester, 'android-there', top: 24);
    nav.currentState!.pop();
    await topFrames(tester, 8);
    await _check(tester, 'android-home', top: 24);
    await endTop(tester);
  });

  testWidgets('a page from below brings its strip up on its top edge', (
    tester,
  ) async {
    final (nav, _) = await pumpTop(tester);
    nav.currentState!.push(BottomToTopTransition(const _Page())).ignore();
    Future<void> walk(String name) async {
      await tester.pump();
      for (var ms = 0; ms <= 400; ms += 50) {
        final frame = await _look(tester, 'up-$name-$ms');
        final page = find.byKey(_pageKey);
        final top = page.evaluate().isEmpty
            ? _height.toDouble()
            : tester.getTopLeft(page).dy - 62;
        for (var y = 4; y < 660; y += 3) {
          if ((y - top).abs() < 3 || (y - top - 62).abs() < 3) continue;
          expect(
            frame.black(300, y),
            y > top && y < top + 62,
            reason: '$name $ms ms, y $y, page from $top',
          );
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

  testWidgets('no sheet covers a part of the online strip', (tester) async {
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
      expect(tester.getTopLeft(find.byKey(const ValueKey('tall'))).dy, 80);
      nav.currentState!.pop();
      await topFrames(tester, 5);
    }
    showPickupPinSheet(
      page,
      submit: (_) => Completer<PickupPinOutcome>().future,
    ).ignore();
    await topFrames(tester, 6);
    final sheet = find.byKey(const ValueKey('pickup-pin-screen'));
    expect(tester.getTopLeft(sheet).dy, greaterThanOrEqualTo(80));
    await endTop(tester);
  });

  testWidgets('Home itself: the Radar list has the strip in its first frame, '
      'and the map is without it in the next', (tester) async {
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
}
