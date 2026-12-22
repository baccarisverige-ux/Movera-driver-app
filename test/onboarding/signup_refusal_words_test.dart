// Order M22 (LIVE-7, sign-up fields). The server refuses the sign-up
// details with six reasons the app did not name (step 1, red). Owner
// answer 2026-12-22 20:20 UTC: words only for the two that can really
// come; the other four are shown never to come, because the app's own
// check stops them first or the driver never makes that call.
// Server: movera-server src/drivers/onboarding.ts :283, :296, :307, :312,
// :583, :588.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/signup/signup_checklist_screen.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';

ApiError _refused(String reason) => ApiError(
  code: 'invalid_request',
  reason: reason,
  message: 'x',
  statusCode: 400,
);

void main() {
  tearDown(() => DriverAppTexts.language = 'en');

  const words = {
    'field_required': {
      'en': 'Fill in every required field.',
      'sv': 'Fyll i alla obligatoriska fält.',
      'fr': 'Remplissez tous les champs obligatoires.',
    },
    'invalid_address': {
      'en': 'Check the address. A part is missing or too long.',
      'sv': 'Kontrollera adressen. En del saknas eller är för lång.',
      'fr': "Vérifiez l'adresse. Une partie manque ou est trop longue.",
    },
  };
  for (final MapEntry(key: reason, value: byLanguage) in words.entries) {
    for (final MapEntry(key: language, value: sentence) in byLanguage.entries) {
      test('M22: 400 $reason says its sentence ($language)', () {
        DriverAppTexts.language = language;
        expect(signupSendError(_refused(reason)), sentence);
      });
    }
  }

  test('M22: invalid_personal_number never comes: the app sends only a '
      'number that passes the same date and checksum, with its date', () {
    // The server's three checks (onboarding.ts:305-307): YYYYMMDD-XXXX,
    // the date of birth is the number's, and the Luhn checksum.
    expect(normalizePersonalNumber('19850312-1232'), isNull); // checksum
    expect(normalizePersonalNumber('19851312-1231'), isNull); // no month 13
    expect(normalizePersonalNumber('19850230-1234'), isNull); // no 30 Feb
    expect(normalizePersonalNumber('8503121231'), isNull); // 10 digits
    final sent = normalizePersonalNumber('198503121231')!;
    expect(RegExp(r'^\d{8}-\d{4}$').hasMatch(sent), isTrue);
    expect(dateOfPersonalNumber(sent), '1985-03-12');
  });

  test('M22: invalid_taxi_license_number never comes: the details screen '
      'checks the very pattern the server checks', () {
    // movera-server onboarding.ts:311, the `u` (unicode) pattern.
    const server = r'^[\p{L}\p{N}][\p{L}\p{N} -]{0,29}$';
    final screen = File(
      'lib/presentation/driver/signup/signup_info_screen.dart',
    ).readAsStringSync();
    expect(screen, contains("r'$server',\n            unicode: true,"));
  });

  test('M22: fleet_address_missing and fleet_vat_missing never come: they '
      "answer only the admin's fleet approval, and the app calls no /admin "
      'path', () {
    final calls = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final line in f.readAsLinesSync())
            if (RegExp(r'''['"/]admin/''').hasMatch(line) &&
                !line.trimLeft().startsWith('import') &&
                !line.trimLeft().startsWith('export'))
              '${f.path}: $line',
    ];
    expect(calls, isEmpty);
  });
}
