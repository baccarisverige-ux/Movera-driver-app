import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/appearance/sun_times.dart';
import 'package:movera/core/geo/geo_point.dart';

/// Dark mode S1: Auto = dark from sunset to sunrise, worked out on the
/// phone (no network). Times checked against published almanac tables to
/// within a few minutes.
void main() {
  const stockholm = GeoPoint(59.3293, 18.0686);
  const paris = GeoPoint(48.8566, 2.3522);
  const tromso = GeoPoint(69.6496, 18.9560);

  test('Stockholm midwinter: light at noon, dark at 16:00 local', () {
    // 21 Dec: sunrise ~08:44, sunset ~14:48 local (UTC+1).
    expect(SunTimes.isDark(DateTime.utc(2026, 12, 21, 11), stockholm), false);
    expect(SunTimes.isDark(DateTime.utc(2026, 12, 21, 15), stockholm), true);
    expect(SunTimes.isDark(DateTime.utc(2026, 12, 21, 7), stockholm), true);
  });

  test('Paris midsummer: still light at 21:30 local, dark at 22:30', () {
    // 21 Jun: sunset ~21:58 local (UTC+2).
    expect(SunTimes.isDark(DateTime.utc(2026, 6, 21, 19, 30), paris), false);
    expect(SunTimes.isDark(DateTime.utc(2026, 6, 21, 20, 30), paris), true);
  });

  test('sunset edge within a few minutes (Stockholm 21 Dec ~13:48 UTC)', () {
    expect(
      SunTimes.isDark(DateTime.utc(2026, 12, 21, 13, 40), stockholm),
      false,
    );
    expect(
      SunTimes.isDark(DateTime.utc(2026, 12, 21, 13, 56), stockholm),
      true,
    );
  });

  test('polar night and midnight sun (Tromsø)', () {
    expect(SunTimes.isDark(DateTime.utc(2026, 12, 21, 11), tromso), true);
    expect(SunTimes.isDark(DateTime.utc(2026, 6, 21, 23), tromso), false);
  });

  test('the time is read as UTC whatever zone the phone is in', () {
    final local = DateTime.utc(2026, 12, 21, 15).toLocal();
    expect(SunTimes.isDark(local, stockholm), true);
  });
}
