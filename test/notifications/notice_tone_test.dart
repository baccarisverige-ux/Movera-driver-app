import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';

/// Job 4 step 6d (owner 2026-12-03 "short soft sound 1"): an important
/// notice that comes while the app is open plays sound-option-1 once, on
/// the phone's notification sound: the silent switch and the volume are
/// respected (Fable: foreground only).
class _Tones implements TonePlayer {
  final played = <String>[];
  @override
  Future<void> playOnce(String asset) async => played.add(asset);
  @override
  Future<void> loop(String asset) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

class _Radar implements RadarSoundPlayer {
  @override
  Future<void> startLoop() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> prime() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  late _Tones tones;
  late DateTime now;
  late List<String> contexts;

  setUp(() {
    tones = _Tones();
    now = DateTime(2026, 12, 4, 21);
    contexts = [];
    AppTones.debugReset();
    AppTones.debugCreate = () => tones;
    AppTones.debugClock = () => now;
    AppTones.debugSetContext = (context) async =>
        contexts.add(context == AppTones.noticeContext ? 'notice' : 'default');
  });
  tearDown(() {
    AppTones.debugCreate = null;
    AppTones.debugClock = null;
    AppTones.debugSetContext = null;
    AppTones.debugReset();
  });

  Future<void> push(Map<String, dynamic> data) async {
    ForegroundNotices.instance.received(data);
    await Future<void>.delayed(Duration.zero);
  }

  test('a foreground push with important true plays the tone once', () async {
    await push({'kind': 'movera_message', 'important': 'true'});
    expect(tones.played, [AppTones.notice]);
    await push({'important': true});
    // Two seconds have not passed.
    expect(tones.played, hasLength(1));
  });

  test('not important, or no flag: nothing plays', () async {
    await push({'important': 'false'});
    await push({'important': false});
    await push({'kind': 'support_reply'});
    await push({});
    expect(tones.played, isEmpty);
  });

  test('several pushes within 2 seconds play the tone once', () async {
    for (var i = 0; i < 4; i++) {
      await push({'important': 'true'});
      now = now.add(const Duration(milliseconds: 500));
    }
    expect(tones.played, hasLength(1));
    now = now.add(const Duration(seconds: 2));
    await push({'important': 'true'});
    expect(tones.played, hasLength(2));
  });

  test('nothing plays during a call ring or an offer sound', () async {
    final ring = CallRingtone(player: _Tones());
    ring.update(true);
    await push({'important': 'true'});
    expect(tones.played, isEmpty);
    ring.update(false);

    final offer = RadarOfferSound(player: _Radar());
    offer.sync(['o1']);
    now = now.add(const Duration(seconds: 3));
    await push({'important': 'true'});
    expect(tones.played, isEmpty);
    offer.dispose();

    now = now.add(const Duration(seconds: 3));
    await push({'important': 'true'});
    expect(tones.played, [AppTones.notice]);
    ring.dispose();
  });

  test('the tone respects the silent switch and the volume', () async {
    final ios = AppTones.noticeContext.iOS;
    // ambient: muted by the silent switch, follows the volume; mixes with
    // the driver's music instead of stopping it.
    expect(ios.category, AVAudioSessionCategory.ambient);
    final android = AppTones.noticeContext.android;
    expect(android.usageType, AndroidUsageType.notificationEvent);
    expect(android.contentType, AndroidContentType.sonification);
    expect(android.audioFocus, AndroidAudioFocus.none);
    await push({'important': 'true'});
    // iOS has one audio session for the app: back to the default after the
    // tone, so a call still rings (calls always ring, §62).
    expect(contexts.first, 'notice');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    AppTones.debugRestoreNow();
    await Future<void>.delayed(Duration.zero);
    expect(contexts.last, 'default');
  });

  test('the sound file is at most 0.3 s long', () {
    final bytes = File('assets/${AppTones.notice}').readAsBytesSync();
    final data = ByteData.sublistView(bytes);
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
    var offset = 12;
    int? byteRate;
    int? dataSize;
    while (offset + 8 <= bytes.length) {
      final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final size = data.getUint32(offset + 4, Endian.little);
      if (id == 'fmt ') byteRate = data.getUint32(offset + 16, Endian.little);
      if (id == 'data') dataSize = size;
      offset += 8 + size + (size.isOdd ? 1 : 0);
    }
    final seconds = dataSize! / byteRate!;
    expect(seconds, lessThanOrEqualTo(0.3));
    expect(seconds, greaterThan(0));
  });
}
