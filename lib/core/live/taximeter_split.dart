import 'package:movera/core/money/money.dart';

/// Contract v0.18.209 `moveraCredit.taximeter` (owner 2026-12-11, Sweden):
/// the FULL fare goes in the taximeter as a fixed price, keyed before the
/// trip; the payment is split: what the rider pays in the car + the Movera
/// part as "faktura/kredit Movera". Never the taximeter's discount button.
///
/// `TripProjection.taximeter` (driver view only) and
/// `CompletePreview.taximeter` `{ fixedPrice, collectFromRider, moveraPart,
/// final }`, exactly as the server sent them: the phone never works a
/// number out. Absent (the setting off, no Movera discount, a card trip,
/// an older server) = today's screens.
class TaximeterSplit {
  const TaximeterSplit({
    required this.fixedPrice,
    required this.collectFromRider,
    required this.moveraPart,
    required this.isFinal,
    this.keyedPrice,
    this.earlierFee,
  });

  /// The full fare keyed as the taximeter's fixed price.
  final Money fixedPrice;

  /// What the rider pays in the car.
  final Money collectFromRider;

  /// "Faktura/kredit Movera".
  final Money moveraPart;

  /// False before boarding (the expected split, may still change: "The
  /// amount is locked when the trip starts."), true from boarding.
  final bool isFinal;

  /// From boarding: the fixed price the driver keyed at boarding, kept on
  /// the server (`keyedPrice`); [fixedPrice] other than it = re-key. Null
  /// before boarding or from an older server.
  final Money? keyedPrice;

  /// An earlier trip's unpaid fee collected in cash OUTSIDE the taximeter
  /// (`earlierFee`, contract `moveraCredit.taximeter.earlierFee`): its own
  /// collect line; never in [fixedPrice]. Null when none.
  final Money? earlierFee;

  /// The Movera part is 0 (weekly cap used up, discount removed at
  /// boarding): the driver collects the full fare, no Movera line.
  bool get noMoveraPart => moveraPart.minorUnits == 0;

  /// The server's object, or null when absent or not a valid split: three
  /// amounts in one currency, none below 0, the two parts not above the
  /// fixed price (collectFromRider + moveraPart + walletPart = fixedPrice).
  static TaximeterSplit? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final fixed = raw['fixedPrice'];
    final collect = raw['collectFromRider'];
    final movera = raw['moveraPart'];
    final isFinal = raw['final'];
    if (fixed is! Map ||
        collect is! Map ||
        movera is! Map ||
        isFinal is! bool) {
      return null;
    }
    try {
      final split = TaximeterSplit(
        fixedPrice: Money.fromJson(Map<String, dynamic>.from(fixed)),
        collectFromRider: Money.fromJson(Map<String, dynamic>.from(collect)),
        moveraPart: Money.fromJson(Map<String, dynamic>.from(movera)),
        isFinal: isFinal,
        keyedPrice: _keyed(raw['keyedPrice']),
        earlierFee: _keyed(raw['earlierFee']),
      );
      final currency = split.fixedPrice.currency;
      if (split.keyedPrice case final keyed? when keyed.currency != currency) {
        return null;
      }
      if (split.earlierFee case final fee?
          when fee.currency != currency || fee.minorUnits < 0) {
        return null;
      }
      if (split.collectFromRider.currency != currency ||
          split.moveraPart.currency != currency ||
          split.collectFromRider.minorUnits < 0 ||
          split.moveraPart.minorUnits < 0 ||
          split.collectFromRider.minorUnits + split.moveraPart.minorUnits >
              split.fixedPrice.minorUnits) {
        return null;
      }
      return split;
    } on FormatException {
      return null;
    }
  }

  static Money? _keyed(Object? raw) {
    if (raw is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(raw));
    } on FormatException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is TaximeterSplit &&
      other.fixedPrice == fixedPrice &&
      other.collectFromRider == collectFromRider &&
      other.moveraPart == moveraPart &&
      other.isFinal == isFinal &&
      other.keyedPrice == keyedPrice &&
      other.earlierFee == earlierFee;

  @override
  int get hashCode => Object.hash(
    fixedPrice,
    collectFromRider,
    moveraPart,
    isFinal,
    keyedPrice,
  );
}

/// What the phone keeps of a trip's taximeter (contract
/// `moveraCredit.taximeter.routeChange` / `.offline`): the fixed price it
/// showed when the split became final (to say "The price has changed. New
/// fixed price in the taximeter: {fare}." when a later fixed price differs)
/// and the latest final split (shown as it is while offline).
class TaximeterMemory {
  TaximeterMemory._();

  static final Map<String, Money> _keyedPrices = {};
  static final Map<String, TaximeterSplit> _lastFinal = {};
  static final Map<String, Money> _acknowledged = {};

  /// Takes in the split the server sent for [tripId] (null: nothing kept).
  static void observe(String tripId, TaximeterSplit? split) {
    if (split == null) return;
    // Second Fable review D1: the first fixed price shown on this trip,
    // final or not (the driver keys it before the trip).
    _keyedPrices.putIfAbsent(tripId, () => split.fixedPrice);
    if (split.isFinal) _lastFinal[tripId] = split;
  }

  /// The latest final split of [tripId], for the offline screens.
  static TaximeterSplit? lastFinal(String tripId) => _lastFinal[tripId];

  /// The new fixed price to key when [split] differs from the one keyed at
  /// boarding (a route change made a new fare version); else null.
  static Money? rekeyTo(String tripId, TaximeterSplit? split) {
    // D1: before boarding too (a route change before the trip).
    if (split == null) return null;
    // The price the driver confirmed he keyed wins; then the server's
    // keyedPrice (survives an app restart); else memory.
    final keyed =
        _acknowledged[tripId] ?? split.keyedPrice ?? _keyedPrices[tripId];
    if (keyed == null) return null;
    return split.fixedPrice == keyed ? null : split.fixedPrice;
  }

  /// The driver confirmed he keyed [fixedPrice] (contract texts.rekeyDone):
  /// the re-key line is gone until the fixed price changes again; this
  /// price wins over the server's keyedPrice.
  static void keyed(String tripId, Money fixedPrice) {
    _keyedPrices[tripId] = fixedPrice;
    _acknowledged[tripId] = fixedPrice;
  }

  /// Forgets a trip (it ended, or for a test).
  static void forget(String tripId) {
    _keyedPrices.remove(tripId);
    _lastFinal.remove(tripId);
    _acknowledged.remove(tripId);
  }

  static void clearForTest() {
    _keyedPrices.clear();
    _lastFinal.clear();
    _acknowledged.clear();
  }
}
