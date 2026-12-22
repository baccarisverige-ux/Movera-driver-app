import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Job 33: the Android app lists the camera (the identity scan needs it),
/// and from then on Android refuses the document scanner and "take a photo"
/// until the driver allows it. So everything that opens the camera asks here
/// first (`MainActivity`, no extra plugin). The iPhone and the browser ask
/// by themselves.
class CameraPermission {
  CameraPermission({MethodChannel? channel, bool Function()? isAndroid})
    : _channel = channel ?? const MethodChannel(channelName),
      _isAndroid =
          isAndroid ??
          (() => !kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  static const String channelName = 'se.movera.driver/camera';

  static CameraPermission instance = CameraPermission();

  final MethodChannel _channel;
  final bool Function() _isAndroid;

  /// Returns when the camera is allowed. Refused, or no answer: throws the
  /// error `isCameraBlocked` knows, so the screen shows its own "allow the
  /// camera" message and nothing opens.
  Future<void> ensure() async {
    if (!_isAndroid()) return;
    var allowed = false;
    try {
      allowed = await _channel.invokeMethod<bool>('request') ?? false;
    } catch (_) {
      // No answer is a no.
    }
    if (!allowed) throw PlatformException(code: 'camera_access_denied');
  }
}
