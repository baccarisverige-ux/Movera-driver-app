import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';

class _FakePlayer implements RadarSoundPlayer {
  final calls = <String>[];
  @override
  Future<void> startLoop() async => calls.add('start');
  @override
  Future<void> stop() async => calls.add('stop');
  @override
  Future<void> prime() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  d17();
  ny23();
  test('R15-5: loops while offers show, stops on accept / reject or none, '
      'a new offer starts it again', () {
    final player = _FakePlayer();
    final sound = RadarOfferSound(player: player);

    sound.sync(['a']);
    expect(sound.playing, isTrue);
    sound.sync(['a']); // the same offer: no restart
    expect(player.calls, ['start']);

    // Accept or reject (or Match): quiet, and the same offers stay quiet.
    sound.silence();
    sound.sync(['a']);
    expect(sound.playing, isFalse);

    // A new offer starts it again.
    sound.sync(['a', 'b']);
    expect(sound.playing, isTrue);

    // No offers left: it stops.
    sound.sync(const []);
    expect(sound.playing, isFalse);
    expect(player.calls, ['start', 'stop', 'start', 'stop']);

    // The same offer coming back later counts as new.
    sound.sync(['a']);
    expect(sound.playing, isTrue);
  });
}

/// New Year design 23 (owner 29 Dec 2026): the offer sound keeps playing
/// and never stops by itself; it stops only on accept or reject, or when
/// the offer is gone (taken by another, cancelled, expired).
void ny23() {
  test('NY-23: a tap on the screen no longer stops the sound', () async {
    final player = _FakePlayer();
    final sound = RadarOfferSound(player: player);
    sound.sync(['a']);
    sound.tap();
    sound.tap();
    await pumpEventQueue();
    expect(sound.playing, isTrue);
    expect(player.calls, ['start']);
    sound.sync(['a']);
    expect(player.calls, ['start']);
  });

  test('NY-23: hidden for a while (another page, phone locked), the same '
      'offer rings again when Home shows it; one vibration only', () {
    final player = _FakePlayer();
    var buzz = 0;
    final sound = RadarOfferSound(player: player, onNewOffer: () => buzz++);
    sound.sync(['a']);
    sound.pause();
    expect(sound.playing, isFalse);
    sound.sync(['a']);
    expect(sound.playing, isTrue);
    expect(player.calls, ['start', 'stop', 'start']);
    expect(buzz, 1);
  });

  test('NY-23: accept or reject stops it for good, even after a pause', () {
    final player = _FakePlayer();
    final sound = RadarOfferSound(player: player);
    sound.sync(['a']);
    sound.silence();
    sound.pause();
    sound.sync(['a']);
    expect(sound.playing, isFalse);
    expect(player.calls, ['start', 'stop']);
  });

  test('NY-23: a paused offer that is gone stays quiet; a new one rings', () {
    final player = _FakePlayer();
    final sound = RadarOfferSound(player: player);
    sound.sync(['a']);
    sound.pause();
    sound.sync(const []);
    expect(sound.playing, isFalse);
    sound.sync(['b']);
    expect(sound.playing, isTrue);
  });

  test('NY-23: the offer gone (taken, cancelled, expired) stops it', () {
    final player = _FakePlayer();
    final sound = RadarOfferSound(player: player);
    sound.sync(['a']);
    sound.sync(const []);
    expect(sound.playing, isFalse);
    expect(player.calls, ['start', 'stop']);
  });
}

/// A stand-in for the native player: records each call; play takes a while.
class _FakeAudio implements AudioPlayer {
  _FakeAudio({this.playTime = const Duration(milliseconds: 5)});
  final Duration playTime;
  final calls = <String>[];
  bool released = false;
  @override
  dynamic noSuchMethod(Invocation invocation) {
    final name = invocation.memberName
        .toString()
        .replaceAll('Symbol("', '')
        .replaceAll('")', '');
    calls.add(name);
    if (name == 'dispose') released = true;
    return name == 'play'
        ? Future<void>.delayed(playTime)
        : Future<void>.value();
  }
}

void d17() {
  test('D-17: player calls run one after another, then the player is '
      'released', () async {
    final audio = _FakeAudio();
    var made = 0;
    final player = AudioRadarSound(
      create: () {
        made++;
        return audio;
      },
    );
    // A tap primes while an offer starts the loop: no interleaving.
    final prime = player.prime();
    final start = player.startLoop();
    await Future.wait([prime, start]);
    expect(audio.calls, [
      'setVolume',
      'play',
      'stop',
      'setVolume',
      'setReleaseMode',
      'play',
    ]);
    await player.stop();
    await player.dispose();
    expect(audio.released, isTrue);
    expect(made, 1);
    // Nothing plays after dispose.
    await player.startLoop();
    expect(audio.calls.last, 'dispose');
  });

  test('D-17: the Home sound releases the player it made', () async {
    final audio = _FakeAudio(playTime: Duration.zero);
    RadarOfferSound.debugCreate = () => AudioRadarSound(create: () => audio);
    addTearDown(() => RadarOfferSound.debugCreate = null);
    final sound = RadarOfferSound();
    sound.sync(['a']);
    await pumpEventQueue();
    expect(audio.calls, contains('play'));
    sound.dispose();
    await pumpEventQueue();
    expect(audio.released, isTrue);
  });

  test('D-17: an injected player is not released', () async {
    final audio = _FakeAudio();
    final sound = RadarOfferSound(player: AudioRadarSound(create: () => audio));
    sound.sync(['a']);
    sound.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    // An injected player belongs to whoever passed it in.
    expect(audio.released, isFalse);
  });
}
