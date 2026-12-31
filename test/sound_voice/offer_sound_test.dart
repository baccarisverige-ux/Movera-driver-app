import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/offer_sound_sync.dart';
import 'package:movera/core/sound/offer_sounds.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/core/sound/voice_engine.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/offer_sound_list.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dark_mode/contrast_harness.dart';
import '../design/design_pages_harness.dart';
import 'sound_fakes.dart';

/// SOUND-VOICE offer sound picker (owner GO ~19:30 UTC 30 Dec on mockups
/// 6 + 7): the row and the list of 11, the saved choice, the start value
/// (`driverSound.offerSoundStart`), the Android channels and the files,
/// and the sound the loop plays.
class _Audio implements AudioPlayer {
  final List<String> played = <String>[];
  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async => played.add((source as AssetSource).path);

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  const ids = [
    'movera',
    'sonar',
    'echo',
    'hop',
    'twin',
    'ladder',
    'blip',
    'signal',
    'glide',
    'knock',
    'wave',
  ];
  final others = ids.skip(1).toList();

  setUpAll(loadDesignFonts);

  /// Frames until the page is still: no loading line, no route moving
  /// (pumpAndSettle can wait forever on a page that animates).
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (find.byType(MoveraLoadingLine).evaluate().isEmpty &&
          !t.binding.hasScheduledFrame) {
        return;
      }
    }
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SoundSettings.debugReset();
    TripVoice.debugReset();
    TripVoice.debugEngine = FakeVoiceEngine(const [
      PhoneVoice(name: 'Daniel', locale: 'en-GB'),
    ]);
  });
  tearDown(() {
    SoundSettings.debugReset();
    TripVoice.debugReset();
    RadarOfferSound.debugSample = null;
    OfferSoundSync.debugReset();
    DriverAppTexts.language = 'en';
  });

  group('the 11 sounds', () {
    test('ids, names, files and channels', () {
      expect(OfferSounds.ids, ids);
      expect(OfferSounds.name('movera'), 'Movera');
      expect(OfferSounds.name('sonar'), 'Sonar');
      expect(OfferSounds.name('chord'), 'Movera', reason: 'not chosen');
      // Movera keeps today's names (now the louder file).
      expect(OfferSounds.asset('movera'), 'sounds/radar_offer.mp3');
      expect(OfferSounds.androidChannel('movera'), 'movera_offers');
      expect(OfferSounds.iosSound('movera'), 'movera_offer.caf');
      for (final id in others) {
        expect(OfferSounds.asset(id), 'sounds/movera_offer_$id.mp3');
        expect(OfferSounds.androidChannel(id), 'movera_offers_$id');
        expect(OfferSounds.iosSound(id), 'movera_offer_$id.caf');
      }
      expect(OfferSounds.asset('tap'), 'sounds/radar_offer.mp3');
      expect(OfferSounds.androidChannel(null.toString()), 'movera_offers');
    });

    test('every file is in the app: assets, Android res/raw, iOS', () {
      final pbx = File(
        'ios/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();
      for (final id in others) {
        expect(File('assets/sounds/movera_offer_$id.mp3').existsSync(), isTrue);
        expect(
          File(
            'android/app/src/main/res/raw/movera_offer_$id.mp3',
          ).existsSync(),
          isTrue,
        );
        expect(File('ios/Runner/movera_offer_$id.caf').existsSync(), isTrue);
        // In the bundle: build file, file reference, group, Resources.
        expect(
          RegExp('movera_offer_$id\\.caf').allMatches(pbx).length,
          6,
          reason: '$id in the Runner project (as Movera has it)',
        );
      }
      // Nothing of the sounds the owner did not choose.
      for (final gone in ['chord', 'drop', 'tap']) {
        expect(
          File('assets/sounds/movera_offer_$gone.mp3').existsSync(),
          false,
        );
      }
      // The louder Movera: one file for the app, Android and old builds.
      final app = File('assets/sounds/radar_offer.mp3').readAsBytesSync();
      final raw = File(
        'android/app/src/main/res/raw/movera_offer.mp3',
      ).readAsBytesSync();
      expect(app, raw);
      final before = File(
        'docs/sound-voice/rejected/offer-sound-before-louder/radar_offer.mp3',
      ).readAsBytesSync();
      expect(app, isNot(before), reason: 'replaced by the louder one');
    });

    test('Android: one loud channel per sound, the old two kept', () {
      final kt = File(
        'android/app/src/main/kotlin/se/movera/driver/MainActivity.kt',
      ).readAsStringSync();
      expect(kt, contains('loud("movera_offers", title, R.raw.movera_offer)'));
      expect(kt, contains('"movera_offers_quiet"'));
      expect(kt, contains('"movera_offers_" + id'));
      final listed = RegExp(
        r'"(\w+)" to R\.raw\.movera_offer_(\w+)',
      ).allMatches(kt).map((m) => [m[1], m[2]]).toList();
      expect(listed.map((p) => p[0]), others, reason: 'the order of ids');
      for (final p in listed) {
        expect(p[0], p[1]);
      }
      expect(
        File('android/app/src/main/res/raw/keep.xml').readAsStringSync(),
        contains('@raw/movera_offer_*'),
      );
    });
  });

  group('start value and saved choice', () {
    test('driverSound.offerSoundStart: a known id, else Movera', () {
      expect(DriverSoundDefaults.standard.offerSoundStart, 'movera');
      for (final (raw, start) in [
        ({'offerSoundStart': 'echo'}, 'echo'),
        ({'offerSoundStart': 'chord'}, 'movera'),
        ({'offerSoundStart': 3}, 'movera'),
        ({'offerSoundStart': null}, 'movera'),
        (<String, Object?>{}, 'movera'),
      ]) {
        expect(DriverSoundDefaults.fromJson(raw).offerSoundStart, start);
      }
      expect(DriverSoundDefaults.fromJson('bad').offerSoundStart, 'movera');
    });

    test('the start value until the driver picks; his pick wins', () {
      expect(SoundSettings.offerSound.value, 'movera');
      SoundSettings.acceptConfig({'offerSoundStart': 'wave'});
      expect(SoundSettings.offerSound.value, 'wave');
      final saved = SoundSettings.choose('sound', 'offerSound', 'knock');
      expect(saved['offerSound'], 'knock');
      expect(saved[SoundSettings.ownKey], contains('offerSound'));
      SoundSettings.acceptConfig({'offerSoundStart': 'hop'});
      expect(SoundSettings.offerSound.value, 'knock');
      expect(SoundSettings.shown('sound')['offerSound'], 'knock');
      SoundSettings.reset();
      expect(SoundSettings.offerSound.value, 'hop', reason: 'sign-out');
    });

    test('restored from the phone; an unknown saved id is the start', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = SettingsRepository();
      await repo.save('sound', {
        'offerSound': 'glide',
        SoundSettings.ownKey: ['offerSound'],
      });
      await SoundSettings.restore(repository: repo);
      expect(SoundSettings.offerSound.value, 'glide');
      await repo.save('sound', {
        'offerSound': 'tap',
        SoundSettings.ownKey: ['offerSound'],
      });
      await SoundSettings.restore(repository: repo);
      expect(SoundSettings.offerSound.value, 'movera');
      // Not chosen by the driver (no own list): the start value.
      await repo.save('sound', {'offerSound': 'glide'});
      await SoundSettings.restore(repository: repo);
      expect(SoundSettings.offerSound.value, 'movera');
    });
  });

  group('the sound the app plays', () {
    test('the loop, Test alerts and the prime play the chosen sound', () async {
      final audio = _Audio();
      final player = AudioRadarSound(create: () => audio);
      await player.startLoop();
      expect(audio.played.last, 'sounds/radar_offer.mp3');
      SoundSettings.choose('sound', 'offerSound', 'sonar');
      expect(AudioRadarSound.file, 'sounds/movera_offer_sonar.mp3');
      await player.startLoop();
      expect(audio.played.last, 'sounds/movera_offer_sonar.mp3');
      await player.playOnce();
      expect(audio.played.last, 'sounds/movera_offer_sonar.mp3');
      await player.prime();
      expect(audio.played.last, 'sounds/movera_offer_sonar.mp3');
      // The picker's play button: that sound, not the chosen one.
      await player.playOnce(id: 'blip');
      expect(audio.played.last, 'sounds/movera_offer_blip.mp3');
      await player.dispose();
    });
  });

  for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('${mode.name}: the list reads (mockup 7)', (t) async {
      DriverAppTexts.language = 'fr';
      t.view.physicalSize = const Size(393, 852);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: moveraLightTheme(),
            darkTheme: moveraDarkTheme(),
            themeMode: mode,
            home: OfferSoundList(chosen: 'movera', onChoose: (_) {}),
          ),
        ),
      );
      await settle(t);
      // Dark: every word reads. Light: only today's grey second line of
      // the settings rows (textSecond, as sound_screens_test allows).
      final today = moveraLightTheme().extension<MoveraTokens>()!.textSecond;
      final issues = [
        for (final i in await contrastIssuesOnScreen(t, key, mode: mode))
          if (mode == ThemeMode.dark || i.ink != today) i,
      ];
      expect(issues, isEmpty, reason: issues.join('\n'));
    });

    testWidgets('${mode.name}: the row, the list of 11, pick, play, saved', (
      t,
    ) async {
      DriverAppTexts.language = 'fr';
      final semantics = t.ensureSemantics();
      t.view.physicalSize = const Size(393, 1500);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final played = <String>[];
      RadarOfferSound.debugSample = played.add;
      final sent = <String?>[];
      OfferSoundSync.debugChosen = sent.add;
      final repo = SettingsRepository();
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: moveraLightTheme(),
            darkTheme: moveraDarkTheme(),
            themeMode: mode,
            home: SoundAndVoice(repository: repo),
          ),
        ),
      );
      await settle(t);
      final row = find.byKey(const ValueKey('sound-offer-sound-row'));
      expect(
        find.descendant(of: row, matching: find.text('Son des offres')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('Movera')),
        findsOneWidget,
      );
      await t.tap(row);
      await settle(t);
      expect(find.byType(OfferSoundList), findsOneWidget);
      for (final id in ids) {
        expect(find.byKey(ValueKey('offer-sound-$id')), findsOneWidget);
      }
      final ticks = find.byWidgetPredicate(
        (w) => w is MoveraStrokeIcon && w.stroke == MoveraStroke.check,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('offer-sound-movera')),
          matching: ticks,
        ),
        findsOneWidget,
      );
      // The play button plays that sound and picks nothing.
      await t.tap(find.byKey(const ValueKey('offer-sound-play-echo')));
      await t.pump();
      expect(played, ['echo']);
      expect(SoundSettings.offerSound.value, 'movera');
      expect(find.bySemanticsLabel(RegExp('Écouter Echo')), findsOneWidget);
      // A tap on the row picks it: the tick moves, in use, saved.
      await t.tap(find.byKey(const ValueKey('offer-sound-sonar')));
      await settle(t);
      expect(SoundSettings.offerSound.value, 'sonar');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('offer-sound-sonar')),
          matching: ticks,
        ),
        findsOneWidget,
      );
      expect(ticks, findsOneWidget);
      final saved = await repo.read('sound');
      expect(saved['offerSound'], 'sonar');
      expect(saved[SoundSettings.ownKey], contains('offerSound'));
      Navigator.of(t.element(find.byType(OfferSoundList))).pop();
      await settle(t);
      expect(
        find.descendant(of: row, matching: find.text('Sonar')),
        findsOneWidget,
      );
      // The pick also went to the server sync (no server here): it ends
      // before the next test starts.
      // The pick also goes to the server sync (offer_sound_sync_test).
      expect(sent, ['sonar']);
      semantics.dispose();
    });
  }
}
