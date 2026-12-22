import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';
import 'package:movera/presentation/driver/signup/signup_documents_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'job33_drawings.dart';
import 'job33_story.dart';

/// Job 33, MOCKUP ONLY (pictures for the owner, nothing is wired): the
/// virtual session, two screens, in the frame of the sign-up pages.
/// `JOB33_SHOTS=<dir> JOB33_FONTS=<dir> flutter test <this file>`.
final String? _shots = Platform.environment['JOB33_SHOTS'];

/// Where the finger is, in the films only.
final _finger = ValueNotifier<Offset?>(null);

/// The scan, ONE screen from beginning to end. [turned] is 0 to 4: how much
/// of the four directions is done (1.5 = the first, and half of the second).
/// In the app the order is random each time.
class _Scan extends StatelessWidget {
  const _Scan(this.turned, {this.beat = 0});
  final double turned;

  /// The arrow's gentle movement, 0 to 1 and round again.
  final double beat;

  static const _aloud = ['right', 'left', 'up', 'down'];

  @override
  Widget build(BuildContext context) {
    final done = turned >= 4;
    return SignupScaffold(
      onBack: () {},
      button: blackButton('Next', done ? () {} : null),
      children: [
        Text(
          done ? 'All done' : 'Turn your head slowly',
          textAlign: TextAlign.center,
          style: thin(26, weight: FontWeight.w400),
        ),
        const SizedBox(height: 6),
        Text(
          done ? 'Tap Next.' : 'Follow the arrow until the ring is green.',
          textAlign: TextAlign.center,
          style: thin(15.5, color: AccountStyle.muted),
        ),
        const SizedBox(height: 86),
        Center(
          // The direction is shown, not written; a screen reader says it.
          child: Semantics(
            liveRegion: true,
            label: done
                ? 'The ring is green'
                : 'Turn your head ${_aloud[turned.floor()]}',
            child: CustomPaint(
              size: const Size.square(310),
              painter: _ScanPainter(turned, beat),
            ),
          ),
        ),
      ],
    );
  }
}

/// The round camera area (a plain grey head, no face) and the ring of very
/// small lines (the approved idea of 2026-11-24, in the app's colours).
class _ScanPainter extends CustomPainter {
  _ScanPainter(this.turned, this.beat);
  final double turned;
  final double beat;

  static const _lines = 96;

  /// Where each direction sits on the ring, in quarter turns from the top.
  static const _centres = [1.0, 3.0, 0.0, 2.0];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    const camera = 126.0;
    final circle = Rect.fromCircle(center: centre, radius: camera);
    canvas
      ..save()
      ..clipPath(Path()..addOval(circle))
      ..drawOval(circle, Paint()..color = AccountStyle.field);
    // The head goes where it is asked to turn, and comes back.
    var head = Offset.zero;
    if (turned < 4) {
      final way = const [
        Offset(22, 0),
        Offset(-22, 0),
        Offset(0, -16),
        Offset(0, 14),
      ][turned.floor()];
      head = way * math.sin(math.pi * (turned % 1));
    }
    Paint grey(int color) => Paint()..color = Color(color);
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: centre + const Offset(0, 144),
          width: 216,
          height: 152,
        ),
        grey(0xFFDCE1DE),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: centre + head * 0.4 + const Offset(0, 60),
            width: 42,
            height: 54,
          ),
          const Radius.circular(18),
        ),
        grey(0xFFC2CAC6),
      )
      ..drawOval(
        Rect.fromCenter(
          center: centre + head + const Offset(0, -12),
          width: 98,
          height: 130,
        ),
        grey(0xFFCDD3D0),
      )
      ..restore();
    for (var i = 0; i < _lines; i++) {
      final at = i / _lines * 4; // quarter turns from the top
      var green = false;
      for (var d = 0; d < 4; d++) {
        var away = (at - _centres[d]).abs();
        away = math.min(away, 4 - away);
        // A quarter fills from its middle to both sides.
        final filled = (turned - d).clamp(0.0, 1.0) * 0.5;
        if (filled > 0 && away <= filled + 0.001) green = true;
      }
      // The side he is asked to turn to: its lines are a little stronger.
      var asked = false;
      if (turned < 4) {
        var away = (at - _centres[turned.floor()]).abs();
        away = math.min(away, 4 - away);
        asked = away <= 0.501;
      }
      final angle = at * math.pi / 2;
      final way = Offset(math.sin(angle), -math.cos(angle));
      canvas.drawLine(
        centre + way * 136,
        centre + way * (green ? 151 : (asked ? 148 : 146)),
        Paint()
          ..color = green
              ? AccountStyle.green
              : asked
              ? AccountStyle.ink
              : const Color(0xFFBFC7C3)
          ..strokeWidth = green ? 2 : (asked ? 1.8 : 1.4)
          ..strokeCap = StrokeCap.round,
      );
    }
    if (turned >= 4) return;
    // One thin arrow just outside the ring, gently moving.
    final angle = _centres[turned.floor()] * math.pi / 2;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(angle)
      ..translate(0, -3 * math.sin(beat * 2 * math.pi))
      ..drawPath(
        Path()
          ..moveTo(0, -159)
          ..lineTo(0, -179)
          ..moveTo(-7, -172)
          ..lineTo(0, -179)
          ..lineTo(7, -172),
        Paint()
          ..color = AccountStyle.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(covariant _ScanPainter old) =>
      old.turned != turned || old.beat != beat;
}

