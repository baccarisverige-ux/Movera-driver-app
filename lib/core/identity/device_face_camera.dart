import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:movera/core/identity/face_camera.dart';

/// The phone's front camera (job 33): the `camera` package shows and streams
/// it, the app's own native part finds the face in each picture, on the
/// phone: Apple Vision (`AppDelegate.swift`), ML Kit (`FaceLook.kt`).
///
/// Only the newest looked-at picture is kept, in memory. The package's own
/// `takePicture` writes a file, so it is never used.
class DeviceFaceCamera implements FaceCamera {
  DeviceFaceCamera({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'se.movera.driver/face';

  static const _refused = {
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
  };

  final MethodChannel _channel;
  final _readings = StreamController<FaceReading>.broadcast(sync: true);
  CameraController? _controller;
  Map<String, Object?>? _picture;
  bool _looking = false;
  bool _closed = false;

  @override
  Stream<FaceReading> get readings => _readings.stream;

  @override
  Future<void> open() async {
    try {
      final front = (await availableCameras())
          .where((lens) => lens.lensDirection == CameraLensDirection.front)
          .firstOrNull;
      if (front == null || _closed) {
        throw const FaceCameraException(FaceCameraProblem.missing);
      }
      final controller = _controller = CameraController(
        front,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (_closed) return;
      controller.addListener(_watch);
      await controller.startImageStream(
        (image) => unawaited(_look(image, front.sensorOrientation)),
      );
    } on FaceCameraException {
      rethrow;
    } catch (error) {
      await close();
      throw FaceCameraException(
        error is CameraException && _refused.contains(error.code)
            ? FaceCameraProblem.refused
            : FaceCameraProblem.missing,
      );
    }
  }

  /// Another app took the camera, or it broke.
  void _watch() {
    if (!_closed && (_controller?.value.hasError ?? false)) {
      _readings.addError(const FaceCameraException(FaceCameraProblem.missing));
    }
  }

  Future<void> _look(CameraImage image, int sensor) async {
    if (_looking || _closed) return;
    _looking = true;
    final plane = image.planes.first;
    final picture = <String, Object?>{
      'bytes': plane.bytes,
      'width': image.width,
      'height': image.height,
      'rowBytes': plane.bytesPerRow,
      'sensor': sensor,
    };
    try {
      final seen = await _channel.invokeListMethod<num>('look', picture);
      if (_closed || seen == null || seen.length < 3) return;
      _picture = picture;
      _readings.add(
        FaceReading(
          faces: seen[0].toInt(),
          yaw: seen[1].toDouble(),
          pitch: seen[2].toDouble(),
        ),
      );
    } catch (_) {
      if (!_closed) {
        _readings.addError(
          const FaceCameraException(FaceCameraProblem.missing),
        );
      }
    } finally {
      _looking = false;
    }
  }

  @override
  Widget preview(BuildContext context) {
    final controller = _controller;
    final size = controller?.value.previewSize;
    if (_closed || controller == null || size == null) {
      return const SizedBox.shrink();
    }
    final upright = MediaQuery.orientationOf(context) == Orientation.portrait;
    return ClipRect(
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: upright ? size.height : size.width,
            height: upright ? size.width : size.height,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  @override
  Future<Uint8List> photo({required int maxBytes}) async {
    final picture = _picture;
    if (_closed || picture == null) throw StateError('no picture');
    final jpeg = await _channel.invokeMethod<Uint8List>('jpeg', {
      ...picture,
      'maxBytes': maxBytes,
    });
    if (jpeg == null || jpeg.isEmpty) throw StateError('no picture');
    return jpeg;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _picture = null;
    final controller = _controller;
    _controller = null;
    controller?.removeListener(_watch);
    unawaited(_readings.close());
    try {
      if (controller?.value.isStreamingImages ?? false) {
        await controller?.stopImageStream();
      }
      await controller?.dispose();
    } catch (_) {
      // It was never opened, or the phone took it already.
    }
  }
}
