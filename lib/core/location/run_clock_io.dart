import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Android and iPhone; null on anything else and when the call fails.
int? readRunClock() {
  try {
    if (Platform.isAndroid) return readBootClock();
    if (Platform.isIOS) return _readIPhoneClock();
  } catch (_) {
    // The call is missing: no clock.
  }
  return null;
}

/// `struct timespec`: two C longs on every Android the app runs on.
final class _TimeSpec extends Struct {
  @Long()
  external int seconds;
  @Long()
  external int nanoseconds;
}

/// Linux `CLOCK_BOOTTIME`, the clock behind Android's
/// `SystemClock.elapsedRealtime`: since the phone started, sleep included.
const _bootTime = 7;

final _clockGetTime = DynamicLibrary.process()
    .lookupFunction<
      Int Function(Int, Pointer<_TimeSpec>),
      int Function(int, Pointer<_TimeSpec>)
    >('clock_gettime');

/// Any Linux kernel answers it: also the computer the tests run on.
int? readBootClock() {
  final time = calloc<_TimeSpec>();
  try {
    if (_clockGetTime(_bootTime, time) != 0) return null;
    return time.ref.seconds * 1000 + time.ref.nanoseconds ~/ 1000000;
  } finally {
    calloc.free(time);
  }
}

/// Darwin `CLOCK_MONOTONIC_RAW`: goes on while the phone sleeps (the ones
/// that stop are `CLOCK_UPTIME_RAW` and `mach_absolute_time`).
const _monotonicRaw = 4;

final _clockGetNanoseconds = DynamicLibrary.process()
    .lookupFunction<Uint64 Function(Uint32), int Function(int)>(
      'clock_gettime_nsec_np',
    );

int? _readIPhoneClock() {
  final nanoseconds = _clockGetNanoseconds(_monotonicRaw);
  return nanoseconds <= 0 ? null : nanoseconds ~/ 1000000; // 0: it failed
}
