import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/low_battery_watch.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/core/sound/voice_engine.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/presentation/driver/sound/driver_alert_frame.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dark_mode/contrast_harness.dart';
import '../design/design_pages_harness.dart';
import 'sound_fakes.dart';

/// SOUND-VOICE logic, the screens (owner-approved mockups 1-5): every row
/// of Sound & voice works and is saved as the driver's own choice, the
/// test buttons play, Trip voice is one switch (owner ~19:05 UTC 30
/// Dec: one man voice, on / off only), Accessibility's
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
    // A phone with a man voice (no hint), unless a test says otherwise.
    engine = FakeVoiceEngine(const [
      PhoneVoice(name: 'Daniel', locale: 'en-GB'),
    ]);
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
        expect(find.byType(MoveraSwitch), findsNWidgets(7));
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
        expect(find.byKey(const ValueKey('sound-no-man-voice')), findsNothing);
        final values = [
          for (final s in t.widgetList<MoveraSwitch>(find.byType(MoveraSwitch)))
            s.value,
        ];
        // Always play on, Trip voice on, navigation off, 30 % lower off,
        // rider messages off, trip events on, device issues on (plan 4a).
        expect(values, [true, true, false, false, false, true, true]);
        await reads(t, key, mode);
      });

      testWidgets('a switch is in use at once and saved as his own choice', (
        t,
      ) async {
        final repo = SettingsRepository();
        await pump(t, SoundAndVoice(repository: repo), mode);
        await t.tap(find.byType(MoveraSwitch).at(5));
        await t.pump(const Duration(milliseconds: 400));
        expect(SoundSettings.tripEvents.value, isFalse);
        final saved = await t.runAsync(() => repo.read('sound'));
        expect(saved!['tripEvents'], isFalse);
        expect(saved[SoundSettings.ownKey], ['tripEvents']);
        await t.tap(find.byType(MoveraSwitch).at(2));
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
          'a sample in the man voice', (t) async {
        var played = 0;
        RadarOfferSound.debugTest = () => played++;
        engine = FakeVoiceEngine(const [
          PhoneVoice(name: 'Serena', locale: 'en-GB', gender: 'female'),
          PhoneVoice(name: 'Daniel', locale: 'en-GB'),
        ]);
        TripVoice.debugEngine = engine;
        await pump(t, const SoundAndVoice(), mode);
        await t.tap(find.byKey(const ValueKey('sound-test-alerts')));
        await t.pump();
        expect(played, 1);
        await t.tap(find.byKey(const ValueKey('sound-test-voice')));
        await t.pump();
        await t.pump();
        expect(engine.said.single.text, tr.soundSaySample);
        expect(engine.said.single.voice?.name, 'Daniel');
        expect(engine.said.single.pitch, 1);
      });

      testWidgets('Trip voice off: saved, the other voice switches and Test '
          'voice go grey, nothing is said; on again: they work', (t) async {
        final repo = SettingsRepository();
        await pump(t, SoundAndVoice(repository: repo), mode);
        final row = find.byKey(const ValueKey('sound-voice-row'));
        final voiceSwitch = find.descendant(
          of: row,
          matching: find.byType(MoveraSwitch),
        );
        await t.tap(voiceSwitch);
        await t.pump(const Duration(milliseconds: 400));
        expect(SoundSettings.tripVoice.value, isFalse);
        final saved = await t.runAsync(() => repo.read('sound'));
        expect(saved!['tripVoice'], isFalse);
        expect(saved[SoundSettings.ownKey], ['tripVoice']);
        final switches = t
            .widgetList<MoveraSwitch>(find.byType(MoveraSwitch))
            .toList();
        expect(switches[0].onChanged, isNotNull, reason: 'Always play');
        expect(switches[1].onChanged, isNotNull, reason: 'Trip voice');
        for (var i = 2; i < 7; i++) {
          expect(switches[i].onChanged, isNull, reason: 'grey: $i');
        }
        expect(
          t
              .widget<MoveraButton>(
                find.byKey(const ValueKey('sound-test-voice')),
              )
              .onTap,
          isNull,
        );
        expect(
          t
              .widget<MoveraButton>(
                find.byKey(const ValueKey('sound-test-alerts')),
              )
              .onTap,
          isNotNull,
          reason: 'the sounds stay',
        );
        expect(TripVoice.speak('x', kind: VoiceKind.event), isFalse);
        await t.tap(voiceSwitch);
        await t.pump(const Duration(milliseconds: 400));
        expect(SoundSettings.tripVoice.value, isTrue);
        expect(
          t.widget<MoveraSwitch>(find.byType(MoveraSwitch).at(2)).onChanged,
          isNotNull,
        );
      });

      testWidgets('no man voice on the phone: the hint under Trip voice '
          '(owner V1)', (t) async {
        engine = FakeVoiceEngine(const [
          PhoneVoice(name: 'Serena', locale: 'en-GB', gender: 'female'),
        ]);
        TripVoice.debugEngine = engine;
        final key = await pump(t, const SoundAndVoice(), mode);
        final hint = find.byKey(const ValueKey('sound-no-man-voice'));
        expect(hint, findsOneWidget);
        expect(find.text(tr.soundNoManVoiceHint), findsOneWidget);
        expect(t.widget<MoveraNotice>(hint).text, tr.soundNoManVoiceHint);
        // Right under the Trip voice row.
        final row = t.getRect(find.byKey(const ValueKey('sound-voice-row')));
        final under = t.getRect(hint);
        expect(under.top, greaterThanOrEqualTo(row.bottom - .5));
        expect(under.top - row.bottom, lessThan(40));
        expect(
          t.getRect(find.text(tr.voiceNavigation)).top,
          greaterThan(under.bottom),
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
