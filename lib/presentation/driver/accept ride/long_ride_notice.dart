import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/ride/trip_live_details.dart';
import 'package:movera/presentation/driver/accept%20ride/meter_change_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the server says of the ride now: [read] false when it gave no
/// answer, [accepted] null when there is nothing to tell (the ride is over).
typedef LongRideAnswer = ({bool read, TripLongRideAccepted? accepted});

/// Plan job 21 (contract `longRide`; owner 2026-12-19: "if he accept, the
/// price need to be updated also on the driver side"): the rider accepted a
/// longer ride, up to a highest price. The driver is told once per question
/// (`askId`), in the place of the "New price" notice, for [visibleFor], also
/// after the app was closed. Every other answer, and a server with it off,
/// says nothing.
///
/// Once the app was away, what was heard before is only a reason to ask: the
/// ride may be over meanwhile. The server is read again, and only that
/// answer tells. No answer: the next word of the server asks again.
class LongRideNotice with WidgetsBindingObserver {
  LongRideNotice(this.tripId, this._notice) {
    WidgetsBinding.instance.addObserver(this);
  }

  static const visibleFor = Duration(seconds: 8);

  final String tripId;
  final MeterChangeNotice _notice;
  BuildContext? _context;
  Future<LongRideAnswer> Function()? _ask;
  TripLongRideAccepted? _next;
  String? _told, _shown;
  bool _busy = false, _over = false, _collecting = false;

  /// False from the moment the app goes away until the server answered.
  bool _fresh = true;

  String get _key => 'movera.long_ride_told.$tripId';

  /// [ask] reads the ride from the server now.
  void follow(
    BuildContext context,
    TripLongRideAccepted? accepted,
    Future<LongRideAnswer> Function() ask,
  ) {
    if (_over || accepted == null || accepted.askId == _told) return;
    _context = context;
    _ask = ask;
    _next = accepted;
    unawaited(_tell());
  }

  Future<void> _tell() async {
    if (_busy || _next == null || _collecting || !_onScreen) return;
    _busy = true;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      _told ??= prefs.getString(_key);
    } catch (_) {
      // No storage: told once while this screen lives.
    }
    if (!_fresh && _next?.askId != _told) {
      final answer = await _ask?.call();
      if (_onScreen && answer != null && answer.read) {
        _fresh = true;
        _next = answer.accepted;
      }
    }
    _busy = false;
    final next = _next;
    final context = _context;
    if (_over || next == null || _collecting || !_onScreen || !_fresh) {
      return;
    }
    if (context == null || !context.mounted) return;
    _next = null;
    if (next.askId == _told) return;
    _told = next.askId;
    final text = _shown = tr.longRideAccepted(next.maxPrice.formatted);
    _notice.showText(context, text, visibleFor);
    try {
      await prefs?.setString(_key, next.askId);
    } catch (_) {}
  }

  /// The collect sheet shows the final price: "up to" never stands over it.
  /// "Not yet" ([open] false): the ride goes on, and so does this.
  void collecting(bool open) {
    _collecting = open;
    if (open) {
      if (_shown != null && _notice.text == _shown) _notice.close();
    } else {
      unawaited(_tell());
    }
  }

  /// Unknown (null) counts as on screen, as at the start.
  bool get _onScreen => switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    _ => false,
  };

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_tell());
    } else if (!_onScreen) {
      _fresh = false;
    }
  }

  /// The ride is over: nothing more is told.
  void end() {
    _over = true;
    _next = null;
    unawaited(
      SharedPreferences.getInstance()
          .then((prefs) => prefs.remove(_key))
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  /// The screen goes (what was told stays on the phone).
  void dispose() {
    _over = true;
    _context = null;
    WidgetsBinding.instance.removeObserver(this);
  }
}
