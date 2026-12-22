import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/identity/face_camera.dart';

/// The stand-in for the phone's camera (job 33): a grey head, no face, and
/// the angles the test gives.
class StandInCamera implements FaceCamera {
  StandInCamera({this.problem, this.asking});

  final FaceCameraProblem? problem;

  /// The phone's question for the camera, while it is open.
  final Completer<void>? asking;
  final _readings = StreamController<FaceReading>.broadcast();
  bool opened = false;

  /// The first picture, when a test wants to see it.
  Uint8List? still;
  int closed = 0;
  int photos = 0;

  void see({double yaw = 0, double pitch = 0, int faces = 1}) =>
      _readings.add(FaceReading(yaw: yaw, pitch: pitch, faces: faces));

  @override
  Future<void> open() async {
    await asking?.future;
    if (problem != null) throw FaceCameraException(problem!);
    opened = true;
  }

  @override
  Stream<FaceReading> get readings => _readings.stream;

  @override
  Widget preview(BuildContext context) => const CustomPaint(
    key: ValueKey('stand-in-preview'),
    painter: StandInHead(),
    size: Size.infinite,
  );

  @override
  Future<Uint8List> photo({required int maxBytes}) async =>
      photos++ == 0 && still != null
      ? still!
      : Uint8List.fromList([0xFF, 0xD8, photos]);

  @override
  Future<void> close() async => closed++;
}

class StandInHead extends CustomPainter {
  const StandInHead();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 252)
      ..translate(126, 126);
    void oval(double y, double w, double h, int color) => canvas.drawOval(
      Rect.fromCenter(center: Offset(0, y), width: w, height: h),
      Paint()..color = Color(color),
    );
    oval(144, 216, 152, 0xFFDCE1DE);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, 60), width: 42, height: 54),
        const Radius.circular(18),
      ),
      Paint()..color = const Color(0xFFC2CAC6),
    );
    oval(-12, 98, 130, 0xFFCDD3D0);
  }

  @override
  bool shouldRepaint(StandInHead old) => false;
}

/// The two identity calls as movera-server's note describes them.
class IdentityServer {
  /// The next answer of each call: a body (201 / 200), or an [http.Response],
  /// or an error to throw. The last one stays.
  List<Object> starts = [session()];
  List<Object> finishes = [
    {'sessionId': 'idv_1', 'result': 'ready', 'triesLeft': 3},
  ];

  /// While set, the finish call waits for it.
  Completer<void>? judging;

  final sent = <http.BaseRequest>[];
  final bodies = <String>[];

  static Map<String, Object> session([
    List<String> steps = const ['right', 'left', 'up', 'down'],
  ]) => {
    'sessionId': 'idv_1',
    'provider': 'stand_in',
    'providerSessionId': 'p',
    'steps': steps,
    'expiresAt': '2026-12-22T10:01:00Z',
    'triesLeft': 3,
  };

  static http.Response refusal(int status, String code, [String? reason]) =>
      http.Response(
        jsonEncode({'code': code, 'reason': ?reason, 'message': 'x'}),
        status,
        headers: {'content-type': 'application/json'},
      );

  late final ApiClient api = ApiClient(
    client: MockClient((request) async {
      sent.add(request);
      bodies.add(latin1.decode(request.bodyBytes));
      final finish = request.url.path.endsWith('/finish');
      if (finish) await judging?.future;
      final list = finish ? finishes : starts;
      final answer = list.length > 1 ? list.removeAt(0) : list.single;
      if (answer is http.Response) return answer;
      if (answer is! Map) throw answer;
      return http.Response(
        jsonEncode(answer),
        finish ? 200 : 201,
        headers: {'content-type': 'application/json'},
      );
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );
}

Future<void> frames(WidgetTester tester, [int ms = 400]) async {
  for (var i = 0; i < ms; i += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A straight look, then every turn of [steps] in that order.
Future<void> turnHead(
  WidgetTester tester,
  StandInCamera camera,
  List<String> steps,
) async {
  for (var i = 0; i < 3; i++) {
    camera.see();
    await tester.pump(const Duration(milliseconds: 60));
  }
  await frames(tester, 100);
  for (final step in steps) {
    for (final part in const [0.5, 1.1]) {
      switch (step) {
        case 'right':
          camera.see(yaw: 25 * part);
        case 'left':
          camera.see(yaw: -25 * part);
        case 'up':
          camera.see(pitch: 14 * part);
        case 'down':
          camera.see(pitch: -14 * part);
      }
      await tester.pump(const Duration(milliseconds: 60));
    }
    await frames(tester, 100);
  }
}
