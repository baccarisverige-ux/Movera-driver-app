import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/appearance/boot_ground_stub.dart' as phone;
import 'package:movera/core/appearance/driver_appearance.dart';
import 'package:movera/core/auth/phone_country_default.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// TestFlight 124, owner: "when close and reopen its black but for less than
/// second its white". The phone's own start screen follows the phone (white
/// on a light phone) until Flutter's first frame. The app now saves the look
/// it shows (`movera.bootLook`, `dark` or `light`); iOS (AppDelegate) and
/// Android (MainActivity) read it before the window shows and draw the
/// start screen in it. With the dark-mode flag off nothing is saved and the
/// saved look is taken away: the start screen follows the phone as before.
void main() {
  const stockholm = GeoPoint(59.3293, 18.0686);
  final night = DateTime.utc(2026, 12, 30, 17, 40); // after sunset
  final noon = DateTime.utc(2026, 12, 30, 11, 0);
  const key = 'movera.bootLook';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppearance.resetForTest();
    DriverAppearance.enabledForTest = true;
    DriverStartPosition.clearMemory();
    StartCountryHints.reset();
  });
  tearDown(() {
    DriverAppearance.resetForTest();
    DriverStartPosition.clearMemory();
    StartCountryHints.reset();
  });

  Future<String?> saved() async {
    // The write is not awaited by the app: let it land.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return (await SharedPreferences.getInstance()).getString(key);
  }

  testWidgets('a night start saves dark at boot; by day light', (t) async {
    DriverAppearance.clock = () => night;
    await t.runAsync(() async {
      await DriverAppearance.boot(live: () => stockholm);
      expect(await saved(), 'dark');
    });
    DriverAppearance.resetForTest();
    DriverAppearance.enabledForTest = true;
    DriverAppearance.clock = () => noon;
    await t.runAsync(() async {
      await DriverAppearance.boot(live: () => stockholm);
      expect(await saved(), 'light');
    });
    DriverAppearance.resetForTest();
  });

  testWidgets('every change is saved: a pick, and Auto at sunset', (t) async {
    var now = noon;
    DriverAppearance.clock = () => now;
    await t.runAsync(() async {
      await DriverAppearance.boot(live: () => stockholm);
      expect(await saved(), 'light');
      await DriverAppearance.choose(AppearanceMode.dark);
      expect(await saved(), 'dark');
      await DriverAppearance.choose(AppearanceMode.light);
      expect(await saved(), 'light');
      await DriverAppearance.choose(AppearanceMode.auto);
      now = night; // the sun sets: the minute tick
      DriverAppearance.refresh();
      expect(await saved(), 'dark');
    });
    DriverAppearance.resetForTest();
  });

  testWidgets('flag off: the saved look is taken away, nothing is written', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({key: 'dark'});
    DriverAppearance.enabledForTest = false;
    await t.runAsync(() async {
      DriverAppearance.bootOff();
      expect(await saved(), isNull);
      // Flag off, a refresh (none happens in the app) writes nothing.
      DriverAppearance.refresh();
      expect(await saved(), isNull);
    });
  });

  group('the next two switch moments (owner: "the color of the mode in that '
      'moment")', () {
    const one = 'movera.bootLookSwitch1';
    const two = 'movera.bootLookSwitch2';

    Future<(int?, int?)> switches() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final store = await SharedPreferences.getInstance();
      int? read(String k) => int.tryParse(store.getString(k) ?? '');
      return (read(one), read(two));
    }

    ThemeMode at(int ms) => DriverAppearance.themeModeFor(
      AppearanceMode.auto,
      now: DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      position: stockholm,
    );

    testWidgets('Auto by day: the next sunset and sunrise, the very moments '
        'the app turns', (t) async {
      DriverAppearance.clock = () => noon;
      await t.runAsync(() async {
        await DriverAppearance.boot(live: () => stockholm);
        final (s1, s2) = await switches();
        expect(s1, isNotNull);
        expect(s2, isNotNull);
        expect(s1!, greaterThan(noon.millisecondsSinceEpoch));
        expect(s2!, greaterThan(s1));
        // The app's own rule turns at these moments (to the second).
        expect(at(s1 - 1000), ThemeMode.light);
        expect(at(s1), ThemeMode.dark);
        expect(at(s2 - 1000), ThemeMode.dark);
        expect(at(s2), ThemeMode.light);
        // Stockholm, 30 Dec: sunset about 14:50 local, sunrise about 08:45.
        expect(DateTime.fromMillisecondsSinceEpoch(s1, isUtc: true).hour, 13);
      });
      DriverAppearance.resetForTest();
    });

    testWidgets('Auto at night: the next sunrise first', (t) async {
      DriverAppearance.clock = () => night;
      await t.runAsync(() async {
        await DriverAppearance.boot(live: () => stockholm);
        final (s1, s2) = await switches();
        expect(at(s1! - 1000), ThemeMode.dark);
        expect(at(s1), ThemeMode.light);
        expect(at(s2! - 1000), ThemeMode.light);
        expect(at(s2), ThemeMode.dark);
      });
      DriverAppearance.resetForTest();
    });

    testWidgets('a Light or Dark pick saves none and takes old ones away; '
        'back to Auto saves them; a resume re-saves', (t) async {
      var now = noon;
      DriverAppearance.clock = () => now;
      await t.runAsync(() async {
        await DriverAppearance.boot(live: () => stockholm);
        final (first, _) = await switches();
        expect(first, isNotNull);
        await DriverAppearance.choose(AppearanceMode.dark);
        expect(await switches(), (null, null));
        await DriverAppearance.choose(AppearanceMode.light);
        expect(await switches(), (null, null));
        await DriverAppearance.choose(AppearanceMode.auto);
        expect((await switches()).$1, first);
        // The app comes back after the sunset: the next ones.
        now = night;
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final (s1, _) = await switches();
        expect(s1, greaterThan(night.millisecondsSinceEpoch));
        expect(at(s1!), ThemeMode.light, reason: 'the next sunrise');
      });
      DriverAppearance.resetForTest();
    });

    testWidgets('flag off: the moments go with the look', (t) async {
      SharedPreferences.setMockInitialValues({key: 'dark', one: '1', two: '2'});
      DriverAppearance.enabledForTest = false;
      await t.runAsync(() async {
        DriverAppearance.bootOff();
        expect(await saved(), isNull);
        expect(await switches(), (null, null));
      });
    });
  });

  test('main(): flag on boots the look, flag off takes the saved look away; '
      'the boot trace wraps everything before runApp', () {
    final main = File('lib/main.dart').readAsStringSync();
    final start = main.indexOf('Future<void> main() async {');
    final run = main.indexOf('runApp(const MoveraApp());');
    final body = main.substring(start, run);
    expect(
      body.indexOf('markBootStart();'),
      lessThan(body.indexOf('PreviewMode.readFromUrl();')),
      reason: 'the clock starts first',
    );
    expect(body, contains('DriverAppearance.bootOff();'));
    expect(
      body.trimRight().endsWith('traceBootDone();'),
      isTrue,
      reason: 'the trace line right before runApp',
    );
  });

  test('boot trace: one app/start line, kind boot, the milliseconds; no '
      'position or personal field', () async {
    final before = TraceLog.instance.events.length;
    phone.markBootStart();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    phone.traceBootDone();
    final added = TraceLog.instance.events.skip(before).toList();
    expect(added, hasLength(1));
    final e = added.single;
    expect((e.a, e.n), ('app', 'start'));
    expect(e.f.keys.toSet(), {'kind', 'ms'});
    expect(e.f['kind'], 'boot');
    expect(e.f['ms'], isA<int>());
    expect(e.f['ms'] as int, greaterThanOrEqualTo(5));
  });

  test('the phones read the same key; dark and light both turn them', () {
    final ios = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(ios, contains('"flutter.$key"'));
    // Owner (TestFlight 124): "Start With the color of the mode in that
    // moment": both ways, the saved look whatever the phone's setting.
    expect(ios, contains('"dark" ? .dark : .light'));
    expect(ios, contains('saved == "dark" || saved == "light"'));
    // Given back after Flutter's first frame (dialogs, keyboard: the phone).
    expect(ios, contains('setFlutterViewDidRenderCallback'));
    expect(ios, contains('overrideUserInterfaceStyle = .unspecified'));
    // The crash catcher stays first.
    final launch = ios.indexOf('didFinishLaunchingWithOptions');
    expect(
      ios.indexOf('MoveraCrashCatcher.install()', launch),
      lessThan(ios.indexOf('AppDelegate.bootLookNow(', launch)),
    );
    final look = File(
      'android/app/src/main/kotlin/se/movera/driver/MoveraBootLook.kt',
    ).readAsStringSync();
    expect(look, contains('"flutter.$key"'));
    expect(look, contains('"flutter.movera.bootLookSwitch1"'));
    expect(look, contains('"flutter.movera.bootLookSwitch2"'));
    // iOS: the same decision by the phone's clock.
    expect(ios, contains('"flutter.movera.bootLookSwitch1"'));
    expect(ios, contains('"flutter.movera.bootLookSwitch2"'));
    expect(ios, contains('36 * 3600 * 1000'));
    expect(look, contains('"FlutterSharedPreferences"'));
    // Android both ways: fixed light and dark grounds and splash themes
    // (never the values-night colour).
    final activity = File(
      'android/app/src/main/kotlin/se/movera/driver/MainActivity.kt',
    ).readAsStringSync();
    expect(activity, contains('R.color.movera_launch_light'));
    expect(activity, contains('R.style.LaunchThemeLight'));
    final colours = File(
      'android/app/src/main/res/values/colors.xml',
    ).readAsStringSync();
    expect(colours, contains('<color name="movera_launch_light">#FFFFFFFF'));
    expect(
      File(
        'android/app/src/main/res/values-night/colors.xml',
      ).readAsStringSync(),
      isNot(contains('movera_launch_light')),
      reason: 'the light start colour is fixed, not the night one',
    );
  });
}
