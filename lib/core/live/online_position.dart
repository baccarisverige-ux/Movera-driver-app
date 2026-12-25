import 'dart:async';

import 'package:movera/core/dispatch/radar_app_limits.dart';
import 'package:movera/core/live/fix_freshness.dart' show FixFreshnessFlags;
import 'package:movera/core/live/live_trip_commands.dart' show LiveFix;
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/location/run_clock.dart';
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

/// Contract `driverMotion`: `moving` changes after 10 seconds, never at a
/// red light. The server limits the Radar offers by it.
class SentMotion extends DriverMotion {
  SentMotion() : super(firstFixDecides: true);

  /// Once for each place the phone gives, never when a kept one is read.
  void feed(DriverLocation location, DateTime at) =>
      update(speedMps: location.speedMetersPerSecond, at: at);

  /// Nothing judged yet: the place's own speed.
  bool says(double speed, DateTime now) =>
      judged ? movingAt(now) : speed >= movingSpeedMps;

  /// Stopped, and no fix since: a kept one that still says "moving". One
  /// this never judged stays as it is: a moving car's is not a standing one.
  LiveFix? still(LiveFix? fix, DateTime now) =>
      fix?['moving'] == true && judged && !movingAt(now)
      ? {...fix!, 'moving': false}
      : fix;
}

/// [location] as the contract's `GeoFix`; null when it is no place.
/// [measuredAt]: a time other than its own ([now] when it has none); then
/// [reallyAt] is kept for [measuredFixOf].
LiveFix? liveFixOf(
  DriverLocation location,
  SentMotion motion, {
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
        : FixFreshnessFlags.sendAge
        ? 0.0 // no width from the phone: 0, never an invented one
        : 100.0,
    if (heading.isFinite && heading >= 0 && heading < 360) 'heading': heading,
    if (speed != null && speed.isFinite && speed >= 0) 'speedMps': speed,
    if (speed != null && speed.isFinite) 'moving': motion.says(speed, now()),
    'measuredAt': (measuredAt ?? location.measuredAt ?? now())
        .toUtc()
        .toIso8601String(),
    if (location.zeroAtRunMs case final zero?) _zeroAtRunMs: zero,
  };
  if (measuredAt != null) _reallyMeasured[fix] = reallyAt;
  return fix;
}

/// [DriverLocation.zeroAtRunMs] inside a kept fix. Only [SentPlace] reads
/// it: it never leaves the phone and is never logged.
const _zeroAtRunMs = 'zeroAtRunMs';

/// [body]'s `location` as it leaves the phone ([SentPlace]).
Map<String, dynamic> withSentPlace(Map<String, dynamic> body) => {
  ...body,
  if (body['location'] case final LiveFix fix) 'location': SentPlace(fix),
};

/// A kept fix in the body of a request. Contract v0.18.270
/// (`contract.json#sendAge`): `ageAtSendMs` is worked out when the request
/// is written, again for every try. Without a running clock, or after it
/// began again, there is none.
class SentPlace {
  const SentPlace(this._fix);
  final LiveFix _fix;

  static List<SentPlace> all(Iterable<LiveFix> fixes) => [
    for (final fix in fixes) SentPlace(fix),
  ];

  /// The place without its age: the text a repeat is known by.
  static Object? plain(Object? value) => value is SentPlace
      ? (Map.of(value._fix)..remove(_zeroAtRunMs))
      : throw UnsupportedError('Not JSON: ${value.runtimeType}');

  Map<String, Object?> toJson() {
    final zero = _fix[_zeroAtRunMs], now = RunClock.now();
    return {
      ...Map.of(_fix)..remove(_zeroAtRunMs),
      if (zero is int && now != null && now >= zero) 'ageAtSendMs': now - zero,
    };
  }
}

/// LOC-4: the newest place the phone gave, sent or not.
class NewestPlace {
  DriverLocation? _place;

  /// It, when it says its time.
  DriverLocation? get dated => _place?.measuredAt == null ? null : _place;

  /// Location is switched off, or not allowed, on the phone. Until it gives
  /// a place again the last one is not sent again, and the driver sees the
  /// notice of an old position at once.
  bool off = false;

  /// Moving or standing, by each place the phone gives.
  final SentMotion motion = SentMotion();

  DriverLocation note(DriverLocation location, DateTime now) {
    off = false;
    final at = location.measuredAt, newest = _place?.measuredAt;
    if (newest == null || at != null && at.isAfter(newest)) _place = location;
    motion.feed(location, at ?? now);
    return location;
  }
}

extension HeardAge on DriverLocation {
  /// How old it is at [now]; none known = new.
  Duration ageAt(DateTime now) => switch (measuredAt) {
    final at? => now.difference(at),
    null => Duration.zero,
  };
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
