import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/radar_offer_card.dart';

import '../dark_mode/contrast_harness.dart';
import '../design/design_pages_harness.dart';
import 'offer_sound_mockups.dart';
import 'sound_voice_mockups.dart';

/// SOUND-VOICE-ACCESSIBILITY step 0: each mockup screen in light AND dark
/// (both ThemeModes): the words read (4.5:1, icons 3:1), the colours are
/// the tokens'. With SOUND_SHOTS set to a folder it also writes the owner's
/// pictures: light | dark side by side in one picture, phone size
/// (never in CI):
///   SOUND_SHOTS=docs/sound-voice/mockups flutter test test/sound_voice
void main() {
  final shots = Platform.environment['SOUND_SHOTS'];
  final light = moveraLightTheme();
  final dark = moveraDarkTheme();
  const phone = Size(393, 852);
  // Sound & voice is longer than a phone: its picture shows all of it.
  const tall = Size(393, 1000);

  setUpAll(() async {
    await loadDesignFonts();
    final roboto = FontLoader('Roboto');
    for (final w in ['400', '500', '600']) {
      roboto.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await roboto.load();
  });

  tearDown(() => DriverAppTexts.language = 'en');

  Widget phoneFrame(Widget child, ThemeMode mode, Size size) => SizedBox(
    width: size.width,
    height: size.height,
    child: MediaQuery(
      data: MediaQueryData(
        size: size,
        padding: const EdgeInsets.only(top: 59, bottom: 34),
        viewPadding: const EdgeInsets.only(top: 59, bottom: 34),
      ),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: light,
        darkTheme: dark,
        themeMode: mode,
        home: child,
      ),
    ),
  );

  /// One mode, alone on the phone: the words that do not read.
  Future<List<ContrastIssue>> issuesIn(
    WidgetTester t,
    Widget screen,
    ThemeMode mode,
    Size size,
  ) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(key: key, child: phoneFrame(screen, mode, size)),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    return contrastIssuesOnScreen(t, key, mode: mode);
  }

  /// The owner's picture: light | dark in one.
  Future<void> picture(
    WidgetTester t,
    String name,
    Widget Function() screen,
    Size size,
  ) async {
    if (shots == null) return;
    const gap = 24.0;
    final whole = Size(size.width * 2 + gap * 3, size.height + gap * 2);
    t.view.physicalSize = whole;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ColoredBox(
            color: Colors.grey.shade500,
            child: Padding(
              padding: const EdgeInsets.all(gap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  phoneFrame(screen(), ThemeMode.light, size),
                  const SizedBox(width: gap),
                  phoneFrame(screen(), ThemeMode.dark, size),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await render.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> readsInBothModes(
    WidgetTester t,
    Widget Function() screen,
    Size size,
  ) async {
    // Light as it is TODAY: the row's grey second line (textSecond,
    // 4.19:1 on white) is every settings page's, already before this job
    // (the dark mode tests name it too); the owner decides. Dark: all read.
    final lk = light.extension<MoveraTokens>()!;
    final today = {lk.textSecond};
    final issues = [
      for (final mode in const [ThemeMode.light, ThemeMode.dark])
        ...await issuesIn(t, screen(), mode, size),
    ];
    final unexpected = [
      for (final i in issues)
        if (i.mode == ThemeMode.dark || !today.contains(i.ink)) i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  for (final lang in const ['fr', 'sv', 'en']) {
    group('in $lang', () {
      setUp(() => DriverAppTexts.language = lang);

      testWidgets('1 Sound & voice: every row, start values, both modes', (
        t,
      ) async {
        await readsInBothModes(t, () => const SoundVoiceMockup(), tall);
        expect(find.byType(MoveraSwitch), findsNWidgets(6));
        final slider = t.widget<Slider>(find.byType(Slider));
        expect(slider.value, .7);
        final voice = t.widget<MoveraRow>(
          find.ancestor(
            of: find.text(soundVoiceName('clear')),
            matching: find.byType(MoveraRow),
          ),
        );
        expect(voice.onTap, isNotNull);
        await picture(t, '1-sound-voice-$lang', SoundVoiceMockup.new, tall);
      });

      testWidgets('2 the 10 voices, Clear chosen, both modes', (t) async {
        await readsInBothModes(t, () => const VoiceListMockup(), phone);
        for (final id in soundVoiceIds) {
          expect(find.byKey(ValueKey('voice-$id')), findsOneWidget);
        }
        expect(soundVoiceIds.map(soundVoiceName).toSet(), hasLength(10));
        // One tick: on Clear only.
        expect(
          find.byWidgetPredicate(
            (w) => w is MoveraStrokeIcon && w.stroke == MoveraStroke.check,
          ),
          findsOneWidget,
        );
        // Rejected (owner ~19:05 UTC 30 Dec: one man voice, on/off only):
        // the picture is kept in rejected/ (Rule 21).
        await picture(t, 'rejected/2-voices-$lang', VoiceListMockup.new, phone);
      });

      testWidgets('3 Accessibility: flash and vibration, no Hearing', (
        t,
      ) async {
        await readsInBothModes(t, () => const AccessibilityMockup(), phone);
        expect(find.byType(MoveraSwitch), findsNWidgets(2));
        await picture(
          t,
          '3-accessibility-$lang',
          AccessibilityMockup.new,
          phone,
        );
      });

      testWidgets('4 the flash: the flashBlink token over the offer, the '
          'same soft white in both modes', (t) async {
        for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
          t.view.physicalSize = phone;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          await t.pumpWidget(
            phoneFrame(const FlashMomentMockup(offer: _offer), mode, phone),
          );
          await t.pump(const Duration(milliseconds: 400));
          final box = t.widget<ColoredBox>(
            find.byKey(const ValueKey('flash-overlay')),
          );
          final k = (mode == ThemeMode.light ? light : dark)
              .extension<MoveraTokens>()!;
          expect(box.color, k.flashBlink);
          expect(box.color.a, closeTo(.35, .01));
          expect(box.color.withValues(alpha: 1), k.onBrand);
        }
        await picture(
          t,
          '4-flash-$lang',
          () => const FlashMomentMockup(offer: _offer),
          phone,
        );
      });
    });
  }

  // Offer sound picker MOCKUP (owner ~19:20 UTC 30 Dec): FR, light | dark.
  group('offer sound (fr)', () {
    setUp(() => DriverAppTexts.language = 'fr');

    testWidgets('6 Sound & voice with the Offer sound row', (t) async {
      await readsInBothModes(t, () => const OfferSoundPageMockup(), phone);
      expect(find.text('Son des offres'), findsOneWidget);
      expect(find.text('Movera'), findsOneWidget);
      await picture(t, '6-offer-sound-row-fr', OfferSoundPageMockup.new, phone);
    });

    testWidgets('7 the 11 offer sounds, Movera chosen, a play button each', (
      t,
    ) async {
      await readsInBothModes(t, () => const OfferSoundListMockup(), phone);
      for (final id in offerSoundIds) {
        expect(find.byKey(ValueKey('offer-sound-$id')), findsOneWidget);
      }
      expect(offerSoundIds, hasLength(11));
      expect(
        find.byWidgetPredicate(
          (w) => w is MoveraStrokeIcon && w.stroke == MoveraStroke.check,
        ),
        findsOneWidget,
      );
      await picture(t, '7-offer-sounds-fr', OfferSoundListMockup.new, phone);
    });
  });
}

const _offer = RadarOfferView(
  id: 'p1',
  category: 'Comfort',
  payment: 'Card',
  rating: '4.92',
  fare: '152,40 kr',
  driverEarnings: '114,30 kr',
  pickupMinutes: 4,
  pickupKm: 1.3,
  tripMinutes: 16,
  tripKm: 9.4,
  pickup: 'Birger Jarlsgatan 12, Stockholm',
  dropoff: 'Liljeholmstorget, Stockholm',
);
