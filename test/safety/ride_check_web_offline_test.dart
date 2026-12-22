// L-RIDECHECK-WEB-OFFLINE (job 16, SAFETY): the driver WEB page. The car
// stands, the browser sends no new position (its stream filters by
// distance), and there is no connection, so the server cannot ask. After the
// zone's limit the app asks "Is everything OK?" itself, by the clock, once.
// With a connection the server asks and the app does not (never two
// questions). A position that is only old because the page slept (its
// timers stopped: the 20 s ticks came with a long gap) is no standing time.
// iPhone and Android: unchanged (they never pass clockStop).
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/ride_check_detector.dart';

final _t0 = DateTime.utc(2026, 12, 22, 20);
const _car = GeoPoint(59.33, 18.06);
const _zone = RideCheckRules(longStopMinutes: 15);

/// The trip screen's 20 s ticks from [from] to [to] (both included);
/// returns every question asked.
List<RideCheckEvent> _ticks(
  RideCheckDetector d,
  Duration from,
  Duration to, {
  required bool clockStop,
}) => [
  for (var s = from.inSeconds; s <= to.inSeconds; s += 20)
    ?d.tick(_t0.add(Duration(seconds: s)), clockStop: clockStop),
];

RideCheckDetector _standing() => RideCheckDetector(rules: _zone)
  ..startTrip(_t0)
  ..observe(_car, _t0);

void main() {
  test(
    'web, no connection: after the limit the app asks by the clock, once',
    () {
      final d = _standing();
      expect(
        _ticks(
          d,
          const Duration(seconds: 20),
          const Duration(minutes: 15),
          clockStop: true,
        ),
        isEmpty,
        reason: 'not before the limit',
      );
      final asked = _ticks(
        d,
        const Duration(minutes: 15, seconds: 20),
        const Duration(minutes: 40),
        clockStop: true,
      );
      expect(asked, hasLength(1), reason: 'once');
      expect(asked.single.trigger, RideCheckTrigger.longStop);
      expect(
        asked.single.at,
        _t0.add(const Duration(minutes: 15, seconds: 20)),
      );
      expect(d.askedByClock, isTrue);
    },
  );

  test('web, with a connection: the app does not ask (the server does)', () {
    final d = _standing();
    expect(
      _ticks(
        d,
        const Duration(seconds: 20),
        const Duration(minutes: 40),
        clockStop: false,
      ),
      isEmpty,
    );
    expect(d.askedByClock, isFalse);
  });

  test('the page slept: an old position is no standing time; the limit '
      'counts again from waking', () {
    final d = _standing();
    expect(
      d.tick(_t0.add(const Duration(seconds: 20)), clockStop: true),
      isNull,
    );
    // The page slept 20 minutes: no tick came in between.
    expect(
      d.tick(_t0.add(const Duration(minutes: 20)), clockStop: true),
      isNull,
      reason: 'the gap is sleep, not standing',
    );
    expect(
      _ticks(
        d,
        const Duration(minutes: 20, seconds: 20),
        const Duration(minutes: 35),
        clockStop: true,
      ),
      isEmpty,
      reason: 'a whole limit awake is needed',
    );
    final asked = _ticks(
      d,
      const Duration(minutes: 35, seconds: 20),
      const Duration(minutes: 36),
      clockStop: true,
    );
    expect(asked, hasLength(1));
  });

  test('the server asked about the stop: the app never asks it again', () {
    final d = _standing()..serverAsked(RideCheckTrigger.longStop);
    expect(
      _ticks(
        d,
        const Duration(seconds: 20),
        const Duration(minutes: 40),
        clockStop: true,
      ),
      isEmpty,
    );
  });

  test('a new position (the car drove) starts the stop clock again', () {
    final d = _standing();
    _ticks(
      d,
      const Duration(seconds: 20),
      const Duration(minutes: 10),
      clockStop: true,
    );
    d.observe(
      const GeoPoint(59.34, 18.06),
      _t0.add(const Duration(minutes: 10, seconds: 10)),
    );
    expect(
      _ticks(
        d,
        const Duration(minutes: 10, seconds: 20),
        const Duration(minutes: 25),
        clockStop: true,
      ),
      isEmpty,
    );
  });

  test('phones (no clockStop): as before, the clock alone is no stop', () {
    final d = _standing();
    expect(
      _ticks(
        d,
        const Duration(seconds: 20),
        const Duration(minutes: 40),
        clockStop: false,
      ),
      isEmpty,
    );
  });

  test('a slowed page (a browser ticks it once a minute) is asleep, not a '
      'standing car: the gap is 45 s, an awake page ticks every 20 s', () {
    final d = _standing();
    expect(RideCheckDetector.pageSleepGap, const Duration(seconds: 45));
    final asked = [
      for (var m = 1; m <= 40; m++)
        ?d.tick(_t0.add(Duration(minutes: m)), clockStop: true),
    ];
    expect(asked, isEmpty);
  });
}
