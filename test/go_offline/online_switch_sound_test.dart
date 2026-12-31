import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/sound/online_switch_sound.dart';
import 'package:movera/core/sound/phone_sound.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../widget/home_suite/_helpers.dart';

/// Owner 2026-11-26: a sound on going online / offline, quiet on silent
/// and with the driver's General volume at 0; no "Go offline?" question;
/// the sheet comes down only when it was up.
void main() {
  late List<String> alerts;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    OnlineSwitchSound.debugReset();
    alerts = <String>[];
    OnlineSwitchSound.debugAlert = alerts.add;
    PhoneSoundCheck.debugRead = () async => PhoneSound.on;
    OfferAlertSettings.reset();
  });

  tearDown(() {
    OnlineSwitchSound.debugReset();
    PhoneSoundCheck.debugRead = null;
    OfferAlertSettings.reset();
  });

  // New Year design 25 (owner 29 Dec 2026): today's sounds, cleaned again
  // (plan/sounds/radar-current-click/); the files of 27 Nov stay.
  test('owner 2026-11-27: the cleaned sounds play, the old files stay', () {
    expect(OnlineSwitchSound.online, 'sounds/radar_on_clean2.mp3');
    expect(OnlineSwitchSound.offline, 'sounds/radar_off_clean2.mp3');
    for (final f in <String>[
      'assets/${OnlineSwitchSound.online}',
      'assets/${OnlineSwitchSound.offline}',
      'assets/sounds/radar_on_clean.mp3',
      'assets/sounds/radar_off_clean.mp3',
      'assets/sounds/radar_on.mp3',
      'assets/sounds/radar_off.mp3',
    ]) {
      expect(File(f).existsSync(), isTrue, reason: f);
    }
  });

  test('online rises, offline falls, each with a light haptic', () async {
    await OnlineSwitchSound.wentOnline();
    await OnlineSwitchSound.wentOffline();
    expect(alerts, <String>[
      'haptic',
      'sound:${OnlineSwitchSound.online}',
      'haptic',
      'sound:${OnlineSwitchSound.offline}',
    ]);
  });

  test('the phone on silent: no sound', () async {
    PhoneSoundCheck.debugRead = () async => PhoneSound.off;
    await OnlineSwitchSound.wentOffline();
    expect(alerts, <String>['haptic']);
  });

  test('General volume at 0 in Sound & voice: no sound', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'movera_driver_settings_section_sound':
          '{"schemaVersion":1,"values":{"generalVolume":0.0,'
          '"own":["generalVolume"]}}',
    });
    await OnlineSwitchSound.wentOnline();
    expect(alerts, <String>['haptic']);
  });

  test('CRITICAL C: an old saved 0 (before this version) is not his '
      'choice: the sound plays', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'movera_driver_settings_section_sound':
          '{"schemaVersion":1,"values":{"generalVolume":0.0}}',
    });
    await OnlineSwitchSound.wentOnline();
    expect(alerts, <String>['haptic', 'sound:${OnlineSwitchSound.online}']);
  });

  test('Vibration off: no haptic, sound still plays', () async {
    OfferAlertSettings.vibrate.value = false;
    await OnlineSwitchSound.wentOnline();
    expect(alerts, <String>['sound:${OnlineSwitchSound.online}']);
  });

  testWidgets('Home: sheet up, one tap on OFF → offline, sheet down, sounds', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    await tester.pump();
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    // New Year designs 19 + 27: "ON" after the light's one turn, with
    // its sound; the thump came at the tap.
    await untilGoButtonOn(tester);
    expect(find.text('ON'), findsOneWidget);
    expect(alerts.first, 'sound:${OnlineSwitchSound.tap}');
    expect(alerts, contains('sound:${OnlineSwitchSound.online}'));

    await openPanel(tester);
    await tester.pump(const Duration(milliseconds: 400));
    final panel = tester.widget<SlidingUpPanel>(find.byType(SlidingUpPanel));
    expect(panel.controller!.panelPosition, greaterThan(0.5));
    // T18 (owner 27 Dec): sheet up the button reads "OFF" with a stop
    // hand and ONE tap goes offline (no hold any more).
    expect(find.text('Hold'), findsNothing);
    await holdRadarOff(tester);
    await advanceAnimation(tester, const Duration(milliseconds: 900));
    expect(find.text('Go offline?'), findsNothing);
    expect(find.text('Go'), findsOneWidget);
    expect(alerts.last, 'sound:${OnlineSwitchSound.offline}');
    expect(panel.controller!.panelPosition, closeTo(0, 0.02));
    expectNoException(tester);
  });

  // T18 (owner 27 Dec): sheet down never goes offline, not even a hold.
  testWidgets('Home: sheet down, a tap or a hold stays online', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    final panel = tester.widget<SlidingUpPanel>(find.byType(SlidingUpPanel));
    expect(panel.controller!.panelPosition, closeTo(0, 0.02));
    final sounds = alerts.length;
    await tester.tap(find.text('ON'));
    final hold = await tester.startGesture(tester.getCenter(find.text('ON')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await hold.up();
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    expect(find.text('Go offline?'), findsNothing);
    expect(find.text('ON'), findsOneWidget);
    expect(panel.controller!.panelPosition, closeTo(0, 0.02));
    expect(alerts.length, sounds);
    expectNoException(tester);
  });

  testWidgets('Home: sheet up, offline, tap → online, sheet comes down', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await openPanel(tester);
    await tester.pump(const Duration(milliseconds: 400));
    final panel = tester.widget<SlidingUpPanel>(find.byType(SlidingUpPanel));
    expect(panel.controller!.panelPosition, greaterThan(0.5));
    await tester.tap(find.text('Go'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await advanceAnimation(tester, const Duration(milliseconds: 520));
    await settleGoButton(tester);
    expect(find.text('ON'), findsOneWidget);
    expect(panel.controller!.panelPosition, closeTo(0, 0.02));
    expectNoException(tester);
  });

  testWidgets('Home: the sheet goes down in one smooth ease, no stop', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(tester, const Size(375, 812));
    await tester.tap(find.text('Go'));
    await tester.pump(const Duration(milliseconds: 1550));
    await openPanel(tester);
    await tester.pump(const Duration(milliseconds: 400));
    final panel = tester.widget<SlidingUpPanel>(find.byType(SlidingUpPanel));
    // T18 (owner 27 Dec): one tap on "OFF" goes offline.
    await tester.tap(
      find.byKey(const ValueKey<String>('trip-radar-touch-target')),
    );
    // New Year design 25: the sheet waits until the red button is gone.
    for (var i = 0; i < 220 && panel.controller!.panelPosition >= 1.0; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    var last = panel.controller!.panelPosition;
    expect(last, lessThan(1.0));
    // Every frame moves down until the end (no pause, no bounce).
    for (var t = 0; t < 520; t += 40) {
      await tester.pump(const Duration(milliseconds: 40));
      final now = panel.controller!.panelPosition;
      expect(now, lessThan(last), reason: 'at ${t + 40} ms');
      expect(now, greaterThanOrEqualTo(0));
      last = now;
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(panel.controller!.panelPosition, closeTo(0, 0.001));
    expectNoException(tester);
  });
}
