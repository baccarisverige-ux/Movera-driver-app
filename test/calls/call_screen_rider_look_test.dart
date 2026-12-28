// Owner 2026-12-25 ("Why this screen not like rider"): the driver's call page
// in the look of the rider app's: white, the very light blue only behind the
// phone's bar, dark clock, light round buttons that are black when on. Every
// state, on the real page. Pictures: --dart-define=RIDE_SHOTS=/a/folder.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/calls/call_engine.dart';
import 'package:movera/core/calls/trip_call_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/presentation/common/chat/call_screen.dart';

import '../g9/chat_sound_ring_test.dart' show FakeTones;
import '../ride_sheet/ride_sheet_harness.dart' show byKey, rideShots, shoot;
import '../widget/home_top_harness.dart' show endTop, pumpTop, topFrames;
import 'in_app_call_test.dart' show FakeApi, FakeEngine;

const _ink = Color(0xFF1B1C20);
const _light = Color(0xFFF1F2F7);
const _off = Color(0xFFE9ECF2);
const _red = Color(0xFFE8493F);

class _Call {
  _Call.out() : engine = FakeEngine() {
    session = TripCallSession.outgoing(
      api: api,
      engine: engine,
      tripId: 't1',
      side: 'driver',
    );
  }
  _Call.incoming() : engine = FakeEngine() {
    session = TripCallSession.incoming(
      api: api,
      engine: engine,
      call: const IncomingCall(callId: 'cll_1', tripId: 't1', from: 'rider'),
      side: 'driver',
      ice: const [],
    );
  }

  final FakeEngine engine;
  final api = FakeApi();
  late final TripCallSession session;

  Future<void> connect(WidgetTester tester) async {
    await tester.runAsync(session.start);
    session.receive('call_answered', {'callId': 'cll_1'});
    await tester.pump(const Duration(milliseconds: 50));
    engine.onMedia?.call(CallMediaState.connected);
    await tester.pump(const Duration(milliseconds: 50));
  }
}

final _states = <String, Future<_Call> Function(WidgetTester)>{
  'calling': (tester) async {
    final call = _Call.out();
    await tester.runAsync(call.session.start);
    return call;
  },
  'incoming': (tester) async => _Call.incoming(),
  'connecting': (tester) async {
    final call = _Call.out();
    await tester.runAsync(call.session.start);
    call.session.receive('call_answered', {'callId': 'cll_1'});
    return call;
  },
  'connected': (tester) async => _Call.out(),
  'muted': (tester) async => _Call.out(),
  'speaker': (tester) async => _Call.out(),
  'ended': (tester) async {
    final call = _Call.out();
    await tester.runAsync(call.session.start);
    call.session.receive('call_ended', {'callId': 'cll_1', 'reason': 'hangup'});
    return call;
  },
  'failed': (tester) async {
    final call = _Call.out();
    call.api.startError = StateError('x');
    await tester.runAsync(call.session.start);
    return call;
  },
};

