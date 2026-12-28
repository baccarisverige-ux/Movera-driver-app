// Owner 2026-12-26 (approved picture version-small-1.png): the version stands
// only in the menu, at its very bottom, small and light, only the number
// ("1.0.0 (583)"); no longer on the Account page (there since 2026-11-11).
// It stays where it is while the two pages are swiped, and never covers a
// row: on a page that is too long it comes after the last row.
// Fail-before: "Version …" ended the Account page, the menu had no version.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/logging/crash_reports.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/profile/app_version_line.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/presentation/driver/side%20menu/side_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import '../menu/menu_pages.dart';

final _line = find.byKey(const ValueKey<String>('menu-app-version'));
final _dots = find.byKey(const ValueKey<String>('menu-page-dots'));
final _pages = find.byKey(const ValueKey<String>('menu-pages'));

Future<void> _menu(
  WidgetTester t, {
  Size size = const Size(393, 852),
  double text = 1,
  double bottom = 34,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: EdgeInsets.only(top: 40, bottom: bottom),
          viewPadding: EdgeInsets.only(top: 40, bottom: bottom),
          textScaler: TextScaler.linear(text),
        ),
        child: child!,
      ),
      home: const Scaffold(body: DriverSideMenu()),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the Account page shows no version', (t) async {
    final session = DriverSessionController(initialOnline: false);
    addTearDown(session.dispose);
    t.view.physicalSize = const Size(393, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: DriverRuntimeScope(
          session: session,
          homeBuilder: () => const Scaffold(body: Text('HOME')),
          logout: () async {},
          child: const DriverProfile(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Log out'), findsOneWidget);
    expect(find.byType(AppVersionLine), findsNothing);
    expect(find.textContaining('Version'), findsNothing);
    expect(find.text(AppVersionLine.short(driverAppVersion)), findsNothing);
  });

  testWidgets('the menu ends with it: small, light, only the number', (
    t,
  ) async {
    await _menu(t);
    final text = t.widget<Text>(_line);
    expect(text.data, AppVersionLine.short(driverAppVersion));
    expect(text.style!.fontSize, 9);
    expect(text.style!.color, const Color(0xFFA9AEB8));
    final box = t.getRect(_line);
    expect(box.center.dx, closeTo(393 / 2, .6));
    // The picture: its middle 33 above the bottom edge.
    expect(852 - box.center.dy, closeTo(33, 1));
    expect(box.top, greaterThan(t.getRect(_dots).bottom));
  });

  testWidgets('it stands still while the pages are swiped', (t) async {
    await _menu(t);
    final before = t.getRect(_line);
    final finger = await t.startGesture(t.getCenter(_pages));
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(-30, 0));
      await t.pump();
      // Both pages are on the screen: each shows its own part of the line.
      for (final e in _line.evaluate()) {
        final box = t.getRect(find.byWidget(e.widget));
        expect(box.left, closeTo(before.left, .01), reason: 'step $i');
        expect(box.top, before.top, reason: 'step $i');
      }
    }
    expect(_line, findsNWidgets(2), reason: 'the swipe did move the pages');
    await finger.up();
    await t.pumpAndSettle();
    await showMenuSecondPage(t);
    expect(find.text('Settings'), findsOneWidget);
    expect(t.getRect(_line), before);
  });

  testWidgets('above a tall button bar at the bottom', (t) async {
    await _menu(t, bottom: 48);
    expect(t.getRect(_line).bottom, lessThanOrEqualTo(852 - 48));
  });

  for (final (name, size, text) in [
    ('a short screen', const Size(320, 568), 1.0),
    ('large text', const Size(393, 852), 2.0),
  ]) {
    testWidgets('$name: it comes after the last row and covers nothing', (
      t,
    ) async {
      await _menu(t, size: size, text: text);
      final list = find.byKey(const PageStorageKey<String>('driver-menu-list'));
      await t.drag(list, const Offset(0, -2000));
      await t.pumpAndSettle();
      final box = t.getRect(_line);
      expect(box.top, greaterThan(t.getRect(_dots).bottom));
      expect(box.bottom, lessThanOrEqualTo(size.height));
      expect(
        box.top,
        greaterThan(t.getRect(find.text('Scheduled rides')).bottom),
      );
      expect(t.takeException(), isNull);
    });
  }

  test('a live build reads "1.0.0 (583)"; no build number → "1.0.0"', () {
    expect(AppVersionLine.short('1.0.0+583'), '1.0.0 (583)');
    expect(AppVersionLine.short('1.0.0'), '1.0.0');
    expect(AppVersionLine.short('dev'), 'dev');
  });
}
