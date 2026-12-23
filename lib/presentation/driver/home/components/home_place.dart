import 'dart:async';

import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';

/// Decision 274 (owner: he opens the app again and the car stays where he
/// closed it): whether the car on Home's map stands where the phone is now.
///
/// The place saved from the last time, or one kept while the phone gives no
/// good fix, is [old]: the car is drawn faded. When that lasts longer than
/// [wordsAfter], Home says so ([tells]). A good fix ends both.
class HomePlace {
  HomePlace({required this.onChanged, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final void Function() onChanged;
  final DateTime Function() _now;

  /// How long the last good fix speaks for the car when only bad ones come
  /// (one rough fix in a tunnel does not fade it).
  static const goodFor = Duration(seconds: 10);

  /// An open or a return with a quick fix says nothing.
  static const wordsAfter = Duration(seconds: 2);

  /// The faded car's opacity.
  static const oldAlpha = .4;

  bool get old => _old;
  bool _old = true;

  bool get tells => _tells;
  bool _tells = false;

  DateTime? _goodAt;
  GeoPoint? _goodPlace;
  Timer? _timer;

  /// A fix good enough for the car.
  void good(GeoPoint place) {
    _goodAt = _now();
    _goodPlace = place;
    _timer?.cancel();
    _timer = null;
    if (!_old && !_tells) return;
    _old = _tells = false;
    onChanged();
  }

  /// A read that failed ([fix] null), an old fix, or one too rough for the
  /// car.
  void bad([DriverLocation? fix]) {
    if (_old) return _tellLater();
    if (fix != null && _contradicts(fix)) return _setOld();
    _check();
  }

  /// Home looks for the phone: it opens, or it is back in front.
  void search() => _old ? _tellLater() : _check();

  /// Home is away: nothing to say until it is back.
  void rest() {
    _timer?.cancel();
    _timer = null;
    if (!_tells) return;
    _tells = false;
    onChanged();
  }

  void dispose() => _timer?.cancel();

  /// The last good fix is measured long ago, or a fresh rough fix lies
  /// farther away than its own error.
  bool _contradicts(DriverLocation fix) {
    final at = fix.measuredAt, place = _goodPlace;
    if (place == null) return true;
    if (!fix.isStartHintAt(_now())) {
      return at != null && _now().difference(at) > const Duration(seconds: 30);
    }
    return place.distanceMetersTo(fix.point) > (fix.accuracyMeters ?? 0) + 50;
  }

  void _check() {
    final at = _goodAt;
    final left = at == null
        ? Duration.zero
        : goodFor - _now().difference(at).abs();
    if (left <= Duration.zero) return _setOld();
    _timer ??= Timer(left, _setOld);
  }

  void _setOld() {
    _timer?.cancel();
    _timer = null;
    _old = true;
    _tellLater();
    onChanged();
  }

  void _tellLater() {
    if (_tells) return;
    _timer ??= Timer(wordsAfter, () {
      _timer = null;
      _tells = true;
      onChanged();
    });
  }
}
