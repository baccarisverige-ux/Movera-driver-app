/// The driver's cleaning fee claim (owner decisions 185 to 188, row J23b;
/// contract.json#cleaningClaims, v0.18.259, copied as 0.18.262): after a
/// finished ride the driver sends photos of the dirty car, a few words and
/// the cleaning cost, at most the zone's highest amount, within the zone's
/// time after the ride. Support approves or refuses it, the customer may
/// answer; the driver gets all of what the customer pays. Nothing is ever
/// charged by itself, and both zone switches are OFF by default.
library;

import 'dart:typed_data';

import 'package:movera/core/money/money.dart';

/// One photo as the picker hands it over (already shrunk).
typedef CleaningPhoto = ({Uint8List bytes, String fileName, String mediaType});

/// CleaningClaim.state.
enum CleaningClaimState {
  /// The driver asked; it waits for support.
  asked,

  /// Support approved an amount; it waits for the customer.
  approved,

  /// Support refused (final).
  refused,

  /// The customer paid in the app (final).
  paid,

  /// The customer said "I don't agree"; back to support.
  disagreed,

  /// No answer by answerBy; back to support.
  noAnswer,

  /// Support decided the claim stands, with an amount.
  upheld,

  /// A state this app does not know yet (a newer server).
  unknown;

  static CleaningClaimState parse(Object? wire) => switch (wire) {
    'asked' => asked,
    'approved' => approved,
    'refused' => refused,
    'paid' => paid,
    'disagreed' => disagreed,
    'no_answer' => noAnswer,
    'upheld' => upheld,
    _ => unknown,
  };

  /// Support has looked at it and kept it (it may still change hands).
  bool get supportApproved =>
      this == approved ||
      this == paid ||
      this == disagreed ||
      this == noAnswer ||
      this == upheld;
}

/// A claim the driver has sent (CleaningClaim, the driver's view).
class CleaningClaim {
  const CleaningClaim({
    required this.id,
    required this.state,
    required this.amountAsked,
    this.amountApproved,
    this.answerBy,
  });

  final String id;
  final CleaningClaimState state;
  final Money amountAsked;

  /// What support approved; the amount the page shows once there is one.
  final Money? amountApproved;
  final DateTime? answerBy;

  Money get amount => amountApproved ?? amountAsked;

  /// Null when a field the page needs is missing or not readable.
  static CleaningClaim? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final id = json['claimId'];
    final asked = _money(json['amountAsked']);
    if (id is! String || id.isEmpty || asked == null) return null;
    return CleaningClaim(
      id: id,
      state: CleaningClaimState.parse(json['state']),
      amountAsked: asked,
      amountApproved: _money(json['amountApproved']),
      answerBy: _time(json['answerBy']),
    );
  }
}

/// DriverCleaningClaimView: may the driver ask, until when, the highest
/// amount, and a claim already sent.
class CleaningClaimStart {
  const CleaningClaimStart({
    required this.canAsk,
    required this.maxAmount,
    this.askUntil,
    this.claim,
  });

  /// The zone's switch is on, the trip is completed, askUntil has not
  /// passed and there is no claim yet.
  final bool canAsk;

  /// The highest amount for the trip's currency (2,000 kr, 150 EUR).
  final Money maxAmount;

  /// The end of the time to ask (the trip's end + the zone's hours).
  final DateTime? askUntil;

  /// One claim per trip: when it is there the page shows where it stands.
  final CleaningClaim? claim;

  /// The page and its link show: the driver may ask, or has asked.
  bool get shown => canAsk || claim != null;

  /// The amount moves in whole units, about 200 steps to the highest
  /// (10 kr of 2,000 kr; 1 EUR of 150 EUR). The contract names no step.
  int get stepMinor {
    final unit = Money.exponents[maxAmount.currency] == 3 ? 1000 : 100;
    final raw = maxAmount.minorUnits ~/ 200;
    final whole = (raw / unit).round() * unit;
    return whole < unit ? unit : whole;
  }

  static CleaningClaimStart? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final max = _money(json['maxAmount']);
    if (max == null) return null;
    return CleaningClaimStart(
      canAsk: json['canAsk'] == true,
      maxAmount: max,
      askUntil: _time(json['askUntil']),
      claim: CleaningClaim.tryParse(json['claim']),
    );
  }
}

/// A refusal the page words on its own; [reason] is the server's.
class CleaningClaimRefused implements Exception {
  const CleaningClaimRefused(this.reason);

  final String reason;

  bool get tooLate => reason == 'cleaning_claim_too_late';
  bool get exists => reason == 'cleaning_claim_exists';
}

/// The server side of the claim (ApiCleaningClaimService); tests use
/// [FakeCleaningClaimService].
abstract class CleaningClaimService {
  /// GET /driver/trips/{tripId}/cleaning-claim.
  Future<CleaningClaimStart> start(String tripId);

  /// POST /driver/trips/{tripId}/cleaning-claim (multipart): the amount,
  /// the words and 1 to 4 photos, all at once. [idempotencyKey] is the same
  /// for every try of one tap, so a retry never makes a second claim.
  /// Throws [CleaningClaimRefused] for a refusal with a reason.
  Future<CleaningClaim> send({
    required String tripId,
    required Money amount,
    required String words,
    required List<CleaningPhoto> photos,
    required String idempotencyKey,
  });
}

/// Stands in for the server in tests.
class FakeCleaningClaimService implements CleaningClaimService {
  FakeCleaningClaimService({
    Money? maxAmount,
    DateTime? askUntil,
    this.canAsk = true,
    this.claim,
    DateTime Function()? now,
  }) : maxAmount = maxAmount ?? Money.units(2000, currency: 'SEK'),
       _askUntil = askUntil,
       _now = now ?? DateTime.now;

  final Money maxAmount;
  final DateTime? _askUntil;
  final DateTime Function() _now;
  bool canAsk;

  /// The claim the fake answers [start] with; [send] sets it.
  CleaningClaim? claim;

  /// Set by a test: the next send fails once (no answer), or is refused.
  bool failNextSend = false;
  String? refuseNextSend;

  /// The key of every try of [send], failed ones included.
  final List<String> sendKeys = [];
  final List<
    ({Money amount, String words, List<CleaningPhoto> photos, String key})
  >
  sent = [];

  @override
  Future<CleaningClaimStart> start(String tripId) async => CleaningClaimStart(
    canAsk: canAsk && claim == null,
    maxAmount: maxAmount,
    askUntil: _askUntil ?? _now().add(const Duration(hours: 24)),
    claim: claim,
  );

  @override
  Future<CleaningClaim> send({
    required String tripId,
    required Money amount,
    required String words,
    required List<CleaningPhoto> photos,
    required String idempotencyKey,
  }) async {
    sendKeys.add(idempotencyKey);
    if (failNextSend) {
      failNextSend = false;
      throw StateError('no answer');
    }
    if (refuseNextSend case final reason?) {
      refuseNextSend = null;
      throw CleaningClaimRefused(reason);
    }
    sent.add((
      amount: amount,
      words: words,
      photos: photos,
      key: idempotencyKey,
    ));
    return claim ??= CleaningClaim(
      id: 'cln_1',
      state: CleaningClaimState.asked,
      amountAsked: amount,
    );
  }
}

Money? _money(Object? raw) {
  if (raw is! Map) return null;
  try {
    return Money.fromJson(Map<String, dynamic>.from(raw));
  } catch (_) {
    return null;
  }
}

DateTime? _time(Object? raw) =>
    raw is String ? DateTime.tryParse(raw)?.toLocal() : null;
