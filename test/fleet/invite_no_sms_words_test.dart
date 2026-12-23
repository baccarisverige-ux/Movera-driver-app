// Job 37 (L-INVITE-NO-SMS): production sends no invitation SMS (no SMS
// provider is wired: server invitations.ts / sms.ts keep it as "skipped"), so
// the "Invite a driver" sheet must not promise one, in sv, fr and en.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/l10n/app_localizations.dart';

void main() {
  for (final lang in ['sv', 'fr', 'en']) {
    test('$lang: the invite sheet promises no SMS', () {
      final body = lookupAppLocalizations(Locale(lang)).fleetInviteDriverBody;
      expect(body.toLowerCase(), isNot(contains('sms')));
      expect(body, isNotEmpty);
    });
  }
}
