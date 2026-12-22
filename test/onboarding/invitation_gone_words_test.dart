import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/content/driver_app_texts.dart';

/// An invitation that was answered, taken back or is gone said "try again".
void main() {
  tearDown(DriverAppTexts.reset);

  for (final (language, words) in const [
    ('en', 'This invitation is no longer open.'),
    ('sv', 'Inbjudan är inte längre öppen.'),
    ('fr', 'Cette invitation n’est plus ouverte.'),
  ]) {
    test(language, () {
      DriverAppTexts.language = language;
      String said(String code, String reason, int status) =>
          accountErrorMessage(
            ApiError(
              code: code,
              reason: reason,
              message: 'x',
              statusCode: status,
            ),
            fallback: 'try again',
          );
      expect(said('invalid_transition', 'invitation_closed', 409), words);
      expect(said('not_found', 'invitation_not_found', 404), words);
    });
  }
}
