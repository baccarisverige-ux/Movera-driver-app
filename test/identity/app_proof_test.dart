import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/identity/app_proof.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/identity/identity_check_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'identity_stand_in.dart';

/// Job 33, the proof that the app is real: movera-server
/// `docs/contract-notes/identity-check.md`. Apple and Google are stand-ins.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  /// The phone's calls, and its answers by method: a value, a Future, or an
  /// error to throw. The last one stays.
  late List<MethodCall> calls;
  late Map<String, List<Object>> answers;
  var keys = 0;

  final again = PlatformException(code: 'again');
  final badKey = PlatformException(code: 'key');
  final never = PlatformException(code: 'no');
  final pictures = [
    Uint8List.fromList([1, 2, 3]),
    Uint8List.fromList([4, 5]),
  ];

  setUpAll(loadDeferredScreens);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverLegal.instance = DriverLegal()..useAccount(driverId: 'd1');
    AppProof.instance = AppProof();
    calls = [];
    keys = 0;
    answers = {
      'token': ['google'],
      'firstProof': [
        Uint8List.fromList([251, 255]),
      ],
      'laterProof': [
        Uint8List.fromList([7]),
      ],
    };
    binding.defaultBinaryMessenger.setMockMethodCallHandler(AppProof.channel, (
      call,
    ) async {
      calls.add(call);
      final list = answers[call.method];
      if (list == null) return 'key${++keys}';
      final next = list.length > 1 ? list.removeAt(0) : list.single;
      final answer = next is Future<Object> ? await next : next;
      if (answer is Exception) throw answer;
      return answer;
    });
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      AppProof.channel,
      null,
    );
    DriverLegal.instance = DriverLegal();
  });

  Future<T> on<T>(TargetPlatform platform, Future<T> Function() work) async {
    debugDefaultTargetPlatformOverride = platform;
    try {
      return await work();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<ScanProof?> iphone([String session = 's']) =>
      on(TargetPlatform.iOS, () => AppProof.instance.make(session, pictures));
  Future<ScanProof?> android() =>
      on(TargetPlatform.android, () => AppProof.instance.make('s', pictures));
  Map<String, Object?> json(ScanProof? proof) =>
      (jsonDecode(proof!.text) as Map).cast();
  List<String> asked() => [
    for (final call in calls)
      [call.method, ?(call.arguments as Map?)?['keyId']].join(' '),
  ];

  group('the text', () {
    // The one example of movera-server's note; the server has a test of it too.
    const exampleSession =
        'idv_01KD2N6J00ABCDEFGHJKMNPQRS00112233445566778899aabbccddeeff';
    final examplePictures = [
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0xFF, 0xD9]),
      Uint8List.fromList([
        0xFF,
        0xD8,
        0xFF,
        0xE0,
        0xAA,
        0xBB,
        0xCC,
        0xFF,
        0xD9,
      ]),
    ];

    test('the 32 bytes: the example the server has too', () {
      const example =
          '993825314c909e4852ba79f9291603fdf938ca784894f562dfd265fa2beac991';
      String hex(Uint8List bytes) =>
          [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
      expect(hex(AppProof.bytesOf(exampleSession, examplePictures)), example);
      expect(
        hex(
          AppProof.bytesOf(exampleSession, examplePictures.reversed.toList()),
        ),
        isNot(example),
        reason: 'the order counts',
      );
    });

    test('Android: the nonce of the same example', () async {
      await on(
        TargetPlatform.android,
        () => AppProof.instance.make(exampleSession, examplePictures),
      );
      expect(
        (calls.single.arguments as Map)['nonce'],
        'mTglMUyQnkhSunn5KRYD_fk4ynhIlPVi39Jl-ivqyZE',
      );
    });

    test(
      'Android: the nonce is base64url without "=", 43 characters',
      () async {
        final proof = await android();
        expect(json(proof), {'platform': 'android', 'token': 'google'});
        final nonce = (calls.single.arguments as Map)['nonce'] as String;
        expect(nonce, matches(r'^[A-Za-z0-9_-]{43}$'));
        expect(base64Url.decode('$nonce='), AppProof.bytesOf('s', pictures));
      },
    );

    test('iPhone: first proof once, later proofs after "ready" or '
        '"retry"', () async {
      for (final result in ['ready', 'retry']) {
        SharedPreferences.setMockInitialValues({});
        calls.clear();
        keys = 0;
        final first = await iphone();
        expect(json(first), {
          'platform': 'ios',
          'keyId': 'key1',
          'attestation': '+/8=',
        });
        expect(
          (calls.last.arguments as Map)['hash'],
          AppProof.bytesOf('s', pictures),
        );
        await AppProof.instance.answered(first, result);
        expect(json(await iphone('t')), {
          'platform': 'ios',
          'keyId': 'key1',
          'assertion': 'Bw==',
        });
        expect(asked(), ['newKey', 'firstProof key1', 'laterProof key1']);
      }
    });
  });

  group("the iPhone's key", () {
    test('a first proof without "ready" or "retry": a new key', () async {
      await iphone(); // never answered
      final second = await iphone();
      await AppProof.instance.answered(second, 'sent_to_support');
      await iphone();
      expect(asked(), [
        'newKey',
        'firstProof key1',
        'newKey',
        'firstProof key2',
        'newKey',
        'firstProof key3',
      ]);
    });

    test('a known key: kept without an answer, new after "sent to '
        'support"', () async {
      await AppProof.instance.answered(await iphone(), 'ready');
      await iphone();
      await AppProof.instance.answered(await iphone(), 'sent_to_support');
      await iphone();
      expect(asked().skip(2), [
        'laterProof key1',
        'laterProof key1',
        'newKey',
        'firstProof key2',
      ]);
    });

    test('another driver on the phone: a new key', () async {
      await AppProof.instance.answered(await iphone(), 'ready');
      DriverLegal.instance.useAccount(driverId: 'd2');
      expect(json(await iphone())['keyId'], 'key2');
    });

    test('Apple does not take the key: a new one in the same scan, '
        'once', () async {
      await AppProof.instance.answered(await iphone(), 'ready');
      answers['laterProof'] = [badKey];
      expect(json(await iphone()), containsPair('keyId', 'key2'));
      answers['firstProof'] = [badKey];
      expect(await iphone(), isNull);
      expect(asked().skip(2), [
        'laterProof key1',
        'newKey',
        'firstProof key2',
        'newKey',
        'firstProof key3',
      ]);
    });

    test('Apple is silent: the same key next time', () async {
      answers['firstProof'] = [again, Uint8List(1)];
      await expectLater(iphone(), throwsA(isA<AppProofSilent>()));
      final proof = await iphone();
      await AppProof.instance.answered(proof, 'ready');
      answers['laterProof'] = [again, Uint8List(1)];
      await expectLater(iphone(), throwsA(isA<AppProofSilent>()));
      await iphone();
      expect(asked(), [
        'newKey',
        'firstProof key1',
        'firstProof key1',
        'laterProof key1',
        'laterProof key1',
      ]);
    });

    test('a late answer to an older scan changes nothing', () async {
      final old = await iphone();
      await iphone();
      await AppProof.instance.answered(old, 'ready');
      await iphone();
      expect(asked().last, 'firstProof key3');
    });

    test('what the phone remembers cannot be read: a new key', () async {
      SharedPreferences.setMockInitialValues({AppProof.storeKey: '{'});
      expect(json(await iphone())['keyId'], 'key1');
    });
  });

  test('a phone that cannot make a proof has none', () async {
    answers['token'] = [never];
    expect(await android(), isNull);
    answers['token'] = [Exception('x')];
    expect(await android(), isNull);
    answers['token'] = ['a' * AppProof.maxBytes];
    expect(await android(), isNull, reason: 'the server would refuse it all');
    answers['newKey'] = [never];
    expect(await iphone(), isNull);
    expect(
      await on(
        TargetPlatform.macOS,
        () => AppProof.instance.make('s', pictures),
      ),
      isNull,
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      AppProof.channel,
      null,
    );
    expect(await android(), isNull);
    expect(await iphone(), isNull);
  });

  group('the scan (Android)', () {
    late IdentityServer server;
    late StandInCamera camera;
    setUp(() {
      server = IdentityServer();
      camera = StandInCamera();
    });

    Finder trouble(String name) =>
        find.byKey(ValueKey('identity-trouble-$name'));
    const all = ['right', 'left', 'up', 'down'];

    Future<void> scan(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: IdentityCheckScreen(api: server.api, camera: () => camera),
        ),
      );
      await frames(tester);
      await tester.tap(find.text('Start'));
      await frames(tester);
      await turnHead(tester, camera, all);
      expect(find.text('All done'), findsOneWidget);
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.tap(find.text(text));
      await frames(tester);
    }

    Future<void> close(WidgetTester tester) async {
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 70));
    }

    String? field(String body) => RegExp(
      'name="attestation"\r\n(?:[^\r]+\r\n)*\r\n([^\r]*)\r\n',
    ).firstMatch(body)?[1];

    testWidgets('made when the ring is green, over the pictures as sent; '
        'nothing goes to Movera before Next', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: IdentityCheckScreen(api: server.api, camera: () => camera),
        ),
      );
      await frames(tester);
      await tap(tester, 'Start');
      await turnHead(tester, camera, all.sublist(0, 3));
      expect(calls, isEmpty);
      await turnHead(tester, camera, all.sublist(3));
      expect(calls, hasLength(1));
      expect(server.sent, hasLength(1));
      await tap(tester, 'Next');
      expect(calls, hasLength(1));
      expect(
        field(server.bodies.last),
        '{"platform":"android","token":"google"}',
      );
      final hash = AppProof.bytesOf('idv_1', [
        for (var i = 1; i <= 5; i++) Uint8List.fromList([0xFF, 0xD8, i]),
      ]);
      expect(
        base64Url.decode('${(calls.single.arguments as Map)['nonce']}='),
        hash,
      );
      expect(find.text('Your virtual session is done'), findsOneWidget);
      await close(tester);
    });

    testWidgets('back throws the proof away; a new scan makes a new one', (
      tester,
    ) async {
      answers['token'] = ['one', 'two'];
      await scan(tester);
      await tester.tap(find.byKey(const ValueKey('signup-back')));
      await frames(tester);
      expect(server.sent, hasLength(1));
      await tap(tester, 'Start');
      await turnHead(tester, camera, all);
      await tap(tester, 'Next');
      expect(calls, hasLength(2));
      expect(field(server.bodies.last), contains('two'));
      await close(tester);
    });

    testWidgets('the server had no answer, or no network: the same text goes '
        'again', (tester) async {
      answers['token'] = ['one', 'two'];
      server.finishes = [
        IdentityServer.refusal(503, 'CONFLICT', 'identity_no_answer'),
        http.ClientException('offline'),
        {'sessionId': 'idv_1', 'result': 'ready', 'triesLeft': 3},
      ];
      await scan(tester);
      await tap(tester, 'Next');
      expect(trouble('problem'), findsOneWidget);
      await tap(tester, 'Try again');
      await tap(tester, 'Try again');
      expect(find.text('Your virtual session is done'), findsOneWidget);
      expect(calls, hasLength(1));
      expect([
        for (final body in server.bodies.skip(1)) field(body),
      ], everyElement(contains('one')));
      expect({
        for (final r in server.sent.skip(1)) r.headers['idempotency-key'],
      }, hasLength(1));
      await close(tester);
    });

    testWidgets('Google is silent: nothing is sent and he tries again; the '
        'second time it goes without a proof', (tester) async {
      answers['token'] = [again];
      server.finishes = [
        {'sessionId': 'idv_1', 'result': 'sent_to_support', 'triesLeft': 3},
      ];
      await scan(tester);
      await frames(tester, 2000);
      expect(find.text('All done'), findsOneWidget);
      await tap(tester, 'Next');
      expect(trouble('problem'), findsOneWidget);
      expect(server.sent, hasLength(1));
      await tap(tester, 'Try again');
      await turnHead(tester, camera, all);
      await tap(tester, 'Next');
      expect(server.sent, hasLength(3));
      expect(field(server.bodies.last), isNull);
      expect(find.text('We will check it for you'), findsOneWidget);
      await close(tester);
    });

    testWidgets('no answer at all: he waits 10 seconds after Next', (
      tester,
    ) async {
      answers['token'] = [Completer<Object>().future];
      await scan(tester);
      await frames(tester, 12000);
      await tester.tap(find.text('Next'));
      await frames(tester, 9500);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await frames(tester, 1000);
      expect(trouble('problem'), findsOneWidget);
      expect(server.sent, hasLength(1));
      await close(tester);
    });

    testWidgets('never past second 55', (tester) async {
      answers['token'] = [Completer<Object>().future];
      await scan(tester);
      await frames(tester, 48000);
      await tester.tap(find.text('Next'));
      await frames(tester, 3000);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await frames(tester, 4500);
      expect(trouble('problem'), findsOneWidget);
      await close(tester);
    });

    testWidgets('after second 55 a proof that is there still goes', (
      tester,
    ) async {
      await scan(tester);
      await frames(tester, 56000);
      await tap(tester, 'Next');
      expect(field(server.bodies.last), contains('google'));
      await close(tester);
    });

    testWidgets('a phone that cannot: it goes without, at once', (
      tester,
    ) async {
      answers['token'] = [never];
      await scan(tester);
      await tap(tester, 'Next');
      expect(server.sent, hasLength(2));
      expect(field(server.bodies.last), isNull);
      await close(tester);
    });
  });
}
