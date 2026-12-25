import 'dart:async';

import 'package:movera/core/live/live_trip_commands.dart' show LiveFix;
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/logging/driver_log.dart';

/// When a fix that goes out with another time was really measured. Kept
/// beside the fix: the contract's `GeoFix` has no field for it.
final Expando<DateTime> _reallyMeasured = Expando<DateTime>();

/// [fix] with the time it was really measured, for people who look for the
/// driver (SOS, Ride Check). The browser's position stream sends a held
/// fix again with the time of sending.
LiveFix? measuredFixOf(LiveFix? fix) {
  final at = fix == null ? null : _reallyMeasured[fix];
  return at == null
      ? fix
      : {...fix!, 'measuredAt': at.toUtc().toIso8601String()};
}

/// A copy of [fix] that still knows when it was really measured.
LiveFix copyOfFix(LiveFix fix) {
  final copy = Map.of(fix);
  _reallyMeasured[copy] = _reallyMeasured[fix];
  return copy;
}

/// [location] as the contract's `GeoFix`; null when it is no place.
/// [measuredAt]: a time other than its own ([now] when it has none); then
/// [reallyAt] is kept for [measuredFixOf].
LiveFix? liveFixOf(
  DriverLocation location, {
  required DateTime Function() now,
  DateTime? measuredAt,
  DateTime? reallyAt,
}) {
  final point = location.point;
  if (!point.isValid) return null;
  final heading = location.headingDegrees;
  final speed = location.speedMetersPerSecond;
  final accuracy = location.accuracyMeters;
  final LiveFix fix = {
    'lat': point.latitude,
    'lng': point.longitude,
    'accuracy': accuracy != null && accuracy.isFinite && accuracy >= 0
        ? accuracy
        : 100.0,
    if (heading.isFinite && heading >= 0 && heading < 360) 'heading': heading,
    if (speed != null && speed.isFinite && speed >= 0) 'speedMps': speed,
    if (speed != null && speed.isFinite) 'moving': speed >= 1,
    'measuredAt': (measuredAt ?? location.measuredAt ?? now())
        .toUtc()
        .toIso8601String(),
  };
  if (measuredAt != null) _reallyMeasured[fix] = reallyAt;
  return fix;
}

/// The position Go online needs (owner's phone 2026-12-25: "Turn on
/// location" while location was on, the first position after a restart was
/// slow). Only the phone says that location is off ([block]); in every other
/// case it keeps looking: a read, the position stream, a read again.
class OnlinePosition {
  OnlinePosition({
    required Future<LiveFix?> Function() read,
    required Stream<DriverLocation> Function() stream,
    required LiveFix? Function(DriverLocation) fresh,
    Future<Object?> Function()? block,
  }) : _read = read,
       _stream = stream,
       _fresh = fresh,
       _block = block;

  final Future<LiveFix?> Function() _read;
  final Stream<DriverLocation> Function() _stream;

  /// A position of the stream as a fix, null when it is an old one.
  final LiveFix? Function(DriverLocation) _fresh;
  final Future<Object?> Function()? _block;

  /// Between two reads.
  static const again = Duration(seconds: 2);

  /// It is looking now.
  bool get looking => _stop != null;
  Completer<LiveFix?>? _stop;

  /// What the phone said last; null: on and allowed.
  Object? blocked;

  /// Told when a position was found (Home: from here the server is asked).
  void Function()? onFound;

  /// The driver does not want to go online any more.
  void stop() {
    final stop = _stop;
    if (stop != null && !stop.isCompleted) stop.complete(null);
  }

  /// The position, or [block]: why the phone gives none. Neither: stopped,
  /// or nothing within [limit] (null: as long as it takes).
  Future<({LiveFix? fix, Object? block})> find({Duration? limit}) async {
    final found = _stop = Completer<LiveFix?>();
    final end = limit == null ? null : Timer(limit, stop);
    StreamSubscription<DriverLocation>? heard;
    try {
      while (!found.isCompleted) {
        final block = blocked = await _block?.call();
        if (block != null) return (fix: null, block: block);
        final read = await Future.any([_read(), found.future]);
        if (found.isCompleted) break;
        if (read != null) {
          found.complete(read);
          break;
        }
        DriverLog.info('go online: no position yet', name: 'live');
        // Closed by itself (not allowed for a moment): opened again.
        heard ??= _stream().listen(
          (location) {
            final fix = _fresh(location);
            if (fix != null && !found.isCompleted) found.complete(fix);
          },
          onError: (Object _) {},
          onDone: () => heard = null,
        );
        final wait = Completer<void>();
        final timer = Timer(again, wait.complete);
        await Future.any([wait.future, found.future]);
        timer.cancel();
      }
      final fix = await found.future;
      return (fix: fix, block: null);
    } finally {
      end?.cancel();
      unawaited(heard?.cancel());
      _stop = null;
      onFound?.call();
    }
  }
}
