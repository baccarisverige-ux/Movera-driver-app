import 'dart:typed_data';

import 'package:flutter/widgets.dart';

/// What the front camera sees in one picture (job 33). Angles in degrees,
/// from the driver's own side: [yaw] positive = the head turned to the
/// driver's right, [pitch] positive = up.
@immutable
class FaceReading {
  const FaceReading({this.faces = 1, this.yaw = 0, this.pitch = 0});

  final int faces;
  final double yaw;
  final double pitch;
}

/// Why the scan has no camera: the driver said no, or there is none the
/// scan can use (no front camera, taken by another app, the web page).
enum FaceCameraProblem { refused, missing }

class FaceCameraException implements Exception {
  const FaceCameraException(this.problem);

  final FaceCameraProblem problem;
}

/// The phone's front camera and its face angles, behind one interface: the
/// package is chosen apart from the screens, and tests hand in a stand-in.
///
/// Pictures live in memory only: an implementation never writes one to a
/// file, a log or a crash report.
abstract interface class FaceCamera {
  /// Asks for the camera and starts it. Throws [FaceCameraException].
  Future<void> open();

  /// One reading per looked-at picture, after [open].
  Stream<FaceReading> get readings;

  /// The live picture, mirrored; the scan cuts it round.
  Widget preview(BuildContext context);

  /// The picture of the newest reading: a JPEG of at most [maxBytes].
  Future<Uint8List> photo({required int maxBytes});

  /// Stops the camera and forgets its pictures. Safe to call twice.
  Future<void> close();
}

/// No camera part is built in yet (the package waits for a yes): the scan
/// says so calmly and shows the way to support.
class NoFaceCamera implements FaceCamera {
  const NoFaceCamera();

  @override
  Future<void> open() async =>
      throw const FaceCameraException(FaceCameraProblem.missing);

  @override
  Stream<FaceReading> get readings => const Stream.empty();

  @override
  Widget preview(BuildContext context) => const SizedBox.shrink();

  @override
  Future<Uint8List> photo({required int maxBytes}) async => Uint8List(0);

  @override
  Future<void> close() async {}
}
