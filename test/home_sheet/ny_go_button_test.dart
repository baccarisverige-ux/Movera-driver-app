// New Year designs 19, 21, 22, 25, 26, 27, 29 (owner approved 29 Dec 2026,
// Rules repo plan/NEW-YEAR-DESIGN.md): Home's Go button going online and
// offline, the green "ON" (design 29 removes design 20's green dot), the
// red button, and their sounds. The radar's
// own light while online stays as today (owner's RULE).
//
// Pictures: HOME_SHEET_SHOTS=<dir> flutter test test/home_sheet/ny_go_button_test.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:movera/core/sound/offer_alert.dart';
import 'package:movera/core/sound/online_switch_sound.dart';
import 'package:movera/core/sound/phone_sound.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';
import 'package:movera/widgets/movera_radar_orb.dart';

import '_home.dart';

Finder _key(String key) => find.byKey(ValueKey<String>(key));

void _tapGo(WidgetTester tester) => tester
    .widget<GestureDetector>(_key('trip-radar-touch-target'))
    .onTap
    ?.call();

Rect _button(WidgetTester tester) => tester.getRect(_key('home-go-button'));

double _opacityOf(WidgetTester tester, Finder child) {
  var opacity = 1.0;
  for (final o in tester.widgetList<Opacity>(
    find.ancestor(of: child, matching: find.byType(Opacity)),
  )) {
    opacity *= o.opacity;
  }
  return opacity;
}

Color _disc(WidgetTester tester) =>
    (tester.widget<DecoratedBox>(_key('home-go-blue')).decoration
            as BoxDecoration)
        .color!;

BorderSide _ring(WidgetTester tester) =>
    ((tester.widget<DecoratedBox>(_key('home-go-ring')).decoration
                    as BoxDecoration)
                .border!
            as Border)
        .top;

const _thump = 'sound:${OnlineSwitchSound.tap}';
const _onSound = 'sound:${OnlineSwitchSound.online}';
const _offSound = 'sound:${OnlineSwitchSound.offline}';

