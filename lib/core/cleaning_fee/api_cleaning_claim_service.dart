/// The cleaning claim against the server (contract.json#cleaningClaims,
/// driver part, v0.18.259; copied as 0.18.262).
library;

import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/onboarding/document_upload.dart';

class ApiCleaningClaimService implements CleaningClaimService {
  ApiCleaningClaimService(this._api);

  final ApiClient _api;

  static String path(String tripId) =>
      '/api/v1/driver/trips/${Uri.encodeComponent(tripId)}/cleaning-claim';

  /// The refusals the page words itself (too late, already asked); every
  /// other refusal reads "Could not send".
  static const _ownWords = {'cleaning_claim_too_late', 'cleaning_claim_exists'};

  @override
  Future<CleaningClaimStart> start(String tripId) async {
    final answer = CleaningClaimStart.tryParse(await _api.get(path(tripId)));
    if (answer == null) {
      throw const FormatException('DriverCleaningClaimView');
    }
    return answer;
  }

  @override
  Future<CleaningClaim> send({
    required String tripId,
    required Money amount,
    required String words,
    required List<CleaningPhoto> photos,
    required String idempotencyKey,
  }) async {
    final Map<String, dynamic> answer;
    try {
      answer = await _api.postMultipartFiles(
        path(tripId),
        fields: {'amountMinor': '${amount.minorUnits}', 'words': words},
        fileField: 'photos',
        files: photos,
        idempotencyKey: idempotencyKey,
        // As a document photo: a slow upload is waited for up to 60 s.
        timeout: DocumentUploadPolicy.timeout,
      );
    } on ApiError catch (error) {
      final reason = error.reason;
      if (reason != null && _ownWords.contains(reason)) {
        throw CleaningClaimRefused(reason);
      }
      rethrow;
    }
    final claim = CleaningClaim.tryParse(answer);
    if (claim == null) throw const FormatException('CleaningClaim');
    return claim;
  }
}
