/// The driver's cleaning fee claim (owner decisions 185 to 188, row J23b):
/// after a finished ride the driver sends photos of the dirty car and the
/// cleaning cost, at most the zone's highest amount, within a time after
/// the ride. Support checks it, the customer may answer; the driver gets
/// all of what the customer pays. Charging stays switched off on the server.
///
/// Contract 0.18.258 is not frozen yet. The names here are the app's own;
/// only [CleaningClaimService] talks to the server, so the frozen names go
/// in there alone. Until then [FakeCleaningClaimService] stands in and the
/// page is not linked from anywhere.
library;

import 'dart:typed_data';

import 'package:movera/core/money/money.dart';

/// One photo as the picker hands it over (already shrunk).
typedef CleaningPhoto = ({Uint8List bytes, String fileName, String mediaType});

/// Where a sent claim stands, as the driver sees it.
enum CleaningClaimState {
  /// Sent; support has not checked it yet.
  sent,

  /// Support said yes; the customer is asked.
  approved,

  /// The money is the driver's.
  paid,

  /// Support said no.
  refused,
}

/// A claim the driver has sent.
class CleaningClaim {
  const CleaningClaim({
    required this.id,
    required this.amount,
    required this.photoCount,
    required this.state,
  });

  final String id;
  final Money amount;
  final int photoCount;
  final CleaningClaimState state;
}

/// What the page needs for one ride: the highest amount, the step of the
/// amount, until when the driver may ask, and a claim already sent.
class CleaningClaimStart {
  const CleaningClaimStart({
    required this.maxAmount,
    required this.step,
    required this.askUntil,
    this.claim,
  });

  /// The zone's highest cleaning amount (2,000 kr, 150 EUR).
  final Money maxAmount;

  /// The amount moves in steps of this (10 kr, 1 EUR).
  final Money step;

  /// The end of the time to ask (24 hours after the ride by default).
  final DateTime askUntil;

  /// One claim per ride: when it is there the page shows where it stands.
  final CleaningClaim? claim;
}

/// The server side of the claim. Tests and the not yet linked page use
/// [FakeCleaningClaimService].
abstract class CleaningClaimService {
  /// The highest amount, the time to ask, and a claim already sent.
  Future<CleaningClaimStart> start(String tripId);

  /// Sends one photo; answers its id. Same way as a document photo:
  /// shrunk by the picker, 60 s to answer.
  Future<String> uploadPhoto(String tripId, CleaningPhoto photo);

  /// Sends the claim. [idempotencyKey] is the same for every try of one
  /// tap, so a retry never makes a second claim.
  Future<CleaningClaim> send({
    required String tripId,
    required Money amount,
    required List<String> photoIds,
    required String idempotencyKey,
  });
}

/// Stands in for the server until contract 0.18.258 is frozen.
class FakeCleaningClaimService implements CleaningClaimService {
  FakeCleaningClaimService({
    Money? maxAmount,
    Money? step,
    DateTime? askUntil,
    this.claim,
    DateTime Function()? now,
  }) : maxAmount = maxAmount ?? Money.units(2000, currency: 'SEK'),
       step = step ?? Money.units(10, currency: 'SEK'),
       _askUntil = askUntil,
       _now = now ?? DateTime.now;

  final Money maxAmount;
  final Money step;
  final DateTime? _askUntil;
  final DateTime Function() _now;

  /// The claim the fake answers [start] with; [send] sets it.
  CleaningClaim? claim;

  /// Set by a test: the next upload or send fails once.
  bool failNextUpload = false;
  bool failNextSend = false;

  final List<CleaningPhoto> uploaded = [];

  /// The key of every try of [send], failed ones included.
  final List<String> sendKeys = [];
  final List<({Money amount, List<String> photoIds, String key})> sent = [];

  @override
  Future<CleaningClaimStart> start(String tripId) async => CleaningClaimStart(
    maxAmount: maxAmount,
    step: step,
    askUntil: _askUntil ?? _now().add(const Duration(hours: 24)),
    claim: claim,
  );

  @override
  Future<String> uploadPhoto(String tripId, CleaningPhoto photo) async {
    if (failNextUpload) {
      failNextUpload = false;
      throw StateError('upload failed');
    }
    uploaded.add(photo);
    return 'photo-${uploaded.length}';
  }

  @override
  Future<CleaningClaim> send({
    required String tripId,
    required Money amount,
    required List<String> photoIds,
    required String idempotencyKey,
  }) async {
    sendKeys.add(idempotencyKey);
    if (failNextSend) {
      failNextSend = false;
      throw StateError('send failed');
    }
    sent.add((amount: amount, photoIds: photoIds, key: idempotencyKey));
    return claim ??= CleaningClaim(
      id: 'claim-1',
      amount: amount,
      photoCount: photoIds.length,
      state: CleaningClaimState.sent,
    );
  }
}
