import 'package:flutter/foundation.dart';
import 'package:movera/core/live/fix_freshness.dart' show FixFreshnessFlags;
import 'package:movera/core/location/run_clock_none.dart'
    if (dart.library.io) 'package:movera/core/location/run_clock_io.dart'
    as platform;

/// The phone's running clock in milliseconds: it counts on while the phone
/// sleeps and does not jump when the phone's date is changed. Contract
/// v0.18.270 (`contract.json#sendAge.clockInSleep`). Null where there is
/// none (the web, a test) and while [FixFreshnessFlags.sendAge] is off:
/// then no age is sent, never a guessed one.
abstract final class RunClock {
  @visibleForTesting
  static int? Function()? debugRead;

  static int? now() =>
      FixFreshnessFlags.sendAge ? (debugRead ?? platform.readRunClock)() : null;
}
