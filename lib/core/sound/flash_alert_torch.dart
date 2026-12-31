import 'package:movera/core/sound/torch_device.dart';
import 'package:torch_light/torch_light.dart';

/// The phones' torch (FlashAlert.torch). The web build takes
/// flash_alert_torch_web.dart instead, so torch_light stays out of its
/// first download.
TorchDevice phoneTorch() => TorchLightDevice();

/// torch_light (Apache-2.0): Android's camera torch, iOS' AVCaptureDevice
/// torch. Any error (no torch, camera busy) is thrown and then ignored by
/// FlashAlert.
class TorchLightDevice implements TorchDevice {
  @override
  Future<bool> available() => TorchLight.isTorchAvailable();

  @override
  Future<void> on() => TorchLight.enableTorch();

  @override
  Future<void> off() => TorchLight.disableTorch();
}
