import 'dart:async';

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/identity/device_face_camera.dart';
import 'package:movera/core/identity/face_camera.dart';

/// Job 33: the phone's camera behind [FaceCamera], against a stand-in of the
/// camera package and of the app's own face channel.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(DeviceFaceCamera.channelName);
  late _Phone phone;
  late List<MethodCall> calls;
  Future<Object?> Function(MethodCall call)? answer;

  setUp(() {
    phone = _Phone();
    CameraPlatform.instance = phone;
    calls = [];
    answer = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return answer?.call(call) ??
          Future.value(
            call.method == 'look'
                ? [1, 12.5, -3.0]
                : Uint8List.fromList([0xFF, 0xD8, 1]),
          );
    });
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('opens the front camera, without the microphone', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final camera = DeviceFaceCamera();
    await camera.open();
    expect(phone.opened?.lensDirection, CameraLensDirection.front);
    expect(phone.settings?.enableAudio, isFalse);
    expect(phone.format, ImageFormatGroup.nv21);
    await camera.close();
    expect(phone.disposed, 1);
  });

  test('iPhone: asks for the picture the face part can read', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final camera = DeviceFaceCamera();
    await camera.open();
    expect(phone.format, ImageFormatGroup.bgra8888);
    await camera.close();
  });

  test('a picture is looked at on the phone and gives one reading', () async {
    final camera = DeviceFaceCamera();
    await camera.open();
    final seen = <FaceReading>[];
    camera.readings.listen(seen.add);
    phone.show(7);
    await settle();
    expect(calls.single.method, 'look');
    final sent = calls.single.arguments as Map;
    expect(sent['bytes'], [7, 7, 7]);
    expect([sent['width'], sent['height'], sent['rowBytes']], [640, 480, 640]);
    expect(sent['sensor'], 270);
    expect(seen.single.faces, 1);
    expect(seen.single.yaw, 12.5);
    expect(seen.single.pitch, -3);
    await camera.close();
  });

  test('while one is looked at, newer pictures are let go', () async {
    final slow = Completer<Object?>();
    answer = (_) => slow.future;
    final camera = DeviceFaceCamera();
    await camera.open();
    phone
      ..show(1)
      ..show(2)
      ..show(3);
    await settle();
    expect(calls, hasLength(1));
    slow.complete([0, 0.0, 0.0]);
    answer = null;
    await settle();
    phone.show(4);
    await settle();
    expect(calls, hasLength(2));
    await camera.close();
  });

  test('the photo is the picture of the reading, never a file', () async {
    final camera = DeviceFaceCamera();
    await camera.open();
    final photos = <Future<Uint8List>>[];
    camera.readings.listen((_) => photos.add(camera.photo(maxBytes: 204800)));
    phone.show(5);
    await settle();
    expect(await photos.single, [0xFF, 0xD8, 1]);
    expect(calls.last.method, 'jpeg');
    expect((calls.last.arguments as Map)['bytes'], [5, 5, 5]);
    expect((calls.last.arguments as Map)['maxBytes'], 204800);
    expect(phone.filesWritten, 0);
    await camera.close();
  });

  test('closed: no reading comes and no picture is left', () async {
    final slow = Completer<Object?>();
    answer = (_) => slow.future;
    final camera = DeviceFaceCamera();
    await camera.open();
    final seen = <FaceReading>[];
    camera.readings.listen(seen.add);
    phone.show(1);
    await settle();
    await camera.close();
    await camera.close();
    slow.complete([1, 0.0, 0.0]);
    await settle();
    expect(seen, isEmpty);
    expect(phone.streams, isFalse);
    expect(phone.disposed, 1);
    await expectLater(camera.photo(maxBytes: 1), throwsStateError);
  });

  for (final code in [
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
  ]) {
    test('$code: refused', () async {
      phone.failure = CameraException(code, 'no');
      await expectLater(
        DeviceFaceCamera().open(),
        throwsA(
          isA<FaceCameraException>().having(
            (e) => e.problem,
            'problem',
            FaceCameraProblem.refused,
          ),
        ),
      );
    });
  }

  test('no front camera, or a broken one: missing', () async {
    final missing = throwsA(
      isA<FaceCameraException>().having(
        (e) => e.problem,
        'problem',
        FaceCameraProblem.missing,
      ),
    );
    phone.lenses = [CameraLensDirection.back];
    await expectLater(DeviceFaceCamera().open(), missing);
    phone
      ..lenses = [CameraLensDirection.front]
      ..failure = CameraException('CameraUnavailable', 'taken');
    await expectLater(DeviceFaceCamera().open(), missing);
  });

  test('a face part that fails is told to the scan', () async {
    answer = (_) => throw PlatformException(code: 'face');
    final camera = DeviceFaceCamera();
    await camera.open();
    final errors = <Object>[];
    camera.readings.listen((_) {}, onError: errors.add);
    phone.show(1);
    await settle();
    expect(errors, hasLength(1));
    await camera.close();
  });

  test('another app takes the camera: told to the scan', () async {
    final camera = DeviceFaceCamera();
    await camera.open();
    final errors = <Object>[];
    camera.readings.listen((_) {}, onError: errors.add);
    phone.takenAway();
    await settle();
    expect(errors, hasLength(1));
    await camera.close();
  });

  testWidgets('the live picture fills the round cut', (tester) async {
    final camera = DeviceFaceCamera();
    await tester.runAsync(camera.open);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 252,
            child: Builder(builder: camera.preview),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('phone-preview')), findsOneWidget);
    final box = tester.renderObject<RenderBox>(find.byType(FittedBox));
    expect(box.size, const Size(252, 252));
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(camera.close);
  });
}