Future<void> _letters(WidgetTester tester) => tester.runAsync(() async {
  Future<void> load(String family, Iterable<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(file).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  await load('Inter', [
    for (final w in [400, 500, 600, 700]) 'assets/fonts/inter/Inter-$w.ttf',
  ]);
  final sdk = File(Platform.resolvedExecutable).path.split('/bin/cache').first;
  await load('MaterialIcons', [
    '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
});

/// The colours at the left edge, [ys] points from the top.
Future<List<Color>> _colorsAt(WidgetTester tester, List<double> ys) async =>
    (await tester.runAsync(() async {
      final shot = tester.renderObject<RenderRepaintBoundary>(byKey('shot'));
      final image = await shot.toImage();
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      return [
        for (final y in ys)
          () {
            final at = (y.toInt() * image.width + 4) * 4;
            return Color.fromARGB(
              bytes.getUint8(at + 3),
              bytes.getUint8(at),
              bytes.getUint8(at + 1),
              bytes.getUint8(at + 2),
            );
          }(),
      ];
    }))!;

Color? _button(WidgetTester tester, String key) => tester
    .widget<Material>(
      find.ancestor(of: byKey(key), matching: find.byType(Material)).first,
    )
    .color;

Color? _mark(WidgetTester tester, String key) => tester
    .widget<Icon>(find.descendant(of: byKey(key), matching: find.byType(Icon)))
    .color;

Color? _text(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!.color;

void main() {
  // No loudspeaker here: the ring of an incoming call is only noted.
  setUp(() => AppTones.debugCreate = FakeTones.new);
  tearDown(() => AppTones.debugCreate = null);

  Future<_Call> open(
    WidgetTester tester,
    String state, {
    String language = 'en',
    Size size = const Size(402, 874),
    double top = 59,
    double text = 1,
  }) async {
    if (rideShots.isNotEmpty) await _letters(tester);
    final call = await _states[state]!(tester);
    await pumpTop(
      tester,
      home: TripCallScreen(session: call.session, name: 'Anna'),
      size: size,
      top: top,
      bottom: top == 0 ? 0 : 34,
      text: text,
      language: language,
    );
    if (const {'connected', 'muted', 'speaker'}.contains(state)) {
      await call.connect(tester);
      if (state == 'muted') await tester.tap(byKey('call-mute'));
      if (state == 'speaker') await tester.tap(byKey('call-speaker'));
    }
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await topFrames(tester, 2);
    return call;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    await endTop(tester);
  }

  for (final state in _states.keys) {
    testWidgets('$state: white, blue only at the very top, dark clock', (
      tester,
    ) async {
      await open(tester, state);
      expect(await _colorsAt(tester, [0, 20, 49, 116, 400, 870]), [
        for (var i = 0; i < 3; i++) const Color(0xFFF4F9FF),
        for (var i = 0; i < 3; i++) Colors.white,
      ]);
      final bar = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find
                .ancestor(
                  of: byKey('call-state'),
                  matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
                )
                .first,
          )
          .value;
      expect(bar.statusBarIconBrightness, Brightness.dark);
      expect(bar.statusBarBrightness, Brightness.light);
      expect(_text(tester, 'Anna'), _ink);
      expect(_mark(tester, 'call-close'), _ink);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    for (final (name, language, size, top, text) in [
      ('sv', 'sv', const Size(402, 874), 59.0, 1.0),
      ('fr', 'fr', const Size(402, 874), 59.0, 1.0),
      ('en', 'en', const Size(402, 874), 59.0, 1.0),
      ('landscape', 'fr', const Size(844, 390), 0.0, 1.0),
      ('320-large', 'fr', const Size(320, 568), 20.0, 2.0),
    ]) {
      testWidgets('$state, $name: nothing overflows', (tester) async {
        await open(
          tester,
          state,
          language: language,
          size: size,
          top: top,
          text: text,
        );
        expect(tester.takeException(), isNull);
        await shoot(tester, 'call/$name-$state');
        await close(tester);
      });
    }
  }

  testWidgets('buttons: light, black when on, red End; grey when over', (
    tester,
  ) async {
    await open(tester, 'connected');
    for (final key in ['call-mute', 'call-speaker']) {
      expect(_button(tester, key), _light, reason: key);
      expect(_mark(tester, key), _ink, reason: key);
      await tester.tap(byKey(key));
      await topFrames(tester, 2);
      expect(_button(tester, key), _ink, reason: key);
      expect(_mark(tester, key), Colors.white, reason: key);
    }
    expect(_button(tester, 'call-end'), _red);
    expect(_mark(tester, 'call-end'), Colors.white);
    await close(tester);

    await open(tester, 'failed');
    for (final key in ['call-mute', 'call-end', 'call-speaker']) {
      expect(_button(tester, key), _off, reason: key);
    }
    expect(_text(tester, tr.callFailed), const Color(0xFFD93A2F));
    await close(tester);
  });

  testWidgets('failed on the time limit: the hint, in grey', (tester) async {
    if (rideShots.isNotEmpty) await _letters(tester);
    final call = _Call.incoming();
    await pumpTop(
      tester,
      home: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => TripCallScreen(session: call.session, name: 'Anna'),
        ),
      ),
      size: const Size(402, 874),
      top: 59,
      bottom: 34,
      language: 'sv',
    );
    await tester.tap(byKey('call-answer'));
    await tester.pump();
    await tester.pump(TripCallSession.defaultConnectTimeout);
    await tester.pump();
    expect(byKey('call-failed-hint'), findsOneWidget);
    expect(_text(tester, tr.callConnectFailedHint), const Color(0xFF5C656C));
    await shoot(tester, 'call/sv-failed-hint');
    await close(tester);
  });
}
