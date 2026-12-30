import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:torch_light/torch_light.dart';

/// The phone light (torch), behind [FlashAlert]. Tests put a fake in
/// [FlashAlert.torch].
abstract class TorchDevice {
  Future<bool> available();
  Future<void> on();
  Future<void> off();
}

/// torch_light (Apache-2.0): Android's camera torch, iOS' AVCaptureDevice
/// torch. Any error (no torch, camera busy, the web) is thrown and then
/// ignored by [FlashAlert].
class TorchLightDevice implements TorchDevice {
  @override
  Future<bool> available() => TorchLight.isTorchAvailable();

  @override
  Future<void> on() => TorchLight.enableTorch();

  @override
  Future<void> off() => TorchLight.disableTorch();
}

/// SOUND-VOICE plan 5.7, owner Q8 (FINAL ~16:00 UTC 30 Dec,
/// flash-approved.gif): with Accessibility › Flash for requests on, a new
/// request that rings and a new message make the whole screen blink a
/// soft white ([lit] drives the overlay, colour MoveraTokens.flashBlink)
/// 3 times, [onTime] on / [offTime] off, and the phone light blinks with
/// it (start value `driverSound.torch`). No torch or a busy camera: the
/// screen blink only, never an error.
abstract final class FlashAlert {
  static const int blinks = 3;
  static const Duration onTime = Duration(milliseconds: 180);
  static const Duration offTime = Duration(milliseconds: 180);

  /// True while the screen is white (the overlay in main.dart).
  static final ValueNotifier<bool> lit = ValueNotifier<bool>(false);

  static TorchDevice torch = TorchLightDevice();

  /// Tests see the blinks here (`flash`).
  @visibleForTesting
  static void Function(String what)? debugAlert;

  static bool _running = false;

  /// Blinks once per call while the setting is on; a call during a blink
  /// is the same blink. True when it blinks.
  static bool blink() {
    if (!SoundSettings.flash.value || _running) return false;
    debugAlert?.call('flash');
    _running = true;
    unawaited(_run());
    return true;
  }

  static Future<void> _run() async {
    var light = SoundSettings.torch;
    var shining = false;
    Future<bool> safe(Future<void> Function() step) async {
      try {
        await step();
        return true;
      } catch (_) {
        return false;
      }
    }

    try {
      if (light) {
        try {
          light = await torch.available();
        } catch (_) {
          light = false;
        }
      }
      for (var i = 0; i < blinks; i++) {
        lit.value = true;
        if (light) light = shining = await safe(torch.on);
        await Future<void>.delayed(onTime);
        lit.value = false;
        if (light) {
          light = await safe(torch.off);
          shining = !light;
        }
        await Future<void>.delayed(offTime);
      }
    } finally {
      lit.value = false;
      _running = false;
      // Never leave the light on.
      if (shining) await safe(torch.off);
    }
  }

  @visibleForTesting
  static void debugReset() {
    lit.value = false;
    _running = false;
    torch = TorchLightDevice();
    debugAlert = null;
  }
}
