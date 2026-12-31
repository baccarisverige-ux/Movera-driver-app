import 'package:movera/core/sound/torch_device.dart';

/// A browser has no torch: the screen blink only (and torch_light is not
/// in the web build).
TorchDevice phoneTorch() => const NoTorch();

/// No torch here.
class NoTorch implements TorchDevice {
  const NoTorch();

  @override
  Future<bool> available() async => false;

  @override
  Future<void> on() async {}

  @override
  Future<void> off() async {}
}
