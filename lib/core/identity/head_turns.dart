import 'package:movera/core/identity/face_camera.dart';

/// Follows the head through the turns the server asked for, in its order
/// (job 33). It starts from the driver's own straight look, so a phone held
/// low or high does not count as a turn.
class HeadTurns {
  HeadTurns(this.steps);

  /// `IdentityStep`, the words of the server.
  static const words = {'right', 'left', 'up', 'down'};

  /// `IdentityFrameLabel` of the straight look.
  static const front = 'front';

  static const _sideways = 25.0;
  static const _upDown = 14.0;

  /// Straight looks in a row before the first turn counts.
  static const _straightLooks = 3;

  final List<String> steps;

  int _straight = 0;
  double? _yaw;
  double? _pitch;
  int _done = 0;
  double _part = 0;

  int get done => _done;
  bool get complete => _done >= steps.length;
  String? get asked => complete ? null : steps[_done];

  /// How much of the asked turn is made, 0 to 1.
  double get part => _part;

  /// The label of the picture to take now ([front] or the turn that was just
  /// made), else null. A picture with no face or with two never counts.
  String? add(FaceReading reading) {
    if (complete) return null;
    if (reading.faces != 1) {
      _part = 0;
      if (_yaw == null) _straight = 0;
      return null;
    }
    final yaw = _yaw;
    final pitch = _pitch;
    if (yaw == null || pitch == null) {
      final straight = reading.yaw.abs() <= 12 && reading.pitch.abs() <= 20;
      _straight = straight ? _straight + 1 : 0;
      if (_straight < _straightLooks) return null;
      _yaw = reading.yaw;
      _pitch = reading.pitch;
      return front;
    }
    final asked = steps[_done];
    final turned = switch (asked) {
      'right' => (reading.yaw - yaw) / _sideways,
      'left' => (yaw - reading.yaw) / _sideways,
      'up' => (reading.pitch - pitch) / _upDown,
      _ => (pitch - reading.pitch) / _upDown,
    };
    _part = turned.clamp(0.0, 1.0);
    if (_part < 1) return null;
    _done++;
    _part = 0;
    return asked;
  }
}
