import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/low_battery_watch.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/voice_list.dart';
import 'package:movera/presentation/driver/sound/driver_alert_frame.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dark_mode/contrast_harness.dart';
import '../design/design_pages_harness.dart';
import 'sound_fakes.dart';

/// SOUND-VOICE logic, the screens (owner-approved mockups 1-5): every row
/// of Sound & voice works and is saved as the driver's own choice, the
/// test buttons play, the voice list plays and picks, Accessibility's
/// flash works, and the battery banner and the flash sit over the pages.
/// Light and dark.
void main() {
  const tall = Size(393, 1500);
  late FakeVoiceEngine engine;

  setUpAll(loadDesignFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SoundSettings.debugReset();
    TripVoice.debugReset();
    TripAnnouncer.debugReset();
    CallPresence.debugReset();
    FlashAlert.debugReset();
    engine = FakeVoiceEngine();
    TripVoice.debugEngine = engine;
  });
  tearDown(() {
    SoundSettings.debugReset();
    TripVoice.debugReset();
    FlashAlert.debugReset();
    RadarOfferSound.debugTest = null;
    DriverAppTexts.language = 'en';
  });

  Future<GlobalKey> pump(WidgetTester t, Widget page, ThemeMode mode) async {
    t.view.physicalSize = tall;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: moveraLightTheme(),
          darkTheme: moveraDarkTheme(),
          themeMode: mode,
          home: page,
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    return key;
  }

  /// Dark: every word reads. Light: only the settings rows' grey second
  /// line of today (textSecond, 4.19:1, every settings page's).
  Future<void> reads(WidgetTester t, GlobalKey key, ThemeMode mode) async {
    final today = moveraLightTheme().extension<MoveraTokens>()!.textSecond;
    final issues = await contrastIssuesOnScreen(t, key, mode: mode);
    final unexpected = [
      for (final i in issues)
        if (mode == ThemeMode.dark || i.ink != today) i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
    group(mode.name, () {
      testWidgets('Sound & voice: every row with the start values', (t) async {
        final key = await pump(t, const SoundAndVoice(), mode);
        expect(find.byType(MoveraSwitch), findsNWidgets(6));
        expect(t.widget<Slider>(find.byType(Slider)).value, .7);
        expect(find.text(tr.soundRecommended), findsOneWidget);
        for (final title in [
          tr.alwaysPlayTripRequests,
          tr.soundVoiceRowTitle,
          tr.voiceNavigation,
          tr.soundNavigationLower,
          tr.readRiderMessages,
          tr.soundTripEvents,
          tr.soundDeviceIssues,
          tr.testAlerts,
          tr.testVoice,
        ]) {
          expect(find.text(title), findsOneWidget, reason: title);
        }
        expect(find.text(tr.voiceClear), findsOneWidget);
        final values = [
          for (final s in t.widgetList<MoveraSwitch>(find.byType(MoveraSwitch)))
            s.value,
        ];
        // Always play on, navigation off, 30 % lower off, rider messages
        // off, trip events on, device issues on (plan 4a).
        expect(values, [true, false, false, false, true, true]);
        await reads(t, key, mode);
      });

      testWidgets('a switch is in use at once and saved as his own choice', (
        t,
      ) async {
        final repo = SettingsRepository();
        await pump(t, SoundAndVoice(repository: repo), mode);
        await t.tap(find.byType(MoveraSwitch).at(4));
        await t.pump(const Duration(milliseconds: 400));
        expect(SoundSettings.tripEvents.value, isFalse);
        final saved = await t.runAsync(() => repo.read('sound'));
        expect(saved!['tripEvents'], isFalse);
        expect(saved[SoundSettings.ownKey], ['tripEvents']);
        await t.tap(find.byType(MoveraSwitch).at(1));
        await t.pump(const Duration(milliseconds: 400));
        expect(SoundSettings.navigationVoice.value, isTrue);
        await t.drag(find.byType(Slider), const Offset(-120, 0));
        await t.pump(const Duration(milliseconds: 400));
        final after = await t.runAsync(() => repo.read('sound'));
        expect(after!['generalVolume'], lessThan(.7));
        expect(SoundSettings.volume.value, after['generalVolume']);
        expect(after[SoundSettings.ownKey], [
          'generalVolume',
          'tripEvents',
          'voiceNavigation',
        ]);
      });

      testWidgets('Test alerts plays the offer sound once; Test voice says '
          'a sample in the chosen voice', (t) async {
        var played = 0;
        RadarOfferSound.debugTest = () => played++;
        SoundSettings.acceptConfig({'voiceId': 'bright'});
        await pump(t, const SoundAndVoice(), mode);
        await t.tap(find.byKey(const ValueKey('sound-test-alerts')));
        await t.pump();
        expect(played, 1);
        await t.tap(find.byKey(const ValueKey('sound-test-voice')));
        await t.pump();
        await t.pump();
        expect(engine.said.single.text, tr.soundSaySample);
        expect(engine.said.single.pitch, TripVoicePreset.byId('bright').pitch);
      });

      testWidgets('the voice list plays each voice and picks one', (t) async {
        final repo = SettingsRepository();
        await pump(t, SoundAndVoice(repository: repo), mode);
        await t.tap(find.byKey(const ValueKey('sound-voice-row')));
        await t.pumpAndSettle();
        expect(find.byType(VoiceList), findsOneWidget);
        for (final id in tripVoiceIds) {
          expect(find.text(tripVoiceName(id)), findsOneWidget);
        }
        await t.tap(find.byKey(const ValueKey('voice-play-deep')));
        await t.pump();
        await t.pump();
        expect(engine.said.last.pitch, TripVoicePreset.byId('deep').pitch);
        expect(SoundSettings.voiceId.value, 'clear', reason: 'only played');
        await t.tap(find.byKey(const ValueKey('voice-warm')));
        await t.pump(const Duration(milliseconds: 400));
        expect(SoundSettings.voiceId.value, 'warm');
        final saved = await t.runAsync(() => repo.read('sound'));
        expect(saved!['voiceId'], 'warm');
        await t.pageBack();
        await t.pumpAndSettle();
        expect(find.text(tr.voiceWarm), findsOneWidget);
      });

      testWidgets('the voice list reads', (t) async {
        final key = await pump(
          t,
          VoiceList(selected: 'clear', onChoose: (_) {}),
          mode,
        );
        await reads(t, key, mode);
      });

      testWidgets('Accessibility: Flash for requests works and is his own '
          'choice', (t) async {
        final repo = SettingsRepository();
        final key = await pump(t, Accessibility(repository: repo), mode);
        expect(find.text(tr.soundFlashSubtitle), findsOneWidget);
        final flash = find.byType(MoveraSwitch).first;
        expect(t.widget<MoveraSwitch>(flash).value, isFalse);
        await reads(t, key, mode);
        await t.tap(flash);
        await t.pump(const Duration(milliseconds: 400));
        expect(SoundSettings.flash.value, isTrue);
        expect(OfferAlertSettings.vibrate.value, isTrue);
        final saved = await t.runAsync(() => repo.read('accessibility'));
        expect(saved!['flash'], isTrue);
        expect(saved[SoundSettings.ownKey], ['flash']);
      });

      testWidgets('the battery banner over the pages, which move down; X '
          'closes it; the flash over all', (t) async {
        final battery = FakeBattery()..percent = 22;
        final watch = LowBatteryWatch(reader: battery);
        addTearDown(watch.dispose);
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
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(padding: const EdgeInsets.only(top: 59)),
                child: DriverAlertFrame(battery: watch, child: child!),
              ),
              home: const Scaffold(body: SafeArea(child: Text('page'))),
            ),
          ),
        );
        await t.pump();
        await t.pump();
        final strip = find.byKey(const ValueKey('battery-strip'));
        expect(strip, findsOneWidget);
        final box = t.getRect(strip);
        expect(box.top, 0);
        expect(box.width, 393);
        expect(t.getTopLeft(find.text('page')).dy, closeTo(box.bottom, .5));
        final k = MoveraTokens.of(t.element(strip));
        expect(t.widget<Material>(strip).color, k.batteryBanner);
        expect(k.batteryBanner, const Color(0xFFFE6E00));
        final words = tr.soundBatteryBanner(22);
        expect(
          t.widget<Text>(find.text(words)).style!.color,
          k.batteryBannerInk,
        );
        // Owner 30 Dec chose white: his exception to 4.5:1.
        expect(k.batteryBannerInk, const Color(0xFFFFFFFF));
        final issues = await contrastIssuesOnScreen(t, key, mode: mode);
        expect([for (final i in issues) i.text], [words]);
        await t.tap(find.byKey(const ValueKey('battery-strip-close')));
        await t.pump();
        expect(strip, findsNothing);
        expect(t.getTopLeft(find.text('page')).dy, 59, reason: 'back up');

        // 5 % and below: the same banner, RED (owner addition 30 Dec), the
        // same red in both modes, white words that read 4.5:1 there.
        battery.percent = 4;
        await watch.check();
        await t.pump();
        expect(strip, findsOneWidget);
        expect(t.widget<Material>(strip).color, k.batteryBannerCritical);
        expect(k.batteryBannerCritical, const Color(0xFFD22A0A));
        final last = tr.soundBatteryBanner(4);
        expect(
          t.widget<Text>(find.text(last)).style!.color,
          k.batteryBannerInk,
        );
        expect([
          for (final i in await contrastIssuesOnScreen(t, key, mode: mode))
            i.text,
        ], isEmpty);
        expect(
          t.getTopLeft(find.text('page')).dy,
          closeTo(t.getRect(strip).bottom, .5),
        );
        await t.tap(find.byKey(const ValueKey('battery-strip-close')));
        await t.pump();
        expect(strip, findsNothing);

        SoundSettings.choose('accessibility', 'flash', true);
        FlashAlert.torch = _NoTorch();
        FlashAlert.blink();
        await t.pump();
        final overlay = find.byKey(const ValueKey('flash-overlay'));
        expect(overlay, findsOneWidget);
        expect(t.widget<ColoredBox>(overlay).color, k.flashBlink);
        expect(t.getRect(overlay), const Rect.fromLTWH(0, 0, 393, 852));
        // Taps go through it.
        expect(
          find.ancestor(of: overlay, matching: find.byType(IgnorePointer)),
          findsWidgets,
        );
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(overlay, findsNothing);
      });
    });
  }
}

class _NoTorch implements TorchDevice {
  @override
  Future<bool> available() async => false;
  @override
  Future<void> on() async {}
  @override
  Future<void> off() async {}
}
