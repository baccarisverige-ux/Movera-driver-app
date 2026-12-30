import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/l10n/app_localizations.dart';

/// Orbit repair 2026-12-29 (Rules plan/reports/ORBIT-FABLE-CHECK-2026-12-29.md
/// A1; owner 2026-12-29, choice a): the AI in the support chat is called Orbit,
/// one word, the same in Swedish, French and English, as the contract says.
void main() {
  for (final lang in ['sv', 'fr', 'en']) {
    test('the AI is called Orbit in $lang', () {
      expect(lookupAppLocalizations(Locale(lang)).supportAiName, 'Orbit');
    });
  }
  test('the app word is the contract copy\'s name', () {
    final c =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final words = ((c['supportDesk'] as Map)['aiFirst'] as Map)['words'] as Map;
    expect(words['name'], 'Orbit');
  });
}
