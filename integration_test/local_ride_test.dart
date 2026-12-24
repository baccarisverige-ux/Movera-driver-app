import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:integration_test/integration_test.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/main.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/harness/iphone_interceptor.dart';
import 'headless_map_platform.dart';
import 'local/phone_memory.dart';
import 'local/sheet_probe.dart';
import 'staging/check_log.dart';
import 'staging/recording_client.dart';
import 'staging/session.dart';
import 'staging/trip_run.dart';

/// The phone run's trip (`trip_lifecycle_test.dart`) on this computer, no
/// phone: the real app and the same steps against a movera-server that runs
/// here with its own test accounts (`SEED_TEST_ON_START=true`). It never
/// runs against another machine's server. tool/local_ride.sh starts it.
///
/// Settings (environment): MOVERA_TL_PHONE, MOVERA_TL_CODE,
/// MOVERA_TL_RIDER_PHONE, MOVERA_TL_MOCK_FILE (the position file),
/// MOVERA_TL_OUT (pictures), MOVERA_LOCAL_LANGUAGE (en, sv, fr),
/// MOVERA_LOCAL_WIDTH (390, 320), MOVERA_LOCAL_SCENARIO (live, ends),
/// MOVERA_LOCAL_LINE (ms each call of the app waits, and more for a part of
/// a path: `150,profile=600`),
/// MOVERA_LOCAL_ONLY (some of `ends`, by name, with commas; for `cold` the
/// one stage of this process), MOVERA_LOCAL_PHONE (iphone, android): the
/// iPhone has its own PointerInterceptor and 59 / 34 of safe area.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  final base = DriverRuntimeConfig.current.apiBaseUrl;
  final local = Uri.tryParse(base)?.host == '127.0.0.1';
  final phone = tlEnv('MOVERA_TL_PHONE');
  final riderPhone = tlEnv('MOVERA_TL_RIDER_PHONE');

  testWidgets(
    'the whole ride on a local server',
    (tester) async {
      GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await _fonts();
      _callAudio(tester);
      // As a phone build, but no sound device and no outside road service.
      final built = DriverRuntimeConfig.current;
      DriverRuntimeConfig.current = DriverRuntimeConfig(
        simulatedArrival: false,
        externalRouting: false,
        skipAccountActivation: false,
        radarSound: false,
        authRequired: built.authRequired,
        apiBaseUrl: built.apiBaseUrl,
      );
      final width = double.parse(tlEnv('MOVERA_LOCAL_WIDTH') ?? '390');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, width < 360 ? 640 : 844);
      addTearDown(tester.view.reset);
      final iphone = tlEnv('MOVERA_LOCAL_PHONE') != 'android';
      if (iphone) {
        PointerInterceptorPlatform.instance = IPhonePointerInterceptor();
        const safe = FakeViewPadding(top: 59, bottom: 34);
        tester.view
          ..padding = safe
          ..viewPadding = safe;
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      }

      RecordingClient.slowLine = _line(tlEnv('MOVERA_LOCAL_LINE'));
      final scenario = tlEnv('MOVERA_LOCAL_SCENARIO');
      final cold = scenario == 'cold';
      final probe = SheetProbe(tester);
      final log = _LocalLog(
        binding: binding,
        outDir: tlEnv('MOVERA_TL_OUT'),
        probe: probe,
      );
      final memory = PhoneMemory(
        tlEnv('MOVERA_LOCAL_MEMORY') ?? '${tlEnv('MOVERA_TL_OUT')}/phone',
      )..install();
      final run = _LocalRun(
        tester,
        log,
        language: tlEnv('MOVERA_LOCAL_LANGUAGE') ?? 'en',
        ends: scenario == 'ends',
        scheduled: scenario == 'booked',
        tokens: cold ? FileTokenStore(memory) : MemoryTokenStore(),
      );
      try {
        if (cold) {
          await run.whileDead(tlEnv('MOVERA_LOCAL_ONLY')!, memory.read('left'));
        }
        await run.start(again: cold && memory.read('left').isNotEmpty);
        if (cold) {
          await run.coldStage(
            tlEnv('MOVERA_LOCAL_ONLY')!,
            phone: phone!,
            code: tlEnv('MOVERA_TL_CODE') ?? '1234',
            riderPhone: riderPhone!,
          );
        } else {
          await run.all(
            phone: phone!,
            code: tlEnv('MOVERA_TL_CODE') ?? '1234',
            riderPhone: riderPhone!,
          );
        }
      } finally {
        probe.end(log);
        if (iphone) {
          final small = IPhoneSizes.smaller.toSet();
          small.isEmpty
              ? log.pass('IPHONE-SIZES', 'no part shrinks on the iPhone', '')
              : log.fail(
                  'IPHONE-SIZES',
                  'no part shrinks on the iPhone',
                  small.join(' | '),
                );
        }
        await run.writeResults();
      }
      if (cold) {
        memory.write('left', {'tripId': run.tripId, 'rider': run.rider.token});
        CheckLog.say('KILLED');
        await Future<void>.delayed(const Duration(seconds: 1));
        // As the phone does it: at once, nothing is closed or saved.
        Process.killPid(pid, ProcessSignal.sigkill);
      }
      debugDefaultTargetPlatformOverride = null;
      expect([
        for (final f in log.failures)
          // The server's seeded accounts have no photo file (404).
          if (!_noPhotoFile.hasMatch(f.detail)) '${f.id}: ${f.detail}',
      ], isEmpty);
    },
    skip: !local || phone == null || riderPhone == null,
    timeout: Timeout(TripRun.testLimit + TripRun.endsExtra),
  );
}