void main() {
  late List<String> alerts;

  setUp(() {
    OnlineSwitchSound.debugReset();
    alerts = <String>[];
    OnlineSwitchSound.debugAlert = alerts.add;
    PhoneSoundCheck.debugRead = () async => PhoneSound.on;
    OfferAlertSettings.reset();
  });

  tearDown(() {
    OnlineSwitchSound.debugReset();
    PhoneSoundCheck.debugRead = null;
    OfferAlertSettings.reset();
  });

  group('sounds (designs 25 + 27)', () {
    test('the thump and the cleaned sounds are bundled; old files stay', () {
      expect(OnlineSwitchSound.tap, 'sounds/radar_tap_thump.mp3');
      expect(OnlineSwitchSound.online, 'sounds/radar_on_clean2.mp3');
      expect(OnlineSwitchSound.offline, 'sounds/radar_off_clean2.mp3');
      for (final f in <String>[
        'assets/${OnlineSwitchSound.tap}',
        'assets/${OnlineSwitchSound.online}',
        'assets/${OnlineSwitchSound.offline}',
        'assets/sounds/radar_on_clean.mp3',
        'assets/sounds/radar_off_clean.mp3',
        'assets/sounds/radar_on.mp3',
        'assets/sounds/radar_off.mp3',
      ]) {
        expect(File(f).existsSync(), isTrue, reason: f);
      }
      // The diagnostic trace's radar_on detector (contract v0.18.193)
      // still knows the online sound; the thump is not mistaken for it.
      expect(OnlineSwitchSound.online, contains('radar_on'));
      expect(OnlineSwitchSound.offline, contains('radar_off'));
      expect(OnlineSwitchSound.tap, isNot(contains('radar_on')));
    });

    test('the trace detector still flags the new online sound without a '
        'tap, never the thump', () {
      TraceEvent e(
        int m,
        String a,
        String n, [
        Map<String, Object> f = const {},
      ]) => TraceEvent(DateTime.utc(2026, 12, 29), m, a, n, f);
      String file(String asset) => asset.split('/').last;
      final detector = SuspiciousSoundDetector();
      expect(detector.check(e(1000, 'app', 'resumed')), isNull);
      expect(
        detector.check(
          e(1200, 'sound', 'play', {'file': file(OnlineSwitchSound.tap)}),
        ),
        isNull,
      );
      expect(
        detector.check(
          e(2200, 'sound', 'play', {'file': file(OnlineSwitchSound.online)}),
        ),
        'radar_on_no_tap',
      );
      for (final asset in [OnlineSwitchSound.tap, OnlineSwitchSound.online]) {
        expect(TraceScrub.unsafe(file(asset)), isFalse, reason: asset);
      }
    });

    test('the thump: no haptic of its own, quiet on silent', () async {
      await OnlineSwitchSound.tapped();
      expect(alerts, <String>[_thump]);
      PhoneSoundCheck.debugRead = () async => PhoneSound.off;
      await OnlineSwitchSound.tapped();
      expect(alerts, <String>[_thump]);
    });
  });

  testWidgets('design 19 + 29: same button, "Go" 18.5 a bit higher, "ON" '
      '15.3 three points higher', (tester) async {
    final session = await pumpHome(tester, language: 'fr');
    expect(_disc(tester), HomeGoLook.blue);
    expect(_ring(tester).width, HomeGoLook.ringStroke);
    expect(_ring(tester).color, HomeGoLook.ring);
    expect(_button(tester).width, closeTo(HomeGoLook.size, 0.5));
    final go = tester.widget<Text>(_key('home-go-word'));
    expect(go.style!.fontSize, 18.5);
    final middle = _button(tester).center.dy;
    expect(
      tester.getRect(_key('home-go-word')).center.dy - middle,
      closeTo(-1, 0.3),
    );
    await shot(tester, 'ny19-01-go');
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 40);
    final on = tester.widget<Text>(_key('home-go-status'));
    expect(on.data, 'ON');
    expect(on.style!.fontSize, 15.3);
    expect(
      tester.getRect(_key('home-go-status')).center.dy - middle,
      closeTo(-3, 0.3),
    );
    expect(_disc(tester), HomeGoLook.blue);
    await close(tester);
  });

  testWidgets('design 19 + 27: Go rises and fades, the loading circle and the '
      'light once around, then ON comes down with its sound', (tester) async {
    final session = await pumpHome(tester, language: 'fr');
    final middle = _button(tester).center.dy;
    _tapGo(tester);
    await tester.pump();
    await tester.pump();
    // Design 25: the slow low thump at the tap, nothing else yet.
    expect(alerts, <String>[_thump]);
    expect(session.isGoingOnline, isTrue);

    await tester.pump(const Duration(milliseconds: 300));
    final out = _key('home-go-word-out');
    expect(out, findsOneWidget);
    final fading = _opacityOf(tester, out);
    expect(fading, inExclusiveRange(0, 1));
    // It rises a little.
    expect(tester.getRect(out).center.dy - middle, lessThan(-1.5));
    expect(_key('home-go-spinner'), findsOneWidget);
    // No rings, no dots, no colour change.
    expect(_disc(tester), HomeGoLook.blue);
    expect(_ring(tester).width, HomeGoLook.ringStroke);
    expect(_key('home-go-light'), findsNothing);
    expect(_key('home-go-dot'), findsNothing);
    await shot(tester, 'ny19-02-go-rises');

    await tester.pump(const Duration(milliseconds: 600));
    expect(out, findsNothing);
    expect(_key('home-go-spinner'), findsOneWidget);
    expect(_key('home-go-ring-light'), findsOneWidget);
    final light = tester.widget<CustomPaint>(_key('home-go-ring-light'));
    final first = (light.painter! as HomeGoRingLightPainter).turn;
    expect(first, inExclusiveRange(0, 1));
    await shot(tester, 'ny19-03-loading-light');

    // Online after 1.4 s, but the light ends its one turn first.
    await tester.pump(const Duration(milliseconds: 700));
    expect(session.isOnline, isTrue);
    final later =
        (tester.widget<CustomPaint>(_key('home-go-ring-light')).painter!
                as HomeGoRingLightPainter)
            .turn;
    expect(later, greaterThan(first));
    expect(_key('home-go-status'), findsNothing);
    expect(alerts, isNot(contains(_onSound)));

    // "ON" shows up: its sound starts at that moment, not before.
    var shownAt = -1;
    var soundAt = -1;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (shownAt < 0 && _key('home-go-status').evaluate().isNotEmpty) {
        shownAt = i;
      }
      if (soundAt < 0 && alerts.contains(_onSound)) soundAt = i;
    }
    expect(shownAt, greaterThanOrEqualTo(0));
    expect(soundAt, shownAt);
    expect(alerts.where((a) => a == _onSound), hasLength(1));
    expect(_key('home-go-ring-light'), findsNothing);
    expect(_key('home-go-spinner'), findsNothing);
    await close(tester);
  });

  testWidgets('design 19: ON comes down softly into place', (tester) async {
    await pumpHome(tester, language: 'fr');
    final middle = _button(tester).center.dy;
    _tapGo(tester);
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (_key('home-go-status').evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 150));
    final on = _key('home-go-status');
    expect(_opacityOf(tester, on), inExclusiveRange(0, 1));
    final coming = tester.getRect(on).center.dy - middle;
    expect(coming, lessThan(-3.2));
    await shot(tester, 'ny19-04-on-comes-down');
    await frames(tester, 8);
    expect(_opacityOf(tester, on), 1);
    expect(tester.getRect(on).center.dy - middle, closeTo(-3, 0.3));
    await shot(tester, 'ny19-05-on');
    await close(tester);
  });

  testWidgets('design 29: blue ON, sheet down: no green dot; "ON" flat '
      'green #22C55E with a thin white outline; button and radar light '
      'unchanged', (tester) async {
    final session = await pumpHome(tester, language: 'fr');
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 40);
    // Design 20's green dot is gone.
    expect(_key('home-go-dot'), findsNothing);
    expect(find.byType(RadarStatusDot), findsNothing);
    // The letters: flat solid green, no shadow, no gradient.
    final on = tester.widget<Text>(_key('home-go-status'));
    expect(on.data, 'ON');
    expect(on.style!.color, const Color(0xFF22C55E));
    expect(on.style!.foreground, isNull);
    expect(on.style!.shadows, isNull);
    // The outline: the same word under it, a white stroke 1.5 outside the
    // letters (3 wide, half of it under the fill), same size and place.
    final outline = _key('home-go-status-outline');
    final edge = tester.widget<RichText>(outline).text as TextSpan;
    expect(edge.text, 'ON');
    expect(edge.style!.fontSize, on.style!.fontSize);
    expect(edge.style!.fontWeight, on.style!.fontWeight);
    expect(edge.style!.shadows, isNull);
    // One "ON" to find, tap and read: the outline is only paint.
    expect(find.text('ON'), findsOneWidget);
    expect(
      find.ancestor(of: outline, matching: find.byType(ExcludeSemantics)),
      findsWidgets,
    );
    final paint = edge.style!.foreground!;
    expect(paint.style, PaintingStyle.stroke);
    expect(paint.strokeWidth, 3);
    expect(paint.color, Colors.white);
    expect(paint.shader, isNull);
    expect(paint.maskFilter, isNull);
    expect(tester.getRect(outline), tester.getRect(_key('home-go-status')));
    // Drawn under the fill.
    final stack = tester.widget<Stack>(
      find.ancestor(of: outline, matching: find.byType(Stack)).first,
    );
    final keys = stack.children.map((w) => w.key).toList();
    expect(
      keys.indexOf(const ValueKey<String>('home-go-status-outline')),
      lessThan(keys.indexOf(const ValueKey<String>('home-go-status'))),
    );
    // The button is not changed.
    expect(_disc(tester), HomeGoLook.blue);
    expect(_ring(tester).width, HomeGoLook.ringStroke);
    expect(_ring(tester).color, HomeGoLook.ring);
    expect(_button(tester).width, closeTo(HomeGoLook.size, 0.5));
    // RULE: the radar's light while online is today's.
    expect(_key('home-go-light'), findsOneWidget);
    expect(
      tester.widget<CustomPaint>(_key('home-go-light')).painter,
      isA<HomeGoLightPainter>(),
    );
    await shot(tester, 'ny29-01-on-green');
    await close(tester);
  });

  testWidgets('design 21 + 26: online, sheet up: red #D42020, thick white '
      'circle, OFF slightly up with a line under the O, the white hand', (
    tester,
  ) async {
    final session = await pumpHome(tester, language: 'fr');
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 40);
    await open(tester);
    expect(_disc(tester), const Color(0xFFD42020));
    expect(_ring(tester).color, Colors.white);
    expect(_ring(tester).width, 1.7);
    expect(_key('home-go-dot'), findsNothing);
    final button = _button(tester);
    final off = _key('home-go-status');
    expect(tester.widget<Text>(off).data, 'OFF');
    expect(tester.widget<Text>(off).style!.color, Colors.white);
    final word = tester.getRect(off);
    expect(word.center.dy, lessThan(button.center.dy - 8));
    // The small white line under the first letter.
    final line = tester.getRect(_key('home-go-off-line'));
    expect(line.left, closeTo(word.left, 0.5));
    expect(line.width, inExclusiveRange(4, word.width / 2));
    expect(line.top, greaterThan(word.bottom));
    expect(
      tester.widget<Container>(_key('home-go-off-line')).color,
      Colors.white,
    );
    // The owner's white hand, centred under OFF.
    final hand = tester.widget<Image>(_key('home-go-hand'));
    expect((hand.image as AssetImage).assetName, HomeGoLook.stopHand);
    expect(File(HomeGoLook.stopHand).existsSync(), isTrue);
    final handAt = tester.getRect(_key('home-go-hand'));
    expect(handAt.center.dx, closeTo(button.center.dx, 0.5));
    expect(handAt.top, greaterThan(line.bottom));
    expect(handAt.center.dx, closeTo(word.center.dx, 1));
    // RULE: the radar's light while online stays, sheet up too.
    expect(_key('home-go-light'), findsOneWidget);
    await shot(tester, 'ny21-01-sheet-up-red');
    await close(tester);
  });

  testWidgets('design 22 + 25 + 27: sheet up, tap red: thump, OFF fades, '
      'loading, red disappears with today\'s sound, then the sheet down with '
      'Go on top', (tester) async {
    final session = await pumpHome(tester, language: 'fr');
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 40);
    await open(tester);
    expect(panel(tester).panelPosition, greaterThan(0.9));
    final place = _button(tester);
    alerts.clear();

    _tapGo(tester);
    await tester.pump();
    await tester.pump();
    expect(alerts.first, _thump);
    // Offline at once, as before: the feed closes, no offer comes.
    expect(session.isOnline, isFalse);

    await tester.pump(const Duration(milliseconds: 300));
    expect(panel(tester).panelPosition, greaterThan(0.9));
    expect(_disc(tester), HomeGoLook.stopRed);
    final off = _key('home-go-status');
    expect(off, findsOneWidget);
    expect(tester.widget<Text>(off).data, 'OFF');
    expect(_opacityOf(tester, off), inExclusiveRange(0, 1));
    expect(_key('home-go-spinner'), findsOneWidget);
    expect(_key('home-go-light'), findsNothing);

    await tester.pump(const Duration(milliseconds: 700));
    expect(off, findsNothing);
    expect(_key('home-go-spinner'), findsOneWidget);
    expect(panel(tester).panelPosition, greaterThan(0.9));
    expect(alerts, isNot(contains(_offSound)));

    // The loading ends: the red button starts to disappear, with the
    // offline sound at that moment; the sheet is still up.
    await tester.pump(const Duration(milliseconds: 1000));
    expect(alerts, isNot(contains(_offSound)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(alerts.where((a) => a == _offSound), hasLength(1));
    expect(
      tester.widget<Opacity>(_key('home-go-vanish')).opacity,
      inExclusiveRange(0, 1),
    );
    expect(panel(tester).panelPosition, greaterThan(0.9));

    // Gone: the sheet slides down and the blue Go rides its top edge.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 120));
    final position = panel(tester).panelPosition;
    expect(position, inExclusiveRange(0.02, 1));
    expect(_disc(tester), HomeGoLook.blue);
    expect(_key('home-go-word'), findsOneWidget);
    final riding = _button(tester);
    expect(riding.center.dy, lessThan(place.center.dy - 40));
    var last = riding.center.dy;
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      final now = _button(tester).center.dy;
      expect(now, greaterThanOrEqualTo(last - 0.01));
      last = now;
    }
    await frames(tester, 6);
    expect(panel(tester).panelPosition, closeTo(0, 0.01));
    expect(_button(tester).center.dy, closeTo(place.center.dy, 0.5));
    expect(_button(tester).center.dx, closeTo(place.center.dx, 0.5));
    expect(tester.widget<Text>(_key('home-go-word')).data, 'Go');
    expect(alerts.where((a) => a == _offSound), hasLength(1));
    await close(tester);
  });

  // The pictures of going offline, apart: taking one moves the clock.
  testWidgets('pictures: going offline with the sheet up', (tester) async {
    if (shotsDir == null) return;
    final session = await pumpHome(tester, language: 'fr');
    session
      ..beginGoingOnline()
      ..completeGoingOnline();
    await frames(tester, 40);
    await open(tester);
    _tapGo(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await shot(tester, 'ny22-01-off-fades');
    await tester.pump(const Duration(milliseconds: 900));
    await shot(tester, 'ny22-02-loading');
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 640));
    await shot(tester, 'ny22-03-red-disappears');
    await tester.pump(const Duration(milliseconds: 200));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await shot(tester, 'ny22-04-go-on-sheet');
    await frames(tester, 12);
    await shot(tester, 'ny22-05-go-in-place');
    await close(tester);
  });

  testWidgets('reduce motion: no rising, no light, a still loading circle; '
      'going offline the sheet comes down at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final session = await pumpHome(tester, language: 'fr');
    _tapGo(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_key('home-go-word-out'), findsNothing);
    expect(_key('home-go-ring-light'), findsNothing);
    final spinner = tester.widget<CircularProgressIndicator>(
      find.descendant(
        of: _key('home-go-spinner'),
        matching: find.byType(CircularProgressIndicator),
      ),
    );
    expect(spinner.value, isNotNull);
    await frames(tester, 15);
    expect(session.isOnline, isTrue);
    expect(tester.widget<Text>(_key('home-go-status')).data, 'ON');
    expect(alerts, contains(_onSound));

    await open(tester);
    alerts.clear();
    _tapGo(tester);
    await tester.pump();
    await tester.pump();
    expect(alerts, containsAllInOrder(<String>[_thump, _offSound]));
    await frames(tester, 10);
    expect(panel(tester).panelPosition, closeTo(0, 0.01));
    expect(tester.widget<Text>(_key('home-go-word')).data, 'Go');
    await close(tester);
  });
}
