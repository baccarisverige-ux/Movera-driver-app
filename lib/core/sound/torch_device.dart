/// The phone light (torch), behind FlashAlert. Tests put a fake in
/// FlashAlert.torch.
abstract class TorchDevice {
  Future<bool> available();
  Future<void> on();
  Future<void> off();
}