final _noPhotoFile = RegExp(
  r'failed=\[GET /api/v1/driver/documents/\w+/file -> 404 \(\d+ ms\)\] '
  r'exceptions=\[\]$',
);

Duration Function(String path)? _line(String? text) {
  if (text == null) return null;
  final parts = text.split(',');
  final all = int.parse(parts.first);
  return (path) {
    for (final part in parts.skip(1)) {
      final [name, ms] = part.split('=');
      if (path.contains(name)) return Duration(milliseconds: int.parse(ms));
    }
    return Duration(milliseconds: all);
  };
}

class _LocalRun extends TripRun {
  _LocalRun(
    super.tester,
    super.log, {
    required this.language,
    required super.ends,
    required super.scheduled,
    required this.tokens,
  });

  final String language;
  final TokenStore tokens;

  /// The offer sound and its vibration start together
  /// (home_offer_sound.dart); this phone has no sound, so its vibration
  /// is what tells that the offer rang.
  int _rang = 0;

  @override
  int get soundsAsked => _rang;

  @override
  Future<List<int>?> pixels(Element part) async {
    final box = part.renderObject! as RenderBox;
    final area = box.localToGlobal(Offset.zero) & box.size;
    // ignore: invalid_use_of_protected_member
    final layer = tester.binding.renderViews.first.layer! as OffsetLayer;
    final image = await layer.toImage(area);
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  /// Beyond soonBeforeMin (30) a booked ride goes to Scheduled rides; within
  /// 60 min of its pickup it can start.
  @override
  Duration? get bookedLead => const Duration(minutes: 50);

  @override
  Future<void> look(String name) => log.screenshot(tester, name);

  @override
  Future<void> start({bool again = false}) async {
    DriverLanguage.applyDevice(phoneLanguage: language, startCountry: 'SE');
    OfferVibration.debugVibrate = (_) => _rang++;
    if (again) {
      // The car stands where the killed app left it.
      final at = File(tlEnv('MOVERA_TL_MOCK_FILE')!).readAsStringSync();
      mock
        ..lat = double.parse(at.split(',')[0])
        ..lng = double.parse(at.split(',')[1]);
      try {
        await DriverLanguage.restore().timeout(const Duration(seconds: 2));
      } catch (_) {}
    } else {
      mock.hold();
    }
    await tester.pumpWidget(
      MoveraApp(
        httpClient: rec,
        tokenStore: tokens,
        locationRepository: _FilePosition(lat, lng),
      ),
    );
    await tester.pump();
  }
}

/// The position the run writes for the phone's mock feeder, read here.
class _FilePosition implements DriverLocationRepository {
  _FilePosition(this.lat, this.lng);

