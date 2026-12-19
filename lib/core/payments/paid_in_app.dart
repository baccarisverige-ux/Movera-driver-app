import 'package:movera/core/l10n/driver_l10n.dart';

/// Contract v0.18.229 `appPaymentMethods.viewers.driver` (P2 step K4): a ride
/// paid with Klarna, Revolut Pay or Link reaches the driver as
/// `paymentMethod: "card"` (so every card rule applies: nothing to collect,
/// no cash screen) plus the optional `appPaymentMethod` with the real id. The
/// driver app only changes the WORDS: "Paid in the app – collect nothing"
/// instead of "Paid by card – collect nothing". The method name line stays
/// "Card" (no brand shown to drivers).
const appPaymentMethods = <String>{'klarna', 'revolut_pay', 'link'};

/// One of the three app methods (never a card method, never cash).
bool isAppPaymentMethod(String? method) =>
    appPaymentMethods.contains(method?.trim());

/// The app method a server trip or offer JSON names, or null. Only when its
/// `paymentMethod` is exactly "card" and nothing is to be collected in cash:
/// a stray "klarna" paymentMethod is never treated as paid, and the cash
/// rule wins (a cash amount above 0 or a cash trip keeps the old flow).
String? appPaymentMethodOf(Map<String, dynamic>? json) {
  if (json == null || json['paymentMethod'] != 'card') return null;
  if (json['paidByCash'] == true) return null;
  final cash = json['cashToCollect'];
  if (cash is Map &&
      cash['amountMinor'] is num &&
      (cash['amountMinor'] as num) > 0) {
    return null;
  }
  final app = json['appPaymentMethod'];
  return app is String && isAppPaymentMethod(app) ? app.trim() : null;
}

/// The words of a "collect nothing" line: paid in the app for an app method,
/// paid by card otherwise.
String collectNothingText(String? appMethod) => isAppPaymentMethod(appMethod)
    ? tr.paidInAppCollectNothing
    : tr.paidByCardCollectNothing;

/// The sub-line of the collect sheet, the same way.
String collectNothingSubText(String? appMethod) => isAppPaymentMethod(appMethod)
    ? tr.paidInAppCollectNothingSub
    : tr.paidByCardCollectNothingSub;

/// What the server last said of each trip this run (fed at the wire parse
/// points: offers, trip reads, every projection the trip commands observe,
/// server history). Small and safe (Fable K4 correction 3): at most [limit]
/// trips, cleared on sign-out, and a card projection WITHOUT
/// `appPaymentMethod` removes an older entry (a ride switched from Klarna to
/// the saved card stops saying "Paid in the app"). Stored history keeps its
/// own copy (TripHistoryRecord.appPaymentMethod), so it survives a restart.
class PaidInApp {
  PaidInApp._();

  static const limit = 50;
  static final Map<String, String> _byTrip = <String, String>{};

  /// Trips the server said were plain card this run (no app method): a
  /// stored app method of such a trip is not written again (fix 2).
  static final Set<String> _plainCard = <String>{};
  static String? _active;

  /// Folds one server JSON of [tripId] in; returns the app method now known.
  static String? note(String? tripId, Map<String, dynamic>? json) {
    if (tripId == null || tripId.isEmpty || json == null) return null;
    final method = json['paymentMethod'];
    // A JSON that says nothing of the method (a partial answer) changes nothing.
    if (method is! String) return _byTrip[tripId];
    final app = appPaymentMethodOf(json);
    _byTrip.remove(tripId);
    _plainCard.remove(tripId);
    if (app == null && method == 'card') {
      _plainCard.add(tripId);
      while (_plainCard.length > limit) {
        _plainCard.remove(_plainCard.first);
      }
    }
    if (app != null) {
      _byTrip[tripId] = app;
      while (_byTrip.length > limit) {
        _byTrip.remove(_byTrip.keys.first);
      }
    }
    return app;
  }

  /// True when the server said [tripId] is plain card this run.
  static bool plainCard(String? tripId) =>
      tripId != null && _plainCard.contains(tripId);

  /// The app method of [tripId] this run, or null.
  static String? of(String? tripId) => tripId == null ? null : _byTrip[tripId];

  /// The driver's active trip (set from the active trip read; null when none).
  static void active(String? tripId) => _active = tripId;

  /// The trip ended: no longer the active one.
  static void ended(String tripId) {
    if (_active == tripId) _active = null;
  }

  /// The app method of the active trip, or null when there is no active trip.
  static String? current() => of(_active);

  /// Sign-out or another driver: forget everything.
  static void reset() {
    _byTrip.clear();
    _plainCard.clear();
    _active = null;
  }
}
