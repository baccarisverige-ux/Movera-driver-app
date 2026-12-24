/// Owner 2026-12-23 20:57 (ANSWERS, 3A item 1, battery and data): while the
/// app is hidden, the settings stream closes, but only when the driver is
/// offline with no ride, no accepted or booked ride within 2 hours, and the
/// Radar off (the Radar runs only on a trip). It opens again at once when
/// the app comes back; pushes are not touched.
abstract final class HiddenStreamRule {
  /// An accepted or booked ride this close keeps the stream open.
  static const bookedWithin = Duration(hours: 2);

  /// The next accepted or booked ride's pickup, written by the booked rides
  /// store each time its rides change (null: none).
  static DateTime? nextBookedPickup;

  /// Whether the stream may close now.
  static bool mayClose({
    required bool online,
    required bool onTrip,
    required DateTime now,
  }) {
    if (online || onTrip) return false;
    final next = nextBookedPickup;
    return next == null || next.difference(now) > bookedWithin;
  }
}