  final double lat;
  final double lng;

  DriverLocation get _now {
    var at = GeoPoint(lat, lng);
    final file = File(tlEnv('MOVERA_TL_MOCK_FILE') ?? '');
    if (file.path.isNotEmpty && file.existsSync()) {
      final part = file.readAsStringSync().split(',');
      at = GeoPoint(double.parse(part[0]), double.parse(part[1]));
    }
    return DriverLocation(
      point: at,
      measuredAt: DateTime.now(),
      accuracyMeters: 5,
    );
  }

  @override
  Future<DriverLocation> getCurrentPosition() async => _now;

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) async* {
    yield _now;
    yield* Stream<DriverLocation>.periodic(
      const Duration(seconds: 1),
      (_) => _now,
    );
  }
}

/// Pictures come from the drawn layers: there is no phone screen here.
class _LocalLog extends CheckLog {
  _LocalLog({
    required super.binding,
    required super.outDir,
    required this.probe,
  }) : super(shots: false);

  final SheetProbe probe;

  int _number = 0;

  @override
  Future<void> screenshot(WidgetTester tester, String name) async {
    final dir = outDir;
    if (dir == null) return;
    await tester.pump(const Duration(milliseconds: 300));
    probe.check(this, name);
    final view = tester.binding.renderViews.first;
    // ignore: invalid_use_of_protected_member
    final layer = view.layer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & view.size);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final number = (++_number).toString().padLeft(2, '0');
    File(
      '$dir/$number-$name.png',
    ).writeAsBytesSync(bytes!.buffer.asUint8List());
  }

  @override
  void fail(String id, String title, String detail) {
    super.fail(id, title, detail);
    failed.add(id);
  }

  final List<String> failed = <String>[];
}

Future<void> _fonts() async {
  Future<ByteData> bytes(String path) async =>
      ByteData.sublistView(File(path).readAsBytesSync());
  final inter = FontLoader('Inter');
  for (final w in ['400', '500', '600']) {
    final file = File('assets/fonts/inter/Inter-$w.ttf');
    if (file.existsSync()) inter.addFont(bytes(file.path));
  }
  await inter.load();
  final kit =
      '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter'}/bin/cache/'
      'artifacts/material_fonts';
  // Android's own letters, for the pages that name no font.
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    final file = File('$kit/Roboto-$w.ttf');
    if (file.existsSync()) roboto.addFont(bytes(file.path));
  }
  await roboto.load();
  final icons = File('$kit/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(bytes(icons.path))).load();
  }
}

/// The call's sound part (WebRTC) is the phone's own: here it answers as a
/// phone would, without sound, so the call's pages and steps can run.
void _callAudio(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('FlutterWebRTC.Method'),
    (call) async => switch (call.method) {
      'createPeerConnection' => {'peerConnectionId': 'local'},
      'getUserMedia' => {
        'streamId': 'local',
        'audioTracks': <Object>[],
        'videoTracks': <Object>[],
      },
      'createOffer' => {'sdp': 'v=0', 'type': 'offer'},
      'createAnswer' => {'sdp': 'v=0', 'type': 'answer'},
      _ => null,
    },
  );
  // Each sound player has its own event channel with a name of its own.
  messenger.allMessagesHandler = (channel, handler, message) =>
      channel.startsWith('xyz.luan/audioplayers/events/')
      ? Future.value(const StandardMethodCodec().encodeSuccessEnvelope(null))
      : (handler?.call(message) ?? messenger.delegate.send(channel, message));
  for (final name in [
    // The notice tones: silent here.
    'xyz.luan/audioplayers',
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'FlutterWebRTC.Event',
    'FlutterWebRTC/peerConnectionEventlocal',
  ]) {
    messenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
  }
}