const _profile = {
  'driverId': 'drv_1',
  'accountStatus': 'on_hold',
  'onlineStatus': 'offline',
  'firstName': 'Eva',
  'accountType': 'individual',
  'country': 'SE',
  'zoneIds': ['Z001'],
  'categoryIds': <String>[],
  'documents': [
    {'documentId': 'doc_t', 'type': 'terms', 'status': 'approved'},
    {'documentId': 'doc_p', 'type': 'profile_photo', 'status': 'in_review'},
  ],
  'requiredDocuments': [
    'terms',
    'info_session',
    'driving_license',
    'profile_photo',
    'taxi_driver_license',
  ],
  'requiredFleetDocuments': <String>[],
  'version': 2,
};

DriverAccountSession _account() => DriverAccountSession(
  repository: DriverAccountRepository(
    ApiClient(
      client: MockClient((request) async {
        final body = switch (request.url.path) {
          DriverAccountRepository.profilePath => _profile,
          DriverAccountRepository.vehiclesPath => {'items': <Object>[]},
          DriverAccountRepository.documentsPath => {'items': <Object>[]},
          _ => null,
        };
        return http.Response(
          jsonEncode(body ?? {'code': 'not_found', 'message': 'x'}),
          body == null ? 404 : 200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  ),
);

void main() {
  setUpAll(() async {
    if (_shots != null) await _loadFonts();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final key = GlobalKey();
  Future<void> show(
    WidgetTester tester,
    Widget page, {
    bool still = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        // The phone draws the app's tick with its own font; so do these.
        theme: ThemeData(fontFamilyFallback: const ['Tick']),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: RepaintBoundary(
            key: key,
            child: Stack(
              children: [
                child!,
                ValueListenableBuilder(
                  valueListenable: _finger,
                  builder: (context, at, _) => at == null
                      ? const SizedBox()
                      : Positioned(
                          left: at.dx - 22,
                          top: at.dy - 22,
                          child: IgnorePointer(
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0x4012201C),
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        home: page,
      ),
    );
  }

  Future<void> save(WidgetTester tester, String name, {double x = 3}) async {
    expect(tester.takeException(), isNull);
    if (_shots == null) return;
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: x);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> shot(WidgetTester tester, String name, Widget page) async {
    await show(tester, page);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await save(tester, name);
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('existing: the sign-up page Documents', (t) async {
    final flow = SignupFlow(
      account: _account(),
      phone: '+46 70 000 00 00',
      onHome: (_) {},
      settingsLoader: (country) async => const OnboardingSettings(
        country: 'SE',
        driverDocuments: ['driving_license', 'taxi_driver_license'],
      ),
    )..data.country = 'SE';
    await shot(t, '0-existing-signup-page', SignupDocumentsScreen(flow: flow));
  });

  testWidgets('scan', (t) async {
    await shot(t, '2d-scan-two-sides-green', const _Scan(2));
    await shot(t, '2a-scan-beginning', const _Scan(0));
    await shot(t, '2b-scan-after-right', const _Scan(1));
    await shot(t, '2c-scan-all-green', const _Scan(4));
  });

  testWidgets('done', (t) async {
    await shot(t, '3a-done', const DoneScreen());
    await shot(t, '3b-done-support-checks', const DoneScreen(toSupport: true));
    await shot(
      t,
      '4-back-in-the-list',
      LiveDocumentsScreen(account: _account()),
    );
  });

  testWidgets('the five pictures alone, 35:38', (t) async {
    for (var i = 0; i < 5; i++) {
      t.view.physicalSize = const Size(350, 380) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(RepaintBoundary(key: key, child: StoryDrawing(i)));
      await save(t, 'pictures/${i + 1}');
    }
  });

  String title(WidgetTester t) =>
      t.widgetList<Text>(find.byKey(const ValueKey('story-title'))).last.data!;
  Finder picture() => find.byKey(const ValueKey('story-picture'));

  testWidgets('start: the story steps', (t) async {
    await show(t, const StartScreen());
    for (var i = 0; i < storyPages.length; i++) {
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 2100));
      expect(title(t), storyPages[i].title);
      expect(find.text('Start'), findsOneWidget);
      await save(t, '1${'abcde'[i]}-start-step-${i + 1}');
      await t.tapAt(t.getCenter(picture()) + const Offset(100, 0));
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('start: plays by itself, stops at the last, taps, swipe and '
      'hold work', (t) async {
    await show(t, const StartScreen());
    final first = storyPages.first.title, second = storyPages[1].title;
    Future<void> wait(int ms) async {
      for (var i = 0; i < ms; i += 100) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await wait(4800);
    expect(title(t), first);
    await wait(500);
    expect(title(t), second);
    await t.tapAt(t.getCenter(picture()) - const Offset(100, 0));
    await wait(300);
    expect(title(t), first);
    await t.fling(picture(), const Offset(-200, 0), 900);
    await wait(300);
    expect(title(t), second);
    final hold = await t.startGesture(t.getCenter(picture()));
    await wait(9000);
    expect(title(t), second, reason: 'a finger pauses it');
    await hold.up();
    await wait(5000 * storyPages.length);
    expect(title(t), storyPages.last.title);
    await wait(8000);
    expect(title(t), storyPages.last.title, reason: 'it does not start over');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('start: reduced motion, no playing; taps work', (t) async {
    await show(t, const StartScreen(), still: true);
    for (var i = 0; i < 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(title(t), storyPages.first.title);
    await t.tapAt(t.getCenter(picture()) + const Offset(100, 0));
    await t.pump(const Duration(milliseconds: 400));
    expect(title(t), storyPages[1].title);
    await t.pumpWidget(const SizedBox());
  });

  Future<void> Function(double seconds) camera(WidgetTester t, String folder) {
    var frame = 0;
    return (seconds) async {
      for (var i = 0; i < (seconds * 12).round(); i++) {
        await t.pump(const Duration(microseconds: 83333));
        await save(t, '$folder/${'${frame++}'.padLeft(4, '0')}', x: 1.5);
      }
    };
  }

  /// A finger one can see, then the real tap.
  Future<void> tap(
    WidgetTester t,
    Future<void> Function(double) film,
    Offset at,
  ) async {
    _finger.value = at;
    await film(0.25);
    await t.tapAt(at);
    await film(0.15);
    _finger.value = null;
  }

  Future<void> scan(WidgetTester t, Future<void> Function(double) film) async {
    var n = 0;
    Future<void> frame(double turned) async {
      await show(t, _Scan(turned, beat: n++ / 14));
      await film(1 / 12);
    }

    for (var i = 0; i < 14; i++) {
      await frame(0);
    }
    for (var d = 0; d < 4; d++) {
      for (var i = 1; i <= 18; i++) {
        await frame(d + i / 18);
      }
      for (var i = 0; i < 8 && d < 3; i++) {
        await frame(d + 1);
      }
    }
    await film(0.9);
  }

  testWidgets('film of the scan', (t) async {
    if (_shots == null) return;
    await scan(t, camera(t, 'film-scan'));
    await t.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 8)));

  testWidgets('film of the story', (t) async {
    if (_shots == null) return;
    await show(t, const StartScreen());
    final film = camera(t, 'film-story');
    final right = t.getCenter(picture()) + const Offset(110, 0);
    final left = t.getCenter(picture()) - const Offset(110, 0);
    await film(6.5); // 1 plays to its end, 2 begins
    await tap(t, film, right); // forward: 3
    await film(1.6);
    await tap(t, film, left); // back: 2 plays, then 3 and 4 by themselves
    await film(16.5);
    await t.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 15)));

  testWidgets('film of the whole flow', (t) async {
    if (_shots == null) return;
    final film = camera(t, 'film-all');
    final button = const Offset(195, 844 - 34 - 16 - 27);
    await show(t, const StartScreen());
    await film(5.6);
    for (var i = 0; i < 2; i++) {
      await tap(t, film, t.getCenter(picture()) + const Offset(110, 0));
      await film(2);
    }
    await tap(t, film, t.getCenter(find.text('Start')));
    await scan(t, film);
    await tap(t, film, button);
    await show(t, const DoneScreen());
    await film(3.5);
    await tap(t, film, button);
    final list = LiveDocumentsScreen(account: _account());
    await show(t, list);
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
    await film(2.5);
    await t.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 15)));
}

Future<void> _loadFonts() async {
  Future<void> load(String family, Iterable<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  final fonts =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  await load('Urbanist', [
    for (final f in Directory('assets/fonts/urbanist').listSync())
      if (f.path.endsWith('.ttf')) f.path,
    // Light and Regular of the same font: NOT in the app today.
    for (final weight in ['300', '400'])
      '${Platform.environment['JOB33_FONTS']}/Urbanist-$weight.ttf',
  ]);
  await load('Tick', ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf']);
  await load('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
  await load('Roboto', ['$fonts/Roboto-Regular.ttf', '$fonts/Roboto-Bold.ttf']);
}
