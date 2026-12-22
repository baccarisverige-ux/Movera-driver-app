import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/identity/app_proof.dart';
import 'package:movera/core/identity/face_camera.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/identity/identity_check_screen.dart';

import 'identity_stand_in.dart';

/// Job 33 (approved 2026-12-22): the real screens of the virtual session,
/// with a stand-in camera and a stand-in server. Pictures of them:
/// `IDENTITY_SHOTS=<dir> [IDENTITY_FONTS=<dir>] flutter test <this file>`.
final String? _shots = Platform.environment['IDENTITY_SHOTS'];

void main() {
  late IdentityServer server;
  late StandInCamera camera;
  var settingsOpened = 0;
  final boundary = GlobalKey();

  setUpAll(() async {
    await loadDeferredScreens();
    if (_shots != null) await _loadFonts();
  });
  setUp(() {
    // This phone has no proof of the app (app_proof_test.dart has them).
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AppProof.channel, (_) async => null);
    server = IdentityServer();
    camera = StandInCamera();
    settingsOpened = 0;
  });

  Future<void> open(
    WidgetTester tester, {
    bool still = false,
    Size size = const Size(390, 844),
    double text = 1,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            textScaler: TextScaler.linear(text),
          ),
          child: RepaintBoundary(key: boundary, child: child),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => IdentityCheckScreen(
                    api: server.api,
                    camera: () => camera,
                    openSettings: () async {
                      settingsOpened++;
                      return true;
                    },
                    support: () => const Scaffold(body: Text('SUPPORT')),
                  ),
                ),
              ),
              child: const Text('list'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('list'));
    await frames(tester, 600);
  }

  Future<void> start(WidgetTester tester) async {
    await tester.tap(find.text('Start'));
    await frames(tester);
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (_shots == null) return;
    final box =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  FilledButton next(WidgetTester tester) => tester.widget<FilledButton>(
    find.ancestor(of: find.text('Next'), matching: find.byType(FilledButton)),
  );
  Finder picture() => find.byKey(const ValueKey('identity-picture'));
  Finder trouble(String name) => find.byKey(ValueKey('identity-trouble-$name'));
  const titles = [
    'Verify your identity',
    'Get ready',
    'Turn your head',
    'We check it',
  ];

  group('the picture story', () {
    testWidgets('four pictures, 5 seconds each; tap, swipe and hold; it stays '
        'at the last; Start and Contact support always there', (tester) async {
      await open(tester);
      expect(find.text(titles[0]), findsOneWidget);
      final top = tester.getTopLeft(find.text(titles[0])).dy;
      await shot(tester, '1a-start');
      await frames(tester, 4000);
      expect(find.text(titles[1]), findsNothing);
      await frames(tester, 1000);
      expect(find.text(titles[1]), findsOneWidget);
      await tester.tapAt(tester.getCenter(picture()) - const Offset(100, 0));
      await frames(tester);
      expect(find.text(titles[0]), findsOneWidget);
      await tester.fling(picture(), const Offset(-200, 0), 900);
      await frames(tester);
      expect(find.text(titles[1]), findsOneWidget);
      await shot(tester, '1b-start');
      final hold = await tester.startGesture(tester.getCenter(picture()));
      await frames(tester, 9000);
      expect(find.text(titles[1]), findsOneWidget, reason: 'a finger pauses');
      await hold.up();
      for (var i = 2; i < 4; i++) {
        await tester.tapAt(tester.getCenter(picture()) + const Offset(100, 0));
        await frames(tester);
        expect(find.text(titles[i]), findsOneWidget);
        expect(find.text('Start'), findsOneWidget);
        expect(find.text('Contact support'), findsOneWidget);
        await shot(tester, '1${'abcd'[i]}-start');
      }
      await frames(tester, 9000);
      expect(find.text(titles[3]), findsOneWidget);
      expect(tester.getTopLeft(find.text(titles[3])).dy, top);
      expect(server.sent, isEmpty);
      expect(camera.opened, isFalse, reason: 'no camera before Start');
      await close(tester);
    });

    testWidgets('reduced motion: it does not play; taps work', (tester) async {
      await open(tester, still: true);
      await frames(tester, 9000);
      expect(find.text(titles[0]), findsOneWidget);
      await tester.tapAt(tester.getCenter(picture()) + const Offset(100, 0));
      await frames(tester);
      expect(find.text(titles[1]), findsOneWidget);
      await close(tester);
    });

    testWidgets('Contact support opens support', (tester) async {
      await open(tester);
      await tester.tap(find.text('Contact support'));
      await frames(tester, 600);
      expect(find.text('SUPPORT'), findsOneWidget);
      await close(tester);
    });
  });

  group('the scan', () {
    testWidgets('the server chooses the order; the arrow is spoken, not '
        'written; Next only when the ring is green; the answer after Next', (
      tester,
    ) async {
      final words = tester.ensureSemantics();
      const order = ['up', 'left', 'down', 'right'];
      server.starts = [IdentityServer.session(order)];
      await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        const StandInHead().paint(Canvas(recorder), const Size(252, 252));
        final image = await recorder.endRecording().toImage(252, 252);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        camera.still = png!.buffer.asUint8List();
      });
      await open(tester);
      await start(tester);
      expect(find.byKey(const ValueKey('stand-in-preview')), findsOneWidget);
      expect(find.text('Turn your head slowly'), findsOneWidget);
      expect(next(tester).onPressed, isNull);
      await turnHead(tester, camera, const []);
      expect(find.bySemanticsLabel('Turn your head up'), findsOneWidget);
      expect(find.text('Turn your head up'), findsNothing);
      await shot(tester, '2a-scan');
      // The wrong way does nothing.
      camera.see(yaw: 40);
      await frames(tester);
      expect(find.bySemanticsLabel('Turn your head up'), findsOneWidget);
      // Nor do two faces.
      camera.see(pitch: 30, faces: 2);
      await frames(tester);
      expect(find.bySemanticsLabel('Turn your head up'), findsOneWidget);
      camera.see(pitch: 20);
      await frames(tester);
      expect(find.bySemanticsLabel('Turn your head left'), findsOneWidget);
      await shot(tester, '2b-scan-one-side-green');
      expect(next(tester).onPressed, isNull);
      expect(server.sent, hasLength(1));
      for (final (yaw, pitch) in const [(-30.0, 0.0), (0.0, -20.0)]) {
        camera.see(yaw: yaw, pitch: pitch);
        await frames(tester);
      }
      camera.see(yaw: 14);
      await frames(tester);
      await shot(tester, '2c-scan-half-of-the-last');
      camera.see(yaw: 30);
      await frames(tester);
      expect(find.text('All done'), findsOneWidget);
      expect(find.text('Tap Next.'), findsOneWidget);
      expect(next(tester).onPressed, isNotNull);
      expect(camera.closed, greaterThan(0), reason: 'the camera stops');
      expect(find.byKey(const ValueKey('stand-in-preview')), findsNothing);
      final own = find.byKey(const ValueKey('identity-own-picture'));
      expect(own, findsOneWidget, reason: 'his own picture stays, still');
      await tester.runAsync(
        () =>
            precacheImage(tester.widget<Image>(own).image, tester.element(own)),
      );
      await tester.pump();
      await shot(tester, '2d-scan-all-green');

      // Nothing leaves the phone before Next.
      await frames(tester, 1000);
      expect(server.sent, hasLength(1));
      server.judging = Completer<void>();
      await tester.tap(find.text('Next'));
      await frames(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(server.sent, hasLength(2));
      expect(
        server.sent.last.url.path,
        '/api/v1/driver/identity/sessions/idv_1/finish',
      );
      final names = RegExp(
        ' name="?([a-z]+)"?;',
      ).allMatches(server.bodies.last).map((m) => m[1]).toList();
      expect(names, ['front', ...order]);
      expect(server.sent.last.headers['idempotency-key'], isNotNull);

      server.judging!.complete();
      await frames(tester);
      expect(find.text('Your virtual session is done'), findsOneWidget);
      await shot(tester, '3a-done');
      expect(
        PaintingBinding.instance.imageCache.containsKey(
          MemoryImage(camera.still!),
        ),
        isFalse,
        reason: 'his picture is gone from the memory too',
      );
      await tester.tap(find.text('Done'));
      await frames(tester, 600);
      expect(find.text('list'), findsOneWidget);
      words.dispose();
      await close(tester);
    });

    testWidgets('three tries did not confirm: "We will check it for you"', (
      tester,
    ) async {
      server.finishes = [
        {'sessionId': 'idv_1', 'result': 'sent_to_support', 'triesLeft': 0},
      ];
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
      await tester.tap(find.text('Next'));
      await frames(tester);
      expect(find.text('We will check it for you'), findsOneWidget);
      expect(find.text('Your virtual session is done'), findsNothing);
      await shot(tester, '3b-done-support-checks');
      await close(tester);
    });

    testWidgets('a phone held low: only a real turn counts', (tester) async {
      server.starts = [
        IdentityServer.session(['down', 'up']),
      ];
      await open(tester);
      await start(tester);
      for (var i = 0; i < 6; i++) {
        camera.see(pitch: -12);
        await frames(tester, 100);
      }
      expect(camera.photos, 1);
      await close(tester);
    });

    testWidgets('a failed try: once more, from a new check', (tester) async {
      server.finishes = [
        {'sessionId': 'idv_1', 'result': 'retry', 'triesLeft': 2},
      ];
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
      await tester.tap(find.text('Next'));
      await frames(tester);
      expect(trouble('retry'), findsOneWidget);
      await shot(tester, '4e-once-more');
      await tester.tap(find.text('Try again'));
      await frames(tester);
      expect(server.sent.last.url.path, '/api/v1/driver/identity/sessions');
      expect(next(tester).onPressed, isNull);
      await close(tester);
    });

    testWidgets('sent again too early: the same request with the same key, '
        'then the real answer', (tester) async {
      server.finishes = [
        IdentityServer.refusal(409, 'conflict', 'identity_session_used'),
        {'sessionId': 'idv_1', 'result': 'ready', 'triesLeft': 3},
      ];
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
      await tester.tap(find.text('Next'));
      await frames(tester, 2500);
      expect(find.text('Your virtual session is done'), findsOneWidget);
      final keys = {
        for (final r in server.sent.skip(1)) r.headers['idempotency-key'],
      };
      expect(server.sent, hasLength(3));
      expect(keys, hasLength(1));
      await close(tester);
    });
  });

  group('when it cannot go on', () {
    testWidgets('camera refused: the settings, try again, support', (
      tester,
    ) async {
      camera = StandInCamera(problem: FaceCameraProblem.refused);
      await open(tester);
      await start(tester);
      expect(trouble('camera'), findsOneWidget);
      expect(server.sent, isEmpty, reason: 'no try is used');
      await shot(tester, '4a-camera-refused');
      await tester.tap(find.text('Open Settings'));
      await frames(tester);
      expect(settingsOpened, 1);
      expect(find.text('Contact support'), findsOneWidget);
      camera = StandInCamera();
      await tester.tap(find.text('Try again'));
      await frames(tester);
      expect(find.byKey(const ValueKey('identity-scan')), findsOneWidget);
      await close(tester);
    });

    testWidgets('no front camera: support', (tester) async {
      camera = StandInCamera(problem: FaceCameraProblem.missing);
      await open(tester);
      await start(tester);
      expect(trouble('noCamera'), findsOneWidget);
      await shot(tester, '4b-no-camera');
      await tester.tap(find.text('Contact support'));
      await frames(tester, 600);
      expect(find.text('SUPPORT'), findsOneWidget);
      await close(tester);
    });

    testWidgets('no network at the start: try again starts a new check', (
      tester,
    ) async {
      server.starts = [http.ClientException('x'), IdentityServer.session()];
      await open(tester);
      await start(tester);
      expect(trouble('network'), findsOneWidget);
      expect(camera.closed, greaterThan(0));
      await shot(tester, '4c-no-network');
      await tester.tap(find.text('Try again'));
      await frames(tester);
      expect(find.byKey(const ValueKey('identity-scan')), findsOneWidget);
      await close(tester);
    });

    testWidgets('no network at the end: the same pictures go again with the '
        'same key', (tester) async {
      server.finishes = [
        http.ClientException('x'),
        {'sessionId': 'idv_1', 'result': 'ready', 'triesLeft': 3},
      ];
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
      await tester.tap(find.text('Next'));
      await frames(tester);
      expect(trouble('network'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await frames(tester);
      expect(find.text('Your virtual session is done'), findsOneWidget);
      expect(server.sent, hasLength(3));
      expect(
        server.sent[1].headers['idempotency-key'],
        server.sent[2].headers['idempotency-key'],
      );
      expect(camera.photos, 5);
      await close(tester);
    });

    testWidgets('60 seconds over', (tester) async {
      await open(tester);
      await start(tester);
      await frames(tester, 59000);
      expect(find.byKey(const ValueKey('identity-scan')), findsOneWidget);
      await frames(tester, 1500);
      expect(trouble('time'), findsOneWidget);
      expect(camera.closed, greaterThan(0));
      await shot(tester, '4d-time-over');
      await close(tester);
    });

    testWidgets('60 seconds over before Next: nothing is sent', (tester) async {
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
      expect(find.text('All done'), findsOneWidget);
      await frames(tester, 60000);
      expect(trouble('time'), findsOneWidget);
      expect(server.sent, hasLength(1));
      await close(tester);
    });

    testWidgets('Next in time: a slow answer is waited for', (tester) async {
      server.judging = Completer<void>();
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
      await frames(tester, 40000);
      await tester.tap(find.text('Next'));
      await frames(tester, 40000);
      expect(trouble('time'), findsNothing);
      server.judging!.complete();
      await frames(tester);
      expect(find.text('Your virtual session is done'), findsOneWidget);
      await close(tester);
    });

    testWidgets('back before Next: nothing is sent, a new scan has new '
        'pictures', (tester) async {
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
      await tester.tap(find.byKey(const ValueKey('signup-back')));
      await frames(tester, 1000);
      expect(find.byKey(const ValueKey('identity-story')), findsOneWidget);
      expect(server.sent, hasLength(1));
      await start(tester);
      expect(find.byKey(const ValueKey('identity-own-picture')), findsNothing);
      expect(next(tester).onPressed, isNull);
      await close(tester);
    });

    testWidgets('the app goes to the background: camera off, pictures gone', (
      tester,
    ) async {
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right']);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await frames(tester);
      expect(trouble('stopped'), findsOneWidget);
      expect(camera.closed, greaterThan(0));
      await tester.tap(find.text('Try again'));
      await frames(tester);
      expect(find.byKey(const ValueKey('identity-scan')), findsOneWidget);
      await close(tester);
    });

    testWidgets("the phone's question for the camera does not stop it", (
      tester,
    ) async {
      camera = StandInCamera(asking: Completer<void>());
      await open(tester);
      await start(tester);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await frames(tester, 70000);
      expect(server.sent, isEmpty, reason: 'the 60 seconds have not begun');
      camera.asking!.complete();
      await frames(tester);
      expect(server.sent, hasLength(1));
      expect(find.byKey(const ValueKey('identity-scan')), findsOneWidget);
      await close(tester);
    });

    testWidgets('back during the scan: the story, and a late answer changes '
        'nothing', (tester) async {
      server.judging = Completer<void>();
      await open(tester);
      await start(tester);
      await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
      await tester.tap(find.text('Next'));
      await frames(tester);
      await tester.tap(find.byKey(const ValueKey('signup-back')));
      await frames(tester);
      expect(find.byKey(const ValueKey('identity-story')), findsOneWidget);
      server.judging!.complete();
      await frames(tester);
      expect(find.byKey(const ValueKey('identity-story')), findsOneWidget);
      await close(tester);
    });

    for (final (reason, status, key) in const [
      ('identity_waiting_for_review', 409, 'identity-ready'),
      ('identity_sent_to_support', 409, 'identity-sentToSupport'),
      ('identity_too_many_checks', 429, 'identity-trouble-tooMany'),
      ('identity_check_off', 403, 'info-session'),
    ]) {
      testWidgets('the server says $reason', (tester) async {
        server.starts = [IdentityServer.refusal(status, 'x', reason)];
        await open(tester);
        await start(tester);
        expect(find.byKey(ValueKey(key)), findsOneWidget);
        await close(tester);
      });
    }

    testWidgets('already approved: back to the list', (tester) async {
      server.starts = [
        IdentityServer.refusal(409, 'conflict', 'identity_already_approved'),
      ];
      await open(tester);
      await start(tester);
      await frames(tester, 600);
      expect(find.text('list'), findsOneWidget);
      await close(tester);
    });
  });

  group('small phone, large text, every language', () {
    for (final language in const ['en', 'fr', 'sv']) {
      testWidgets(language, (tester) async {
        DriverAppTexts.language = language;
        addTearDown(() => DriverAppTexts.language = 'en');
        await open(tester, size: const Size(320, 568), text: 1.6);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(FilledButton));
        await frames(tester);
        await turnHead(tester, camera, ['right', 'left', 'up', 'down']);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byType(FilledButton));
        await frames(tester);
        expect(find.byKey(const ValueKey('identity-ready')), findsOneWidget);
        await close(tester);
      });
    }
  });
}

Future<void> _loadFonts() async {
  final loader = FontLoader('Urbanist');
  for (final dir in [
    'assets/fonts/urbanist',
    ?Platform.environment['IDENTITY_FONTS'],
  ]) {
    for (final file in Directory(dir).listSync()) {
      if (!file.path.endsWith('.ttf')) continue;
      final bytes = File(file.path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
  }
  await loader.load();
}
