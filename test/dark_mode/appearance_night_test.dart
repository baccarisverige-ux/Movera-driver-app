import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/auth/phone_country_default.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/widgets/movera_modal_sheet.dart';
import 'package:movera/widgets/movera_page_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// TestFlight build 123, owner: "with Auto sometimes dark sometimes white,
/// and now it's night", and "dark, close and reopen the app: white again,
/// then dark". Once Auto has decided night, nothing sends it back to light
/// while it is night (a lost position, a new fix, the app paused and back,
/// the minute ticks), and a night start is dark from its first frame.
void main() {
  const stockholm = GeoPoint(59.3293, 18.0686);
  // 18:40 in Stockholm, sunset about 14:50.
  final night = DateTime.utc(2026, 12, 30, 17, 40);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppearance.resetForTest();
    DriverAppearance.enabledForTest = true;
    DriverAppearance.bootGround = (_) {};
    DriverStartPosition.clearMemory();
    StartCountryHints.reset();
  });
  tearDown(() {
    DriverAppearance.resetForTest();
    DriverStartPosition.clearMemory();
    StartCountryHints.reset();
  });

  testWidgets('Auto in Stockholm at night stays dark: position lost, a new '
      'fix, pause and resume, 30 minute ticks', (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    // The phone itself is set to light.
    t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    var now = night;
    DriverAppearance.clock = () => now;
    GeoPoint? live = stockholm;
    await t.runAsync(() => DriverAppearance.boot(live: () => live));
    final seen = <ThemeMode>[DriverAppearance.themeMode.value];
    void note() => seen.add(DriverAppearance.themeMode.value);
    DriverAppearance.themeMode.addListener(note);
    addTearDown(() => DriverAppearance.themeMode.removeListener(note));
    expect(DriverAppearance.themeMode.value, ThemeMode.dark);

    live = null; // offline, the reporter restarted: no fix for a while
    DriverAppearance.refresh();
    live = stockholm; // a new fix
    DriverAppearance.noteHomeFix(stockholm);
    live = null;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    for (var i = 0; i < 30; i++) {
      now = now.add(const Duration(minutes: 1));
      await t.pump(const Duration(minutes: 1));
    }
    seen.add(DriverAppearance.themeMode.value);
    expect(seen.toSet(), {ThemeMode.dark}, reason: '$seen');
    DriverAppearance.resetForTest(); // the minute timer
  });

  Future<List<Brightness>> firstFrames(WidgetTester t) async {
    final frames = <Brightness>[];
    await t.pumpWidget(
      ValueListenableBuilder<ThemeMode>(
        valueListenable: DriverAppearance.themeMode,
        builder: (_, mode, _) => MaterialApp(
          theme: moveraLightTheme(),
          darkTheme: moveraDarkTheme(),
          themeMode: mode,
          home: Builder(
            builder: (context) {
              frames.add(Theme.of(context).brightness);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    return frames;
  }

  testWidgets('a cold start at night with a saved position: the first '
      'frame is already dark', (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    SharedPreferences.setMockInitialValues({
      DriverStartPosition.key: jsonEncode({
        'lat': stockholm.latitude,
        'lng': stockholm.longitude,
      }),
    });
    // 14:30 UTC: night in Stockholm, day at this test's time-zone point.
    DriverAppearance.clock = () => DateTime.utc(2026, 12, 30, 14, 30);
    await t.runAsync(() => DriverAppearance.boot(live: () => null));
    final frames = await firstFrames(t);
    expect(frames.first, Brightness.dark, reason: 'no light frame: $frames');
    expect(frames.toSet(), {Brightness.dark});
    DriverAppearance.resetForTest();
  });

  testWidgets('a cold start at night with nothing saved, only the time '
      'zone: the first frame is already dark', (t) async {
    t.platformDispatcher.localeTestValue = const Locale('en', 'US');
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    DriverAppearance.clock = () => night;
    await t.runAsync(() => DriverAppearance.boot(live: () => null));
    final frames = await firstFrames(t);
    expect(frames.first, Brightness.dark, reason: 'no light frame: $frames');
    expect(frames.toSet(), {Brightness.dark});
    DriverAppearance.resetForTest();
  });

  testWidgets('the common dialogs and sheets opened from a dark app read '
      'dark', (t) async {
    final inside = <String, Brightness>{};
    late BuildContext app;
    await t.pumpWidget(
      MaterialApp(
        theme: moveraLightTheme(),
        darkTheme: moveraDarkTheme(),
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              app = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    Widget probe(String name) => Builder(
      builder: (context) {
        inside[name] = Theme.of(context).brightness;
        return const SizedBox(height: 40);
      },
    );
    final openers = <String, VoidCallback>{
      'showMoveraConfirm': () => showMoveraConfirm(
        app,
        title: 'T',
        body: 'B',
        cancel: 'C',
        confirm: 'O',
      ),
      'MoveraDialogTheme dialog': () => showDialog<void>(
        context: app,
        builder: (_) => MoveraDialogTheme(child: probe('MoveraDialogTheme')),
      ),
      'showMoveraSheet': () => showMoveraSheet<void>(
        context: app,
        title: 'T',
        builder: (_) => probe('showMoveraSheet'),
      ),
      'showMoveraModalSheet': () => showMoveraModalSheet<void>(
        context: app,
        builder: (_) => probe('showMoveraModalSheet'),
      ),
      'showModalBottomSheet': () => showModalBottomSheet<void>(
        context: app,
        builder: (_) => probe('showModalBottomSheet'),
      ),
    };
    for (final open in openers.entries) {
      open.value();
      await t.pumpAndSettle();
      if (open.key == 'showMoveraConfirm') {
        final dialog = find.byType(AlertDialog);
        expect(dialog, findsOneWidget);
        inside[open.key] = Theme.of(t.element(dialog)).brightness;
      }
      Navigator.of(app, rootNavigator: true).pop();
      await t.pumpAndSettle();
    }
    expect(inside.length, openers.length, reason: '$inside');
    expect(inside.values.toSet(), {Brightness.dark}, reason: '$inside');
  });
}
