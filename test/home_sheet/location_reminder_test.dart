// Owner 2026-12-25 (location-reminder.png, "Yes, approve it"): location off,
// not allowed or only approximate is a reminder in the Home sheet, which
// opens by itself; no white box on the map. And "after the user click open
// setting and change to always, the notification doesn't disappear".
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/home/components/home_reason_card.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';

import '_home.dart';

/// The phone's location switches; a read is never answered, so only what the
/// phone says about them can take the reminder away.
class _Phone extends GeolocatorPlatform {
  bool on = true;
  LocationPermission allowed = LocationPermission.whileInUse;
  LocationAccuracyStatus accuracy = LocationAccuracyStatus.precise;
  int streams = 0;
  @override
  Future<bool> isLocationServiceEnabled() async => on;
  @override
  Future<LocationPermission> checkPermission() async => allowed;
  @override
  Future<LocationPermission> requestPermission() async => allowed;
  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async => accuracy;
  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => null;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      Completer<Position>().future;
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    streams++;
    return StreamController<Position>().stream;
  }
}

final _reminder = find.byKey(const ValueKey('home-reminder-phone'));

double _sheet(WidgetTester tester) => panel(tester).panelPosition;

Future<void> _away(WidgetTester tester, void Function() settings) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await frames(tester, 3);
  settings();
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await frames(tester, 3);
}

/// The unanswered read ends first.
Future<void> _end(WidgetTester tester) async {
  await close(tester);
  await frames(tester, 130);
}

void main() {
  late _Phone phone;
  final before = GeolocatorPlatform.instance;
  setUp(() {
    DriverLocationService.resetForTesting();
    GeolocatorPlatform.instance = phone = _Phone();
  });
  tearDown(() {
    GeolocatorPlatform.instance = before;
    DriverLocationService.resetForTesting();
  });

  Future<DriverSessionController> home(
    WidgetTester tester, {
    List<Map<String, dynamic>> reminders = const [],
    String language = 'sv',
    Size size = iPhone,
    double text = 1,
    DriverLocationRepository location = const DriverLocationService(),
  }) => pumpHome(
    tester,
    reminders: reminders,
    language: language,
    size: size,
    text: text,
    location: location,
  );

  for (final (name, off, on) in <(String, void Function(), void Function())>[
    (
      'not allowed, then While Using',
      () => phone.allowed = LocationPermission.deniedForever,
      () => phone.allowed = LocationPermission.whileInUse,
    ),
    (
      'not allowed, then Always',
      () => phone.allowed = LocationPermission.deniedForever,
      () => phone.allowed = LocationPermission.always,
    ),
    ('location off, then on', () => phone.on = false, () => phone.on = true),
    (
      'approximate, then precise',
      () => phone.accuracy = LocationAccuracyStatus.reduced,
      () => phone.accuracy = LocationAccuracyStatus.precise,
    ),
  ]) {
    testWidgets('$name in Settings: back in the app the reminder is gone at '
        'once, the position stream runs, Go online works', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      off();
      final session = await home(tester);
      expect(_reminder, findsOneWidget);
      expect(phone.streams, 0);
      await _away(tester, on);
      expect(_reminder, findsNothing);
      expect(phone.streams, greaterThan(0));
      await tester.tap(find.byType(HomeGoButton).last);
      await frames(tester, 3);
      expect(session.isGoingOnline || session.isOnline, isTrue);
      expect(_reminder, findsNothing);
      await _end(tester);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('the sheet opens by itself once; closed it stays closed, also '
      'after coming back; a touch on the radar opens it again', (tester) async {
    phone.on = false;
    final session = await home(tester);
    expect(_sheet(tester), greaterThan(0.99));
    expect(find.text(tr.locationRequired).hitTestable(), findsOneWidget);
    expect(find.text(tr.locationOpenSettings).hitTestable(), findsOneWidget);
    expect(find.byType(HomeReasonCard), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-sheet-close')));
    await frames(tester, 20);
    expect(_sheet(tester), lessThan(0.01));
    await _away(tester, () {});
    await frames(tester, 20);
    expect(_sheet(tester), lessThan(0.01));
    expect(find.byType(HomeReasonCard), findsNothing);
    await tester.tap(find.byType(HomeGoButton).last);
    await frames(tester, 20);
    expect(_sheet(tester), greaterThan(0.99));
    expect(_reminder, findsOneWidget);
    expect(session.isGoingOnline, isFalse);
    await close(tester);
  });

  testWidgets('during a ride the sheet does not open by itself', (
    tester,
  ) async {
    final session = await home(tester);
    session.beginTrip('t1');
    await frames(tester, 3);
    await _away(tester, () => phone.on = false);
    await frames(tester, 20);
    expect(_sheet(tester), lessThan(0.01));
    await _end(tester);
  });

  testWidgets('several reminders: location stands first, each has its button; '
      'a screen reader hears the whole sentence', (tester) async {
    final semantics = tester.ensureSemantics();
    phone.accuracy = LocationAccuracyStatus.reduced;
    await home(tester, reminders: email);
    expect(find.text(tr.remTitle(2)), findsOneWidget);
    expect(
      tester.getTopLeft(_reminder).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('home-reminder-0'))).dy,
      ),
    );
    expect(find.byType(HomeSheetButton), findsNWidgets(2));
    expect(
      find.bySemanticsLabel(RegExp(RegExp.escape(tr.preciseLocationOff))),
      findsWidgets,
    );
    await shot(tester, 'loc-several-sv');
    semantics.dispose();
    await close(tester);
  });

  testWidgets('every case in sv, fr, en, large text and on a small phone', (
    tester,
  ) async {
    for (final (name, set, words, action)
        in <(String, void Function(), String Function(), String Function())>[
          (
            'off',
            () => phone.on = false,
            () => tr.locationRequired,
            () => tr.locationOpenSettings,
          ),
          (
            'blocked',
            () => phone.allowed = LocationPermission.deniedForever,
            () => tr.locationBlockedSettings,
            () => tr.settings,
          ),
          (
            'denied',
            () => phone.allowed = LocationPermission.denied,
            () => tr.locationNotAllowed,
            () => tr.allowLocation,
          ),
          (
            'approximate',
            () => phone.accuracy = LocationAccuracyStatus.reduced,
            () => tr.preciseLocationOff,
            () => tr.settings,
          ),
        ]) {
      for (final (at, language, size, text) in [
        ('sv', 'sv', iPhone, 1.0),
        ('fr', 'fr', iPhone, 1.0),
        ('en', 'en', iPhone, 1.0),
        ('small-fr', 'fr', smallPhone, 1.0),
        ('small-200-fr', 'fr', smallPhone, 2.0),
      ]) {
        phone
          ..on = true
          ..allowed = LocationPermission.whileInUse
          ..accuracy = LocationAccuracyStatus.precise;
        DriverLocationService.resetForTesting();
        set();
        await home(tester, language: language, size: size, text: text);
        expect(_sheet(tester), greaterThan(0.99), reason: '$name $at');
        final first = words().split('. ').first;
        expect(find.text(first), findsOneWidget, reason: '$name $at');
        expect(
          find.descendant(of: _reminder, matching: find.text(action())),
          findsOneWidget,
          reason: '$name $at',
        );
        expect(tester.takeException(), isNull, reason: '$name $at');
        await shot(tester, 'loc-$name-$at');
        await close(tester);
      }
    }
  });
}
