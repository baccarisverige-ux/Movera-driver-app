import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:movera/core/chat/chat_speech_io.dart';
import 'package:movera/core/sound/flash_alert.dart';
import 'package:movera/core/sound/flash_alert_torch.dart' as phone;
import 'package:movera/core/sound/flash_alert_torch_web.dart' as web;
import 'package:movera/core/sound/low_battery_watch.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/core/sound/voice_engine.dart';

/// SOUND-VOICE: what the phone's own parts are asked (flutter_tts,
/// torch_light, battery_plus), through their channels, with no phone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  List<MethodCall> answer(
    String channel,
    Object? Function(MethodCall call) reply,
  ) {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
      calls.add(call);
      return reply(call);
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(MethodChannel(channel), null),
    );
    return calls;
  }

  tearDown(() {
    SoundSettings.debugReset();
    FlashAlert.debugReset();
    TripVoice.debugReset();
  });

  test('the phone voice gets the voice, pitch, speed and volume, and '
      'lists the phone\'s voices', () async {
    final calls = answer('flutter_tts', (call) {
      if (call.method == 'getVoices') {
        return [
          {'name': 'Alva', 'locale': 'sv-SE'},
          {'name': 'broken'},
          'not a voice',
        ];
      }
      return 1;
    });
    final tts = FlutterTtsEngine();
    expect(await tts.voices('sv-SE'), [
      const PhoneVoice(name: 'Alva', locale: 'sv-SE'),
    ]);
    await tts.say(
      const VoiceLine(
        text: 'Hej',
        locale: 'sv-SE',
        voice: PhoneVoice(name: 'Alva', locale: 'sv-SE'),
        pitch: .9,
        rate: .44,
        volume: .7,
      ),
    );
    final said = {for (final c in calls) c.method: c.arguments};
    expect(said['awaitSpeakCompletion'], isTrue);
    expect(said['setLanguage'], 'sv-SE');
    expect(said['setVoice'], {'name': 'Alva', 'locale': 'sv-SE'});
    expect(said['setPitch'], .9);
    expect(said['setSpeechRate'], .44);
    expect(said['setVolume'], .7);
    expect(calls.last.method, 'speak');
    await tts.stop();
    expect(calls.last.method, 'stop');
    await tts.speak('Bonjour', 'fr-FR');
    expect(calls.last.method, 'speak');
  });

  test('iOS: the voice lowers other audio while it speaks, then gives it '
      'back', () async {
    final calls = answer('flutter_tts', (_) => 1);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await FlutterTtsEngine().speak('Hej', 'sv-SE');
      await pumpEventQueue();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
    final said = {for (final c in calls) c.method: c.arguments};
    expect(said['setSharedInstance'], isTrue);
    expect(said['autoStopSharedSession'], isTrue, reason: 'given back');
    expect(FlutterTtsEngine.iosOptions, [
      IosTextToSpeechAudioCategoryOptions.duckOthers,
      IosTextToSpeechAudioCategoryOptions.mixWithOthers,
    ]);
  });

  test('Android: no iOS audio calls', () async {
    final calls = answer('flutter_tts', (_) => 1);
    await FlutterTtsEngine().speak('Hej', 'sv-SE');
    await pumpEventQueue();
    expect(calls.map((c) => c.method), isNot(contains('setSharedInstance')));
  });

  test('a phone voice that says nothing about its voices: none', () async {
    answer('flutter_tts', (_) => null);
    expect(await FlutterTtsEngine().voices('fr-FR'), isEmpty);
    expect(const PhoneVoice(name: 'A', locale: 'fr-FR').toString(), 'fr-FR/A');
  });

  test('the torch through torch_light', () async {
    final calls = answer('com.svprdga.torchlight/main', (call) {
      return call.method == 'torch_available' ? true : null;
    });
    expect(phone.phoneTorch(), isA<phone.TorchLightDevice>());
    final torch = phone.TorchLightDevice();
    expect(await torch.available(), isTrue);
    await torch.on();
    await torch.off();
    expect(calls.map((c) => c.method), [
      'torch_available',
      'enable_torch',
      'disable_torch',
    ]);
  });

  test('the web build has no torch: the screen blink only', () async {
    final torch = web.phoneTorch();
    expect(await torch.available(), isFalse);
    await torch.on();
    await torch.off();
  });

  testWidgets('a torch that will not go off is tried again at the end', (
    t,
  ) async {
    final torch = _StuckTorch();
    FlashAlert.torch = torch;
    SoundSettings.choose('accessibility', 'flash', true);
    final seen = <String>[];
    FlashAlert.debugAlert = seen.add;
    FlashAlert.blink();
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(seen, ['flash']);
    expect(torch.offs, 2, reason: 'once in the blink, once at the end');
  });

  test('the battery through battery_plus', () async {
    var state = 'charging';
    answer('dev.fluttercommunity.plus/battery', (call) {
      return call.method == 'getBatteryLevel' ? 23 : state;
    });
    final battery = PhoneBatteryReader();
    expect(await battery.level(), 23);
    expect(await battery.charging(), isTrue);
    state = 'full';
    expect(await battery.charging(), isTrue);
    state = 'connected_not_charging';
    expect(await battery.charging(), isTrue);
    state = 'discharging';
    expect(await battery.charging(), isFalse);
  });
}

class _StuckTorch implements TorchDevice {
  int offs = 0;
  @override
  Future<bool> available() async => true;
  @override
  Future<void> on() async {}
  @override
  Future<void> off() async {
    offs++;
    throw StateError('busy');
  }
}
