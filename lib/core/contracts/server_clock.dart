import 'package:flutter/foundation.dart';

/// The server's clock, as the phone last saw it (the rider app has the same).
///
/// Server times such as a ride check's `answerBy` are the server's. Judged
/// by a phone whose clock runs minutes fast, every question is over when it
/// arrives. Each API answer's `Date` header tells how far the phone's clock
/// is off. Without that header the difference stays zero, as before.
abstract final class ServerClock {
  /// An offset below this is the header's one-second resolution plus the
  /// response's travel time, not a wrong clock.
  static const tolerance = Duration(seconds: 5);

  static Duration _offset = Duration.zero;

  /// How far the server clock is ahead of this device (negative: behind).
  static Duration get offset => _offset;

  /// L-RING-CLOCK-AHEAD: true once a server `Date` header was read, so
  /// [offset] says something; before it the offset is only a guess (0).
  static bool get known => _known;
  static bool _known = false;

  /// The server's time now, on the device clock.
  static DateTime now() => DateTime.now().add(_offset);

  /// A server stamp [server] on the device clock, so elapsed time measured
  /// with `DateTime.now()` from it is the server's.
  static DateTime toDevice(DateTime server) => server.subtract(_offset);

  /// Learns the offset from a response's `Date` header [header], received
  /// at [receivedAt] on the device clock. An unreadable header is ignored.
  static void observeDateHeader(String? header, {DateTime? receivedAt}) {
    final server = parseHttpDate(header);
    if (server == null) return;
    final offset = server.difference(receivedAt ?? DateTime.now());
    _offset = offset.abs() < tolerance ? Duration.zero : offset;
    _known = true;
  }

  @visibleForTesting
  static void reset() {
    _offset = Duration.zero;
    _known = false;
  }

  static const _months = {
    'Jan': 1,
    'Feb': 2,
    'Mar': 3,
    'Apr': 4,
    'May': 5,
    'Jun': 6,
    'Jul': 7,
    'Aug': 8,
    'Sep': 9,
    'Oct': 10,
    'Nov': 11,
    'Dec': 12,
  };

  static final _imfFixdate = RegExp(
    r'^[A-Za-z]{3}, (\d{2}) ([A-Za-z]{3}) (\d{4}) (\d{2}):(\d{2}):(\d{2}) GMT$',
  );

  /// An RFC 9110 IMF-fixdate ("Sun, 06 Nov 1994 08:49:37 GMT") in UTC.
  static DateTime? parseHttpDate(String? raw) {
    final match = raw == null ? null : _imfFixdate.firstMatch(raw.trim());
    if (match == null) return null;
    final month = _months[match.group(2)];
    if (month == null) return null;
    return DateTime.utc(
      int.parse(match.group(3)!),
      month,
      int.parse(match.group(1)!),
      int.parse(match.group(4)!),
      int.parse(match.group(5)!),
      int.parse(match.group(6)!),
    );
  }
}
