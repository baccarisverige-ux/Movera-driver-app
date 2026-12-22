import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/l10n/app_localizations.dart';

/// Contract v0.10.4 §20: the app shows the shared status words
/// (contracts/contract.json#statusWords), never its own. Fails when an ARB
/// word differs from the contract (run tool/gen_status_words.py).
void main() {
  final contract =
      jsonDecode(File('contracts/contract.json').readAsStringSync())
          as Map<String, dynamic>;
  final families =
      (contract['statusWords'] as Map<String, dynamic>)['families']
          as Map<String, dynamic>;
  // The app claims 0.18.233 (ApiClient.contractVersion), the copy is
  // 0.18.245: the words in force for the claim are the ones the copy keeps
  // word for word under textsBefore0_18_245 (Rule 21), so those are used.
  if (_before(ApiClient.contractVersion, '0.18.245')) {
    final old = contract['textsBefore0_18_245'] as Map<String, dynamic>;
    for (final entry in old.entries) {
      final path = entry.key.split('.');
      if (path.length != 5 || path[0] != 'statusWords') continue;
      ((families[path[2]] as Map<String, dynamic>)[path[3]]
              as Map<String, dynamic>)[path[4]] =
          entry.value;
    }
  }
  // Every Swedish text the app ships (data, read once like the contract).
  final svWords =
      (jsonDecode(File('lib/l10n/app_sv.arb').readAsStringSync())
              as Map<String, dynamic>)
          .values
          .whereType<String>()
          .toList();

  for (final lang in const ['sv', 'fr', 'en']) {
    test('$lang status words equal contract.json#statusWords', () {
      final l = lookupAppLocalizations(Locale(lang));
      for (final family in statusWordFamilies.keys) {
        final codes = (families[family] as Map<String, dynamic>);
        expect(
          statusWordFamilies[family],
          codes.keys.toList(),
          reason: '$family codes',
        );
        for (final entry in codes.entries) {
          final word = (entry.value as Map<String, dynamic>)[lang];
          expect(
            statusWord(l, family, entry.key),
            word,
            reason: '$lang $family.${entry.key}',
          );
        }
      }
      expect(statusWord(l, 'tripStatus', 'no_such_code'), isNull);
      expect(statusWord(l, 'no_such_family', 'completed'), isNull);
    });
  }

  test('owner words: Slutförd / Terminée, Resenär never Passagerare', () {
    final sv = lookupAppLocalizations(const Locale('sv'));
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(statusWord(sv, 'tripStatus', 'completed'), 'Slutförd');
    expect(statusWord(fr, 'tripStatus', 'completed'), 'Terminée');
    expect(
      statusWord(sv, 'driverAccountStatus', 'on_hold'),
      'Väntar på granskning',
    );
    expect(
      statusWord(fr, 'driverAccountStatus', 'on_hold'),
      'En cours de validation',
    );
    expect(statusWord(sv, 'documentStatus', 'needed'), 'Krävs');
    expect(statusWord(sv, 'documentStatus', 'rejected'), 'Avslaget');
    for (final word in svWords) {
      expect(word.toLowerCase().contains('passagerare'), isFalse, reason: word);
    }
  });
}

/// [version] is older than [than] ("0.18.233" < "0.18.245").
bool _before(String version, String than) {
  final a = version.split('.').map(int.parse).toList();
  final b = than.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] < b[i];
  }
  return false;
}