class _Phone extends CameraPlatform {
  List<CameraLensDirection> lenses = [
    CameraLensDirection.back,
    CameraLensDirection.front,
  ];
  CameraException? failure;
  CameraDescription? opened;
  MediaSettings? settings;
  ImageFormatGroup? format;
  int disposed = 0;
  int filesWritten = 0;
  final _frames = StreamController<CameraImageData>.broadcast();
  final _broken = StreamController<CameraErrorEvent>.broadcast();
  final _ready = StreamController<CameraInitializedEvent>.broadcast();

  bool get streams => _frames.hasListener;
  void takenAway() => _broken.add(const CameraErrorEvent(1, 'taken'));

  void show(int value) => _frames.add(
    CameraImageData(
      format: const CameraImageFormat(ImageFormatGroup.nv21, raw: 17),
      width: 640,
      height: 480,
      planes: [
        CameraImagePlane(
          bytes: Uint8List.fromList([value, value, value]),
          bytesPerRow: 640,
        ),
      ],
    ),
  );

  @override
  Future<List<CameraDescription>> availableCameras() async => [
    for (final lens in lenses)
      CameraDescription(
        name: lens.name,
        lensDirection: lens,
        sensorOrientation: 270,
      ),
  ];

  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings mediaSettings,
  ) async {
    if (failure != null) throw failure!;
    opened = cameraDescription;
    settings = mediaSettings;
    return 1;
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      _ready.stream;

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {
    format = imageFormatGroup;
    _ready.add(
      const CameraInitializedEvent(
        1,
        1280,
        720,
        ExposureMode.auto,
        false,
        FocusMode.auto,
        false,
      ),
    );
  }

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) => _broken.stream;

  @override
  bool supportsImageStreaming() => true;

  @override
  Stream<CameraImageData> onStreamedFrameAvailable(
    int cameraId, {
    CameraImageStreamOptions? options,
  }) => _frames.stream;

  @override
  Future<XFile> takePicture(int cameraId) async {
    filesWritten++;
    return XFile('picture.jpg');
  }

  @override
  Widget buildPreview(int cameraId) =>
      const ColoredBox(key: ValueKey('phone-preview'), color: Colors.grey);

  @override
  Future<void> dispose(int cameraId) async => disposed++;
}
