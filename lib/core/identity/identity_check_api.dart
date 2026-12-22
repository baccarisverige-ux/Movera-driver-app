import 'package:flutter/foundation.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/identity/head_turns.dart';

/// One started check (`IdentitySessionStarted`).
@immutable
class IdentitySession {
  const IdentitySession({required this.id, required this.steps});

  final String id;

  /// The turns, in the server's random order.
  final List<String> steps;
}

/// One picture and what it shows (`IdentityFrameLabel`). Memory only.
typedef IdentityFrame = ({String label, Uint8List jpeg});

/// The driver's two calls of the identity check (movera-server
/// `docs/contract-notes/identity-check.md`, job 33).
class IdentityCheckApi {
  const IdentityCheckApi(this._api);

  static const sessionsPath = '/api/v1/driver/identity/sessions';

  /// `driverOnboarding.identityCheck.challengeSeconds`.
  static const time = Duration(seconds: 60);

  /// `driverOnboarding.identityCheck.frames.maxBytes`.
  static const maxFrameBytes = 204800;

  final ApiClient _api;

  Future<IdentitySession> start() async {
    final json = await _api.post(sessionsPath);
    final id = json['sessionId'];
    final steps = json['steps'];
    if (id is! String ||
        id.isEmpty ||
        steps is! List ||
        steps.isEmpty ||
        !steps.every(HeadTurns.words.contains)) {
      throw const ApiError(
        code: 'bad_response',
        message: 'The check could not be read.',
      );
    }
    return IdentitySession(id: id, steps: steps.cast<String>());
  }

  /// `IdentityResult`: `ready`, `retry` or `sent_to_support`. Sent again
  /// with the same [key], the server answers the same. Without an
  /// [attestation] the server sends the scan to support.
  Future<String> finish(
    IdentitySession session,
    List<IdentityFrame> frames, {
    required String key,
    String? attestation,
  }) async {
    final json = await _api.postFiles(
      '$sessionsPath/${Uri.encodeComponent(session.id)}/finish',
      fields: {'attestation': ?attestation},
      files: [
        for (final frame in frames)
          (
            field: frame.label,
            bytes: frame.jpeg,
            fileName: '${frame.label}.jpg',
            mediaType: 'image/jpeg',
          ),
      ],
      idempotencyKey: key,
      timeout: const Duration(seconds: 60),
    );
    return json['result'] is String ? json['result'] as String : '';
  }
}
