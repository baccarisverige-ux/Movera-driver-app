// Order M22 step 1 (LIVE-7, sign-up fields): the server refuses sign-up
// details and the fleet's own page with six reasons the driver app never
// names, so the driver reads only the general sentence. One test per
// reason: RED ON PURPOSE (proof only; the words are step 2).
// Server: movera-server src/drivers/onboarding.ts :283, :296, :307, :312,
// :583, :588. App: lib/core/account/account_error_message.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/api/api_error.dart';

void main() {
  const general = 'GENERAL SENTENCE';
  const reasons = {
    'field_required': ('invalid_request', 400),
    'invalid_address': ('invalid_request', 400),
    'invalid_personal_number': ('invalid_request', 400),
    'invalid_taxi_license_number': ('invalid_request', 400),
    'fleet_address_missing': ('invalid_transition', 409),
    'fleet_vat_missing': ('invalid_transition', 409),
  };
  for (final MapEntry(key: reason, value: (code, status)) in reasons.entries) {
    test('M22: $reason has its own sentence, not the general one', () {
      final said = accountErrorMessage(
        ApiError(code: code, reason: reason, message: 'x', statusCode: status),
        fallback: general,
      );
      expect(said, isNot(general), reason: '$reason reads the general one');
    });
  }
}
