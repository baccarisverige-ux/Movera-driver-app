// T18 (owner approved, 27 Dec): the Home bar, the blue Go button, the
// quick pages window and the white top buttons.
//
// Pictures: HOME_SHEET_SHOTS=<dir> flutter test test/home_sheet/t18_home_bar_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/home/components/home_bar_icons.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/presentation/driver/scheduled rides/scheduled_rides.dart';
import 'package:movera/widgets/deferred_screen.dart';

import '_home.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

String _goText(WidgetTester tester) {
  final word = _key('home-go-word');
  final status = _key('home-go-status');
  final found = word.evaluate().isNotEmpty ? word : status;
  return tester.widget<Text>(found).data!;
}

void _tapGo(WidgetTester tester) => tester
    .widget<GestureDetector>(_key('trip-radar-touch-target'))
    .onTap
    ?.call();

void main() {
  testWidgets('the bar is flat and white: no notch, no radar rings', (
    tester,
  ) async {
    await pumpHome(tester, language: 'en');
    expect(_key('home-flat-bar'), findsOneWidget);
    final bar = tester.widget<ColoredBox>(_key('home-flat-bar'));
    expect(bar.color, Colors.white);
    expect(_key('dock-radar-ring'), findsNothing);
    expect(find.text('Tap to scan'), findsNothing);
    await shot(tester, 't18-01-home-go');
    await close(tester);
  });

  testWidgets('offline the blue button says "Go", half over the bar', (
    tester,
  ) async {
    await pumpHome(tester, language: 'en');
    expect(_goText(tester), 'Go');
    final blue = tester.widget<DecoratedBox>(_key('home-go-blue'));
    expect((blue.decoration as BoxDecoration).color, HomeGoLook.blue);
    expect(_key('home-go-ring'), findsOneWidget);
    expect(_key('home-go-light'), findsNothing);
    final button = tester.getRect(_key('home-go-button'));
    final bar = tester.getRect(_key('home-flat-bar'));
    expect(button.width, closeTo(HomeGoLook.size, 0.5));
    expect(button.center.dx, closeTo(bar.center.dx, 0.5));
    expect(button.center.dy - bar.top, closeTo(HomeGoLook.belowBarTop, 0.5));
    await close(tester);
  });

  testWidgets('one tap on "Go" goes online: charge, then ON and the light', (
    tester,
  ) async {
    final session = await pumpHome(tester, language: 'en');
    _tapGo(tester);
    await tester.pump();
    expect(session.isGoingOnline || session.isOnline, isTrue);
    // The going-online look is only the look while the go-online call
    // runs (New Year design 19: Go out, the loading circle, the light
    // once around the thin circle).
    session
      ..setOnline(false)
      ..beginGoingOnline();
    await tester.pump(const Duration(milliseconds: 800));
    expect(_key('home-go-charge'), findsOneWidget);
    expect(_key('home-go-spinner'), findsOneWidget);
    await shot(tester, 't18-02-charging');
    // Online before the light's one turn ends: it ends first (no flash,
    // no glow), then "ON" and today's light.
    session.completeGoingOnline();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_key('home-go-charge'), findsOneWidget);
    expect(_key('home-go-light'), findsNothing);
    expect(_key('home-go-flash'), findsNothing);
    await frames(tester, 20);
    expect(_key('home-go-charge'), findsNothing);
    expect(_goText(tester), 'ON');
    expect(_key('home-go-light'), findsOneWidget);
    expect(_key('home-go-hand'), findsNothing);
    await shot(tester, 't18-03-online');
    await close(tester);
  });

  testWidgets('online with the sheet down a tap does nothing', (tester) async {
    final session = await pumpHome(tester, language: 'en');
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 10);
    final tap = tester.widget<GestureDetector>(_key('trip-radar-touch-target'));
    expect(tap.onTap, isNull);
    await tester.tap(_key('home-go-button'), warnIfMissed: false);
    await frames(tester, 10);
    expect(session.isOnline, isTrue);
    expect(_goText(tester), 'ON');
    await close(tester);
  });

  testWidgets('sheet up: "OFF" with a stop hand, one tap goes offline', (
    tester,
  ) async {
    final session = await pumpHome(tester, language: 'en');
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 30);
    await open(tester);
    expect(_goText(tester), 'OFF');
    expect(_key('home-go-hand'), findsOneWidget);
    await shot(tester, 't18-04-sheet-up-off');
    _tapGo(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Go offline?'), findsNothing);
    expect(session.isOnline, isFalse);
    // New Year designs 22 + 25: the light stops, the loading circle turns
    // on the red button, then it disappears and "Go" comes back.
    expect(_key('home-go-light'), findsNothing);
    expect(_key('home-go-spinner'), findsOneWidget);
    await shot(tester, 't18-04b-going-offline');
    await frames(tester, 30);
    expect(_key('home-go-spinner'), findsNothing);
    expect(_goText(tester), 'Go');
    await close(tester);
  });

  testWidgets('offline with the sheet up a tap still goes online', (
    tester,
  ) async {
    final session = await pumpHome(tester, language: 'en');
    await open(tester);
    expect(_goText(tester), 'Go');
    await shot(tester, 't18-05-sheet-up-go');
    _tapGo(tester);
    await tester.pump();
    expect(session.isGoingOnline || session.isOnline, isTrue);
    await close(tester);
  });

  testWidgets('the arrows on the left open Preferences', (tester) async {
    await pumpHome(tester, language: 'en');
    expect(find.byType(HomeArrowsIcon), findsOneWidget);
    final arrows = tester.getRect(_key('home-bar-arrows-icon'));
    final bar = tester.getRect(_key('home-flat-bar'));
    expect(arrows.center.dx - bar.left, closeTo(HomeBarLook.side, 1));
    await tester.tap(_key('home-bar-preferences'));
    await frames(tester, 10);
    expect(find.byType(Preferences), findsOneWidget);
    await close(tester);
  });

  testWidgets('the Route and Chat icons left the bar', (tester) async {
    await pumpHome(tester, language: 'en');
    final bar = _key('home-flat-bar');
    expect(
      find.descendant(of: bar, matching: find.byType(GestureDetector)),
      findsNWidgets(2),
    );
    await close(tester);
  });

  group('the keypad opens the quick pages', () {
    Future<void> openPages(WidgetTester tester) async {
      expect(find.byType(HomeKeypadIcon), findsOneWidget);
      await tester.tap(_key('home-bar-quick-pages'));
      await frames(tester, 6);
    }

    testWidgets('four tiles in a glass window above the bar', (tester) async {
      await pumpHome(tester, language: 'en');
      final account = accountSessionOf(
        tester.element(find.byType(DriverHome)),
      )!;
      account.unreadNotifications.value = 3;
      await openPages(tester);
      expect(_key('home-quick-pages'), findsOneWidget);
      for (final key in [
        'home-quick-wallet',
        'home-quick-history',
        'home-quick-notifications',
        'home-quick-scheduled',
      ]) {
        expect(_key(key), findsOneWidget, reason: key);
      }
      expect(find.text('Wallet'), findsOneWidget);
      // The same red count as the Menu.
      expect(
        find.descendant(
          of: _key('home-quick-notifications-badge'),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      // DESIGN 28 (29 Dec): the window now sits in the middle of the
      // screen (ny_quick_pages_folder_test.dart), above the bar.
      final window = tester.getRect(_key('home-quick-pages'));
      final bar = tester.getRect(_key('home-flat-bar'));
      expect(window.bottom, lessThan(bar.top));
      expect(window.center.dx, closeTo(bar.center.dx, 1));
      await shot(tester, 't18-06-quick-pages');
      await close(tester);
    });

    testWidgets('a tap outside closes it', (tester) async {
      await pumpHome(tester, language: 'en');
      await openPages(tester);
      await tester.tapAt(const Offset(40, 200));
      await frames(tester, 6);
      expect(_key('home-quick-pages'), findsNothing);
      await close(tester);
    });

    for (final (key, page) in [
      ('home-quick-wallet', DeferredScreen),
      ('home-quick-history', DeferredScreen),
      ('home-quick-notifications', DeferredScreen),
      ('home-quick-scheduled', ScheduledRidesScreen),
    ]) {
      testWidgets('$key opens its page', (tester) async {
        await pumpHome(tester, language: 'en');
        await openPages(tester);
        await tester.tap(_key(key));
        await frames(tester, 10);
        expect(_key('home-quick-pages'), findsNothing);
        expect(find.byType(page), findsWidgets);
        await close(tester);
      });
    }
  });

  testWidgets('top: white menu, earnings and search, light grey edge', (
    tester,
  ) async {
    await pumpHome(tester, language: 'en');
    expect(find.byType(HomeMenuIcon), findsOneWidget);
    expect(_key('home-search-icon'), findsOneWidget);
    final surfaces = tester.widgetList<HomeTopSurface>(
      find.byType(HomeTopSurface),
    );
    expect(surfaces.length, greaterThanOrEqualTo(3));
    expect(HomeIslandLook.topIcons, const Color(0xFF35383F));
    expect(HomeIslandLook.edge, const Color(0xFFE4E6EB));
    await close(tester);
  });

  for (final (language, go, on, off) in [
    ('en', 'Go', 'ON', 'OFF'),
    ('fr', 'Go', 'ON', 'OFF'),
    ('sv', 'Go', 'PÅ', 'AV'),
  ]) {
    testWidgets('words in $language: $go, $on, $off', (tester) async {
      final session = await pumpHome(tester, language: language);
      expect(_goText(tester), go);
      session
        ..beginGoingOnline()
        ..completeGoingOnline();
      await frames(tester, 10);
      expect(_goText(tester), on);
      await open(tester);
      expect(_goText(tester), off);
      await close(tester);
    });
  }
}
