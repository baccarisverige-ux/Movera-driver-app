import 'package:movera/core/sound/flash_alert.dart';
import 'package:movera/core/sound/low_battery_watch.dart';
import 'package:movera/core/sound/voice_engine.dart';

/// The trip voice with no phone: records every line, completes at once
/// (or when [hold] is completed).
class FakeVoiceEngine implements VoiceEngine {
  FakeVoiceEngine([this.phoneVoices = const []]);

  final List<PhoneVoice> phoneVoices;
  final List<VoiceLine> said = [];
  int stops = 0;
  Future<void>? hold;

  @override
  Future<List<PhoneVoice>> voices(String locale) async => phoneVoices;

  @override
  Future<void> say(VoiceLine line) async {
    said.add(line);
    await hold;
  }

  @override
  Future<void> stop() async => stops++;
}

class FakeTorch implements TorchDevice {
  FakeTorch({this.has = true, this.busy = false});

  final bool has;
  final bool busy;
  final List<String> log = [];

  @override
  Future<bool> available() async => has;
  @override
  Future<void> on() async {
    if (busy) throw StateError('camera in use');
    log.add('on');
  }

  @override
  Future<void> off() async => log.add('off');
}

class FakeBattery implements BatteryReader {
  int percent = 80;
  bool plugged = false;
  @override
  Future<int> level() async => percent;
  @override
  Future<bool> charging() async => plugged;
}
