import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/driver_app_config.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/fix_freshness.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/driver_location_service.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/content/stale_position_banner.dart';

/// Stale standing fix (2026-12-11): a still phone in the background got
/// new OS fixes rarely, every tick re-sent the last one with its old time,
/// and the server dropped the driver after 5 minutes while the app still
/// said "online".
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Map<String, dynamic>> bodies;
  late List<(String, String, Map<String, Object?>)> trace;
  late List<MethodCall> notices;
  late StalePositionWarning warning;
  const channel = MethodChannel(StalePositionWarning.channelName);

  ApiClient api() => ApiClient(
    client: MockClient((request) async {
      if (request.url.path == LiveLocationReporter.locationPath) {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return http.Response(
        jsonEncode({'accepted': 1}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );

  setUp(() {
    bodies = [];
    trace = [];
    notices = [];
    warning = StalePositionWarning(channel: channel, notifies: () => true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          notices.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Map<String, dynamic> lastSent() =>
      ((bodies.last['fixes'] as List).last as Map).cast<String, dynamic>();

  ({LiveLocationReporter reporter, _QuietGps gps, _Clock clock}) build({
    bool markResent = false,
    bool inFront = false,
    bool onBoard = false,
    _Clock? clock,
  }) {
    final c = clock ?? _Clock(DateTime.utc(2026, 12, 11, 12));
    final gps = _QuietGps(c);
    final reporter = LiveLocationReporter(
      api: api(),
      location: gps,
      every: const Duration(hours: 1),
      now: c.call,
      restampHeldFix: false,
      telemetry: FixTelemetry(
        sink: (a, n, f) => trace.add((a, n, f)),
        now: c.call,
      ),
      warning: warning,
      markResent: markResent,
      inFront: () => inFront,
      riderOnBoard: () => onBoard,
      recoveryRead: gps.recoveryRead,
    );
    return (reporter: reporter, gps: gps, clock: c);
  }

  group('item 1: telemetry', () {
    test('each tick says fresh, read once or re-sent with its age, '
        'never a coordinate', () async {
      final t = build();
      t.reporter.start();
      await pumpEventQueue();
      // The stream gives a fix: fresh.
      t.gps.emit();
      await pumpEventQueue();
      t.clock.advance(const Duration(seconds: 10));
      await t.reporter.sendNow();
      // The stream goes quiet; the one-shot answers once.
      t.clock.advance(const Duration(seconds: 20));
      t.gps.oneShot = true;
      await t.reporter.sendNow();
      // Then nothing at all: the last OS fix goes again.
      t.gps.oneShot = false;
      t.gps.recovers = false;
      t.clock.advance(const Duration(seconds: 70));
      await t.reporter.sendNow();
      final ticks = trace.where((e) => e.$3['kind'] == 'fix').toList();
      expect(ticks.map((e) => e.$3['source']), [
        'none', // the start tick, before any fix
        'fresh',
        'read_once',
        'resent',
      ]);
      for (final e in ticks) {
        expect(e.$1, 'perm');
        expect(e.$2, 'location');
        expect(
          e.$3.keys.toSet().difference({
            'kind',
            'source',
            'ms',
            'state',
            'count',
          }),
          isEmpty,
        );
        expect(e.$3.toString(), isNot(contains('59.33')));
      }
      expect(ticks[1].$3['ms'], 10000);
      expect(ticks[3].$3['ms'], 70000, reason: 'the re-sent fix is 70 s old');
      expect(ticks[3].$3['state'], 'back');
      t.reporter.stop();
    });

    test('a steady state is written once a minute, not every tick', () {
      var now = DateTime.utc(2026, 12, 11);
      final events = <Map<String, Object?>>[];
      final telemetry = FixTelemetry(
        sink: (_, _, f) => events.add(f),
        now: () => now,
      );
      for (var i = 0; i < 6; i++) {
        telemetry.tick(
          FixSource.fresh,
          const Duration(seconds: 2),
          inFront: true,
        );
        now = now.add(const Duration(seconds: 10));
      }
      expect(events, hasLength(1));
      telemetry.tick(
        FixSource.fresh,
        const Duration(seconds: 2),
        inFront: true,
      );
      expect(events, hasLength(2), reason: '60 s later');
      expect(events.last['count'], 6);
      telemetry.tick(
        FixSource.resent,
        const Duration(seconds: 40),
        inFront: true,
      );
      expect(events, hasLength(3), reason: 'a new source is written at once');
    });

    test('the trace allow-list keeps every field', () {
      final kept = TraceScrub.fields({
        'kind': 'fix',
        'source': 'read_once',
        'ms': 123456,
        'state': 'back',
        'count': 3,
      });
      expect(kept, hasLength(5));
    });
  });

  group('item 2: a quiet stream is recovered', () {
    test('back-off: 30 s, then doubled up to 5 min, reset by a fresh fix', () {
      var now = DateTime.utc(2026, 12, 11);
      final r = FixRecovery(now: () => now);
      expect(r.due(const Duration(seconds: 20)), isFalse);
      expect(r.due(const Duration(seconds: 30)), isTrue);
      now = now.add(const Duration(seconds: 10));
      expect(r.due(const Duration(seconds: 40)), isFalse);
      now = now.add(const Duration(seconds: 20));
      expect(r.due(const Duration(seconds: 60)), isTrue); // after 30 s
      now = now.add(const Duration(seconds: 59));
      expect(r.due(const Duration(minutes: 2)), isFalse);
      now = now.add(const Duration(seconds: 1));
      expect(r.due(const Duration(minutes: 2)), isTrue); // after 60 s
      for (var i = 0; i < 10; i++) {
        now = now.add(FixRecovery.maxBackoff);
        expect(r.due(const Duration(hours: 1)), isTrue);
      }
      now = now.add(FixRecovery.maxBackoff - const Duration(seconds: 1));
      expect(r.due(const Duration(hours: 1)), isFalse, reason: 'capped');
      expect(r.due(const Duration(seconds: 5)), isFalse);
      expect(r.tries, 13, reason: 'a restart alone does not reset');
      r.reset(); // a fresh fix
      expect(r.tries, 0);
      expect(r.due(const Duration(seconds: 30)), isTrue);
    });

    test('in front: the stream is restarted and the GPS asked once; '
        'not again before the back-off', () async {
      final t = build(inFront: true);
      t.reporter.start();
      await pumpEventQueue();
      expect(t.gps.watches, 1);
      t.gps.emit();
      await pumpEventQueue();
      t.clock.advance(const Duration(seconds: 30));
      await t.reporter.sendNow();
      expect(t.gps.watches, 2, reason: 'restarted');
      expect(t.gps.recoveryReads, 1);
      expect(t.gps.cancels, 1);
      t.clock.advance(const Duration(seconds: 10));
      await t.reporter.sendNow();
      expect(t.gps.watches, 2, reason: 'no tight loop');
      expect(t.gps.recoveryReads, 1);
      expect(t.gps.plainReads, greaterThan(0));
      t.reporter.stop();
    });

    test(
      'in the background the running stream is kept; the GPS is asked',
      () async {
        final t = build();
        t.reporter.start();
        await pumpEventQueue();
        t.gps.emit();
        await pumpEventQueue();
        t.clock.advance(const Duration(seconds: 30));
        await t.reporter.sendNow();
        expect(t.gps.watches, 1, reason: 'never closed in the background');
        expect(t.gps.cancels, 0);
        expect(t.gps.recoveryReads, 1);
        expect(lastSent()['measuredAt'], t.clock.now.toIso8601String());
        t.reporter.stop();
      },
    );

    test('Android: the recovery read uses the GPS provider; the online '
        'stream keeps fused unless the flag is on', () {
      final recovery = DriverLocationService.recoverySettings();
      expect(recovery.forceLocationManager, isTrue);
      final online = DriverLocationService.onlineSettings(
        platform: TargetPlatform.android,
        notificationTitle: 'Movera is online',
        notificationText: 'text',
      );
      expect((online as AndroidSettings).forceLocationManager, isFalse);
      final gps = DriverLocationService.onlineSettings(
        platform: TargetPlatform.android,
        notificationTitle: 'Movera is online',
        notificationText: 'text',
        androidGpsStream: true,
      );
      expect((gps as AndroidSettings).forceLocationManager, isTrue);
      expect(gps.foregroundNotificationConfig, isNotNull);
      final nav = DriverLocationService.onlineSettings(
        platform: TargetPlatform.android,
        notificationTitle: 'Movera is online',
        notificationText: 'text',
        navigation: true,
        androidGpsStream: true,
      );
      expect((nav as AndroidSettings).forceLocationManager, isFalse);
    });

    test('iOS background location stays as it was', () {
      final ios = DriverLocationService.onlineSettings(
        platform: TargetPlatform.iOS,
        notificationTitle: 't',
        notificationText: 'b',
      );
      expect(ios, isA<AppleSettings>());
      final apple = ios as AppleSettings;
      expect(apple.allowBackgroundLocationUpdates, isTrue);
      expect(apple.pauseLocationUpdatesAutomatically, isFalse);
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      final modes = RegExp(
        r'<key>UIBackgroundModes</key>\s*<array>([\s\S]*?)</array>',
      ).firstMatch(plist)!.group(1)!;
      expect(modes, contains('<string>location</string>'));
    });
  });

  group('item 3: a re-sent fix is marked behind the flag', () {
    Future<Map<String, dynamic>> resent({required bool mark}) async {
      final t = build(markResent: mark);
      t.reporter.start();
      await pumpEventQueue();
      t.gps.emit();
      await pumpEventQueue();
      t.gps.recovers = false;
      t.clock.advance(const Duration(seconds: 40));
      await t.reporter.sendNow();
      t.reporter.stop();
      return lastSent();
    }

    test('off (default): no new field', () async {
      expect(FixFreshnessFlags.markResent, isFalse);
      final fix = await resent(mark: false);
      expect(fix.containsKey(FixFreshnessFlags.resentFixField), isFalse);
    });

    test('on: the re-sent fix carries the field, its time unchanged', () async {
      final fix = await resent(mark: true);
      expect(FixFreshnessFlags.resentFixField, 'resentAt');
      expect(
        fix[FixFreshnessFlags.resentFixField],
        '2026-12-11T12:00:40.000Z',
        reason: 'the send time',
      );
      expect(fix['measuredAt'], '2026-12-11T12:00:00.000Z');
    });
  });

  // Owner 2026-12-22 "While driving 2 and while stop 8" (Fable 1): the server
  // limits Radar by what the phone sends, contract driverMotion: moving or
  // standing only after 10 seconds, so a red light is not a stop.
  group('moving is sent after 10 seconds (contract driverMotion)', () {
    Future<List<Object?>> sent(
      List<(int, double)> fixes, {
      Duration quiet = Duration.zero,
    }) async {
      final t = build()..gps.recovers = false;
      t.reporter.start();
      await pumpEventQueue();
      final out = <Object?>[];
      var last = 0;
      for (final (second, speed) in fixes) {
        t.clock.advance(Duration(seconds: second - last));
        last = second;
        t.gps.emit(speed: speed);
        await pumpEventQueue();
        await t.reporter.sendNow();
        out.add(lastSent()['moving']);
      }
      if (quiet > Duration.zero) {
        t.clock.advance(quiet);
        await t.reporter.sendNow();
        out.add(lastSent()['moving']);
      }
      t.reporter.stop();
      return out;
    }

    test('the first fix says it as it is', () async {
      expect(await sent([(0, 9)]), [true]);
      expect(await sent([(0, 0)]), [false]);
    });

    test('a red light of 8 seconds is not a stop', () async {
      expect(await sent([(0, 9), (5, 0), (9, 0), (13, 7), (20, 7)]), [
        true,
        true,
        true,
        true,
        true,
      ]);
    });

    test('standing after 10 seconds', () async {
      expect(await sent([(0, 9), (5, 0), (10, 0.4), (15, 0)]), [
        true,
        true,
        true,
        false,
      ]);
    });

    test('a short roll is not driving; 10 seconds are', () async {
      expect(await sent([(0, 0), (5, 2), (9, 0), (12, 3), (17, 8), (22, 8)]), [
        false,
        false,
        false,
        false,
        false,
        true,
      ]);
    });

    test(
      'the GPS goes quiet after the stop: standing 10 seconds later',
      () async {
        expect(
          await sent([(0, 9), (5, 0)], quiet: const Duration(seconds: 30)),
          [true, true, false],
        );
      },
    );

    test('rider on board, a stop the GPS went quiet in: it goes again as '
        'standing for as long as it takes (Ride Check)', () async {
      final t = build(onBoard: true, markResent: true)..gps.recovers = false;
      t.reporter.start();
      await pumpEventQueue();
      for (final speed in const [9.0, 0.0]) {
        t.gps.emit(speed: speed);
        await pumpEventQueue();
        await t.reporter.sendNow();
        t.clock.advance(const Duration(seconds: 5));
      }
      expect(lastSent()['moving'], isTrue);
      final before = bodies.length;
      t.clock.advance(const Duration(minutes: 40));
      await t.reporter.sendNow();
      expect(bodies.length, before + 1);
      expect(lastSent()['moving'], isFalse);
      t.reporter.stop();
    });

    test('offline and online again: the first fix says it as it is', () async {
      final t = build()..gps.recovers = false;
      for (final speed in const [9.0, 0.0]) {
        t.reporter.start();
        await pumpEventQueue();
        t.gps.emit(speed: speed);
        await pumpEventQueue();
        await t.reporter.sendNow();
        expect(lastSent()['moving'], speed > 1);
        t.reporter.stop();
        t.clock.advance(const Duration(seconds: 5));
      }
    });

    test('the GPS goes quiet while driving: still moving', () async {
      expect(await sent([(0, 9)], quiet: const Duration(seconds: 30)), [
        true,
        true,
      ]);
    });
  });

  // Moving or standing is judged once for each place the phone gives, never
  // again when a kept one is read.
  group('a kept place does not judge moving again', () {
    test('driving, the stream goes quiet, a one-off read says standing: '
        'standing 10 seconds later, and it stays so', () async {
      final t = build()..gps.recovers = false;
      t.reporter.start();
      await pumpEventQueue();
      t.gps.emit(speed: 9);
      await pumpEventQueue();
      await t.reporter.sendNow();
      expect(lastSent()['moving'], isTrue);
      t.clock.advance(const Duration(seconds: 30));
      t.gps
        ..readSpeed = 0
        ..oneShot = true
        ..recovers = true;
      await t.reporter.sendNow();
      t.gps
        ..oneShot = false
        ..recovers = false;
      final said = <Object?>[];
      for (var i = 0; i < 4; i++) {
        t.clock.advance(const Duration(seconds: 30));
        await t.reporter.sendNow();
        said.add(lastSent()['moving']);
      }
      expect(said, [false, false, false, false]);
      t.reporter.stop();
    });

    for (final (name, read) in <(String, void Function(LiveLocationReporter))>[
      ('nothing read', (_) {}),
      ('the newest place read', (r) => r.newestFix),
      ('SOS reads it', (r) => r.newestMeasuredFix),
    ]) {
      test('offline after a drive, $name, online again and standing: the '
          'first place says standing', () async {
        final t = build()..gps.recovers = false;
        t.reporter.start();
        await pumpEventQueue();
        t.gps.emit(speed: 9);
        await pumpEventQueue();
        await t.reporter.sendNow();
        t.reporter.stop();
        read(t.reporter);
        t.clock.advance(const Duration(minutes: 5));
        t.reporter.start();
        await pumpEventQueue();
        t.gps.emit(speed: 0);
        await pumpEventQueue();
        await t.reporter.sendNow();
        expect(lastSent()['moving'], isFalse);
        t.reporter.stop();
      });
    }

    test('offline after a drive: the kept place still says moving', () async {
      final t = build()..gps.recovers = false;
      t.reporter.start();
      await pumpEventQueue();
      t.gps.emit(speed: 9);
      await pumpEventQueue();
      await t.reporter.sendNow();
      t.reporter.stop();
      expect(t.reporter.newestFix!['moving'], isTrue);
    });

    test('sent again as standing, a place keeps its measured time', () async {
      final t = build(onBoard: true, markResent: true)..gps.recovers = false;
      t.reporter.start();
      await pumpEventQueue();
      for (final speed in const [9.0, 0.0]) {
        t.gps.emit(speed: speed);
        await pumpEventQueue();
        await t.reporter.sendNow();
        t.clock.advance(const Duration(seconds: 5));
      }
      final at = t.reporter.newestFix!['measuredAt'];
      t.clock.advance(const Duration(minutes: 3));
      await t.reporter.sendNow();
      expect(lastSent()['moving'], isFalse);
      expect(lastSent()['measuredAt'], at);
      expect(t.reporter.newestMeasuredFix!['measuredAt'], at);
      t.reporter.stop();
    });
  });

  group('contract v0.18.218: resentAt on POST /driver/location', () {
    test('a re-sent fix is the last one unchanged plus resentAt (now, UTC); '
        'a new fix has none; moving is the real judgement', () async {
      final t = build(markResent: true);
      t.reporter.start();
      await pumpEventQueue();
      t.gps.emit(speed: 0.2);
      await pumpEventQueue();
      t.clock.advance(const Duration(seconds: 10));
      await t.reporter.sendNow();
      final fresh = lastSent();
      expect(fresh.containsKey('resentAt'), isFalse, reason: 'a new fix');
      t.gps.recovers = false;
      t.clock.advance(const Duration(seconds: 30));
      await t.reporter.sendNow();
      final resent = lastSent();
      expect(resent['resentAt'], '2026-12-11T12:00:40.000Z');
      expect(
        Map.of(resent)..remove('resentAt'),
        fresh,
        reason:
            'lat, lng, accuracy, heading, speedMps, moving, measuredAt '
            'unchanged',
      );
      expect(resent['moving'], isFalse);
      expect(
        t.reporter.lastFix!.containsKey('resentAt'),
        isFalse,
        reason: 'the trip commands never reuse an old resentAt',
      );
      t.clock.advance(const Duration(seconds: 10));
      await t.reporter.sendNow();
      expect(lastSent()['resentAt'], '2026-12-11T12:00:50.000Z');
      t.reporter.stop();
    });

    for (final (limit, minutes) in [(null, 20), (15, 15)]) {
      test('re-sent every tick up to staleFixMaxMinutes ($minutes min), '
          'not stopped at 10', () async {
        final c = _Clock(DateTime.utc(2026, 12, 11, 12));
        final gps = _QuietGps(c)..recovers = false;
        final reporter = LiveLocationReporter(
          api: api(),
          location: gps,
          every: const Duration(hours: 1),
          now: c.call,
          restampHeldFix: false,
          telemetry: FixTelemetry(sink: (_, _, _) {}, now: c.call),
          warning: warning,
          markResent: true,
          inFront: () => false,
          recoveryRead: gps.recoveryRead,
          staleFixMaxMinutes: () => limit,
        );
        reporter.start();
        await pumpEventQueue();
        gps.emit();
        await pumpEventQueue();
        c.advance(Duration(minutes: minutes) - const Duration(seconds: 10));
        bodies.clear();
        expect(await reporter.sendNow(), isTrue);
        expect(lastSent()['resentAt'], isNotNull);
        c.advance(const Duration(seconds: 20));
        bodies.clear();
        expect(await reporter.sendNow(), isFalse, reason: 'past the limit');
        expect(bodies, isEmpty);
        reporter.stop();
      });
    }

    test('flag off: re-sending stops at 10 min as before', () async {
      final t = build();
      t.reporter.start();
      await pumpEventQueue();
      t.gps.emit();
      await pumpEventQueue();
      t.gps.recovers = false;
      t.clock.advance(const Duration(minutes: 10, seconds: 10));
      expect(await t.reporter.sendNow(), isFalse);
      t.reporter.stop();
    });
  });

  group('item 4: the driver is warned before the server drops him', () {
    test('warn at 3 min (5 min limit); with the field 18 min (20 min '
        'default) or 2 min before the server staleFixMaxMinutes', () {
      expect(
        FixAgeLimits.warnAfter(markResent: false),
        const Duration(minutes: 3),
      );
      expect(
        FixAgeLimits.warnAfter(markResent: false, serverMinutes: 30),
        const Duration(minutes: 3),
        reason: 'the server setting is for re-sent fixes only',
      );
      expect(
        FixAgeLimits.warnAfter(markResent: true),
        const Duration(minutes: 18),
      );
      expect(
        FixAgeLimits.warnAfter(markResent: true, serverMinutes: 15),
        const Duration(minutes: 13),
      );
      expect(
        FixAgeLimits.warnAfter(markResent: true, serverMinutes: 2),
        const Duration(minutes: 18),
        reason: 'out of 5 to 60 reads as 20',
      );
      expect(
        FixAgeLimits.warnAfter(markResent: true, serverMinutes: 61),
        const Duration(minutes: 18),
      );
      expect(
        FixAgeLimits.warnAfter(markResent: true, moving: true),
        const Duration(minutes: 3),
        reason: 'moving: true keeps the 5 min rule',
      );
    });

    test('the server stores a re-sent fix up to max(10, limit) minutes', () {
      expect(FixAgeLimits.resendFor(), const Duration(minutes: 20));
      expect(
        FixAgeLimits.resendFor(serverMinutes: 5),
        const Duration(minutes: 10),
      );
      expect(
        FixAgeLimits.resendFor(serverMinutes: 45),
        const Duration(minutes: 45),
      );
    });

    test('with the field on, a moving car is warned at 3 min', () async {
      final c = _Clock(DateTime.utc(2026, 12, 11, 12));
      final gps = _QuietGps(c)..recovers = false;
      final reporter = LiveLocationReporter(
        api: api(),
        location: gps,
        every: const Duration(hours: 1),
        now: c.call,
        restampHeldFix: false,
        telemetry: FixTelemetry(sink: (_, _, _) {}, now: c.call),
        warning: warning,
        markResent: true,
        inFront: () => true,
        recoveryRead: gps.recoveryRead,
      );
      reporter.start();
      await pumpEventQueue();
      gps.emit(speed: 8);
      await pumpEventQueue();
      c.advance(const Duration(minutes: 3));
      await reporter.sendNow();
      expect(lastSent()['moving'], isTrue);
      expect(warning.stale.value, isTrue);
      reporter.stop();
    });

    test('staleFixMaxMinutes is read from the zone config, else null', () {
      expect(DriverAppConfig.fromJson({}).staleFixMaxMinutes, isNull);
      expect(
        DriverAppConfig.fromJson({'staleFixMaxMinutes': 25}).staleFixMaxMinutes,
        25,
      );
      expect(
        DriverAppConfig.fromJson({
          'offers': {
            'autoOffline': {'staleFixMaxMinutes': 12},
          },
        }).staleFixMaxMinutes,
        12,
      );
      expect(
        DriverAppConfig.fromJson({'staleFixMaxMinutes': 0}).staleFixMaxMinutes,
        isNull,
      );
      expect(
        DriverAppConfig.fromJson({'staleFixMaxMinutes': 4}).staleFixMaxMinutes,
        isNull,
        reason: 'contract range 5 to 60',
      );
      expect(
        DriverAppConfig.fromJson({'staleFixMaxMinutes': 61}).staleFixMaxMinutes,
        isNull,
      );
      expect(
        DriverAppConfig.fromJson({
          'staleFixMaxMinutes': '20',
        }).staleFixMaxMinutes,
        anyOf(isNull, 20),
      );
    });

    test('with the field on, the server limit moves the warning', () async {
      final c = _Clock(DateTime.utc(2026, 12, 11, 12));
      final gps = _QuietGps(c)..recovers = false;
      final reporter = LiveLocationReporter(
        api: api(),
        location: gps,
        every: const Duration(hours: 1),
        now: c.call,
        restampHeldFix: false,
        telemetry: FixTelemetry(sink: (_, _, _) {}, now: c.call),
        warning: warning,
        markResent: true,
        inFront: () => true,
        recoveryRead: gps.recoveryRead,
        staleFixMaxMinutes: () => 10,
      );
      reporter.start();
      await pumpEventQueue();
      gps.emit();
      await pumpEventQueue();
      c.advance(const Duration(minutes: 7, seconds: 50));
      await reporter.sendNow();
      expect(warning.stale.value, isFalse);
      c.advance(const Duration(seconds: 10));
      await reporter.sendNow();
      expect(warning.stale.value, isTrue, reason: '8 min = 10 - 2');
      reporter.stop();
    });

    test('banner and one notification in the background, cleared when '
        'fresh again', () async {
      final t = build();
      t.reporter.start();
      await pumpEventQueue();
      t.gps.emit();
      await pumpEventQueue();
      t.gps.recovers = false;
      for (var i = 0; i < 17; i++) {
        t.clock.advance(const Duration(seconds: 10));
        await t.reporter.sendNow();
      }
      expect(warning.stale.value, isFalse, reason: '2 min 50 s');
      t.clock.advance(const Duration(seconds: 10));
      await t.reporter.sendNow();
      expect(warning.stale.value, isTrue, reason: '3 min');
      t.clock.advance(const Duration(seconds: 10));
      await t.reporter.sendNow();
      expect(notices.map((c) => c.method), ['staleFix'], reason: 'once');
      expect(notices.single.arguments, {
        'title': tr.staleFixTitle,
        'body': tr.staleFixBody,
      });
      t.gps.emit();
      await pumpEventQueue();
      await t.reporter.sendNow();
      expect(warning.stale.value, isFalse);
      expect(notices.map((c) => c.method), ['staleFix', 'staleFixClear']);
      t.reporter.stop();
    });

    test('in front only the banner shows; offline clears it', () async {
      final t = build(inFront: true);
      t.reporter.start();
      await pumpEventQueue();
      t.gps.emit();
      await pumpEventQueue();
      t.gps.recovers = false;
      t.clock.advance(const Duration(minutes: 4));
      await t.reporter.sendNow();
      expect(warning.stale.value, isTrue);
      expect(notices, isEmpty);
      t.reporter.stop();
      expect(warning.stale.value, isFalse);
    });

    testWidgets('the banner reads the warning; a tap asks for a new fix', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StalePositionBanner(warning: warning, onTap: () => taps++),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('stale-position-banner')), findsNothing);
      warning.update(true, inFront: true);
      await tester.pump();
      expect(find.text(tr.staleFixBanner), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('stale-position-banner')));
      expect(taps, 1);
      warning.update(false, inFront: true);
      await tester.pump();
      expect(find.byKey(const ValueKey('stale-position-banner')), findsNothing);
    });

    test('en, sv and fr', () {
      final texts = {
        for (final code in ['en', 'sv', 'fr'])
          code: lookupAppLocalizations(Locale(code)),
      };
      expect(texts['en']!.staleFixBanner, 'Your position is old — open Movera');
      expect(
        texts['sv']!.staleFixBanner,
        'Din position är gammal — öppna Movera',
      );
      expect(
        texts['fr']!.staleFixBanner,
        'Votre position est ancienne — ouvrez Movera',
      );
      for (final t in texts.values) {
        expect(t.staleFixTitle, isNotEmpty);
        expect(t.staleFixBody, isNotEmpty);
      }
    });
  });
}

class _Clock {
  _Clock(this.now);
  DateTime now;
  DateTime call() => now;
  void advance(Duration d) => now = now.add(d);
}

/// A phone lying still: the stream gives a fix only when told ([emit]),
/// the plain one-shot fails unless [oneShot], and the GPS recovery read
/// answers a new fix while [recovers].
class _QuietGps implements DriverLocationRepository {
  _QuietGps(this.clock);
  final _Clock clock;
  bool oneShot = false;
  bool recovers = true;
  int watches = 0;
  int cancels = 0;
  int plainReads = 0;
  int recoveryReads = 0;
  final List<StreamController<DriverLocation>> _streams = [];

  /// The speed a one-off read says.
  double? readSpeed;

  DriverLocation _fix() => DriverLocation(
    point: const GeoPoint(59.3326, 18.0649),
    accuracyMeters: 5,
    speedMetersPerSecond: readSpeed,
    measuredAt: clock.now,
  );

  void emit({double? speed}) {
    for (final s in _streams) {
      if (s.hasListener) {
        s.add(
          DriverLocation(
            point: const GeoPoint(59.3326, 18.0649),
            accuracyMeters: 5,
            headingDegrees: 90,
            speedMetersPerSecond: speed,
            measuredAt: clock.now,
          ),
        );
      }
    }
  }

  @override
  Future<DriverLocation> getCurrentPosition() async {
    plainReads++;
    if (!oneShot) throw TimeoutException('no new position');
    return _fix();
  }

  Future<DriverLocation> recoveryRead() async {
    recoveryReads++;
    if (!recovers) throw TimeoutException('no GPS fix');
    return _fix();
  }

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) {
    watches++;
    late final StreamController<DriverLocation> c;
    c = StreamController<DriverLocation>(
      onCancel: () {
        cancels++;
        _streams.remove(c);
      },
    );
    _streams.add(c);
    return c.stream;
  }
}
