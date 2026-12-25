/// Radar limits in the driver app (contract §3.3, `DriverAppConfig.offers.radarApp`,
/// admin Dispatch › Modes): how many Radar trips the full-screen list and
/// the offer cards over the map show, stopped and while driving with no
/// rider on board.
class RadarAppLimits {
  const RadarAppLimits({
    this.fullOn = true,
    this.full = 8,
    this.fullLockWhileDriving = true,
    this.popupOn = true,
    this.popup = 2,
    this.popupSplitByDriving = false,
    this.popupWhileDriving = 1,
  });

  /// The published `offers.radarApp`; a missing or bad value keeps [base]
  /// (the same ranges admin checks: list 1–20, cards 1–5).
  factory RadarAppLimits.fromJson(
    Map<dynamic, dynamic> json, {
    RadarAppLimits base = const RadarAppLimits(),
  }) {
    bool flag(String key, bool keep) =>
        json[key] is bool ? json[key] as bool : keep;
    int count(String key, int max, int keep) {
      final raw = json[key];
      return raw is num && raw == raw.roundToDouble() && raw >= 1 && raw <= max
          ? raw.toInt()
          : keep;
    }

    return RadarAppLimits(
      fullOn: flag('fullOn', base.fullOn),
      full: count('full', 20, base.full),
      fullLockWhileDriving: flag(
        'fullLockWhileDriving',
        base.fullLockWhileDriving,
      ),
      popupOn: flag('popupOn', base.popupOn),
      popup: count('popup', 5, base.popup),
      popupSplitByDriving: flag(
        'popupSplitByDriving',
        base.popupSplitByDriving,
      ),
      popupWhileDriving: count('popupWhileDriving', 5, base.popupWhileDriving),
    );
  }

  final bool fullOn;
  final int full;
  final bool fullLockWhileDriving;
  final bool popupOn;
  final int popup;
  final bool popupSplitByDriving;
  final int popupWhileDriving;

  /// Whether the full-screen Radar list may open now.
  bool listOpen({required bool moving}) =>
      fullOn && !(moving && fullLockWhileDriving);

  /// At most this many trips in the full-screen list.
  int get listLimit => fullOn ? full : 0;

  /// At most this many Radar cards over the map now.
  int cardLimit({required bool moving}) {
    if (!popupOn) return 0;
    return moving && popupSplitByDriving ? popupWhileDriving : popup;
  }
}

/// Splits the Home Radar deck at [limit] (§3.3): the first [limit] distinct
/// trips show as cards, the rest are held (never lost) until a slot frees;
/// trips that [gone] says ran out leave the held ones. A trip [keep] names
/// always stays shown (its Match is out). A smaller limit
/// moves cards back to held; a larger one promotes held trips.
({List<T> shown, List<T> held}) splitRadarDeck<T>(
  Iterable<T> deck, {
  required int limit,
  required String Function(T) id,
  bool Function(T)? gone,
  bool Function(T)? keep,
}) {
  final seen = <String>{};
  final items = [
    for (final item in deck)
      if (seen.add(id(item))) item,
  ];
  bool kept(T item) => keep?.call(item) ?? false;
  var room = limit - items.where(kept).length;
  final shown = <T>[], held = <T>[];
  for (final item in items) {
    if (kept(item)) {
      shown.add(item);
    } else if (room > 0) {
      room--;
      shown.add(item);
    } else {
      held.add(item);
    }
  }
  if (gone != null) held.removeWhere(gone);
  return (shown: shown, held: held);
}

/// Stopped or driving, judged on the phone (`contract.json#driverMotion`):
/// moving once the speed stays at least [movingSpeedMps] for [hysteresis],
/// stopped once it stays below for as long, so a red light does not flicker.
class DriverMotion {
  DriverMotion({
    this.movingSpeedMps = 1,
    this.hysteresis = const Duration(seconds: 10),
    this.firstFixDecides = false,
  });

  final double movingSpeedMps;
  final Duration hysteresis;

  /// The first fix is taken as it is (what the phone sends: a drive that
  /// started before the app is no stop); else it starts as stopped.
  final bool firstFixDecides;

  bool _first = true;
  bool _moving = false;
  DateTime? _otherSince;

  bool get moving => _moving;

  /// A fix was judged since [reset] (with [firstFixDecides]).
  bool get judged => !_first;

  /// Driving, but the last fix was slow: a stop may have begun.
  bool get stopping => _moving && _otherSince != null;

  /// [hysteresis] passed since that slow fix with no fast one after it.
  /// Returns true when this made the car "stopped".
  bool settleStop() {
    if (!stopping) return false;
    _moving = false;
    _otherSince = null;
    return true;
  }

  /// Offline: back to stopped, no half-judged change kept.
  void reset() {
    _first = true;
    _moving = false;
    _otherSince = null;
  }

  /// The state at [now], also when no fix came after a slow one.
  bool movingAt(DateTime now) {
    final since = _otherSince;
    if (_moving && since != null && now.difference(since) >= hysteresis) {
      settleStop();
    }
    return _moving;
  }

  /// Feeds one fix; returns true when the state changed.
  bool update({required double? speedMps, required DateTime at}) {
    if (speedMps == null || !speedMps.isFinite || speedMps < 0) return false;
    final fast = speedMps >= movingSpeedMps;
    if (firstFixDecides && _first) {
      _first = false;
      _moving = fast;
      return fast;
    }
    if (fast == _moving) {
      _otherSince = null;
      return false;
    }
    final since = _otherSince ??= at;
    if (at.difference(since) < hysteresis) return false;
    _moving = fast;
    _otherSince = null;
    return true;
  }
}
