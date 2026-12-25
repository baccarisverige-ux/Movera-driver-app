import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';

/// The volume the device would play at.
class _Audio implements AudioPlayer {
  double level = 1;
  final List<double> played = [];
  @override
  Future<void> setVolume(double volume) async => level = volume;
  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    if (volume != null) level = volume;
    played.add(level);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

/// W1-16: "General volume" also moves the offer sound; the switches and
/// buttons that did nothing are not on the page.
void main() {
  setUpAll(loadDesignFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> saved(Map<String, dynamic> values) =>
      SettingsRepository().save('sound', values);

  group('the offer sound', () {
    test('plays at the saved General volume', () async {
      await saved({'generalVolume': .2});
      final audio = _Audio();
      final player = AudioRadarSound(create: () => audio);
      await player.startLoop();
      expect(audio.played, [.2]);
      // Moved since: the next offer follows, also after a silent prime.
      await saved({'generalVolume': .7});
      await player.stop();
      await player.prime();
      await player.startLoop();
      expect(audio.played.last, .7);
    });

    test('is full when the volume was never chosen or is unreadable', () async {
      final audio = _Audio();
      final player = AudioRadarSound(create: () => audio);
      await player.startLoop();
      await saved({'generalVolume': 'loud'});
      await player.startLoop();
      expect(audio.played, [1, 1]);
    });

    test('0 is silent; a number out of range stays inside 0 to 1', () async {
      final audio = _Audio();
      final player = AudioRadarSound(create: () => audio);
      await saved({'generalVolume': 0});
      await player.startLoop();
      await saved({'generalVolume': 7});
      await player.startLoop();
      expect(audio.played, [0, 1]);
    });
  });

  group('the page', () {
    testWidgets('does not show the rows that did nothing', (t) async {
      await pumpDesignPage(t, const SoundAndVoice());
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text(tr.generalVolume), findsOneWidget);
      expect(find.text(tr.readRiderMessages), findsOneWidget);
      for (final gone in [
        tr.voiceNavigation,
        tr.spokenTurnsWhileYouDrive,
        tr.alwaysPlayTripRequests,
        tr.playsEvenWhenPhoneIsSilent,
        tr.testAlerts,
        tr.testVoice,
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
    });

    testWidgets('the stored values of the hidden rows stay', (t) async {
      await saved({
        'generalVolume': .8,
        'alwaysPlayRequests': false,
        'voiceNavigation': false,
        'readRiderMessages': false,
      });
      await pumpDesignPage(t, const SoundAndVoice());
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.byType(MoveraSwitch).last);
      await t.pump(const Duration(milliseconds: 400));
      expect(await SettingsRepository().read('sound'), {
        'generalVolume': .8,
        'alwaysPlayRequests': false,
        'voiceNavigation': false,
        'readRiderMessages': true,
      });
    });

    testWidgets('another switch never saves a volume nobody chose', (t) async {
      await pumpDesignPage(t, const SoundAndVoice());
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.byType(MoveraSwitch).last);
      await t.pump(const Duration(milliseconds: 400));
      final data = await SettingsRepository().read('sound');
      expect(data['readRiderMessages'], isTrue);
      expect(data.containsKey('generalVolume'), isFalse);
      await t.drag(find.byType(Slider), const Offset(-200, 0));
      await t.pump(const Duration(milliseconds: 400));
      expect(
        (await SettingsRepository().read('sound'))['generalVolume'],
        lessThan(.35),
      );
    });
  });
}
