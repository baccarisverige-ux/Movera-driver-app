import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movera/core/sound/app_tones.dart';

/// Job 4 step 6c: the pushes that come while the app is open (FCM
/// `onMessage`). The Home bell listens to read its count again. Step 6d:
/// an important one (`data.important`, contract v0.18.202) plays the short
/// notice tone; nothing plays in the background (the push's own sound).
class ForegroundNotices {
  ForegroundNotices._();

  static final ForegroundNotices instance = ForegroundNotices._();

  final ValueNotifier<int> _pushes = ValueNotifier<int>(0);

  /// Ticks once per push received in the foreground.
  ValueListenable<int> get pushes => _pushes;

  /// A push came while the app is open; [data] is its data payload.
  void received(Map<String, dynamic> data) {
    _pushes.value++;
    final important = data['important'];
    // L-REHOLD-SILENT (owner decision 122): the driver also hears that a
    // booked ride is now paid in the car while the app is open.
    if (important == true ||
        important == 'true' ||
        data['moment'] == 'rider_pays_in_car') {
      unawaited(AppTones.playNotice());
    }
  }
}
