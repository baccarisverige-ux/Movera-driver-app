// Row L-SMALL-WORDS, driver half (small jobs, owner 2026-12-23 "Give all
// small jobs to account 3"): French writes a no-break space before ":", so
// that the colon never starts a new line alone. The rider app has it
// already. A colon between two numbers or two placeholders (a time) has none.
// The contract's own words stay word for word (a change there is a contract
// version, release order step 1): they are listed below.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Texts that are the contract's words, word for word, with an ordinary space.
const _contractWords = {
  'csDriverReasonLine',
  'feeKindNoShow',
  'g7StopPrice',
  'g8TipGot',
  'headToYourPickupTimePickup',
  'legalMapDataSourcesBody',
  'nextBookedRideAt',
  'nextTripAfterThis',
  'payErrPayoutGoesToFleet',
  'payoutNextPayout',
  'remDocumentExpiring',
  'taximeterCollect',
  'taximeterEarlierFee',
  'taximeterFixed',
  'taximeterMoveraPart',
  'taximeterRekey',
  'waitingPausedAtStop',
  'waitingPausedAway',
  'walletNextPayout',
};

void main() {
  test('every French driver text has a no-break space before ":"', () {
    final wrong = <String>[];
    final files = Directory('lib/l10n/parts')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.fr.arb'))
        .toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      final texts = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      texts.forEach((key, value) {
        if (key.startsWith('@') || value is! String) return;
        if (_contractWords.contains(key)) return;
        if (value.contains('http')) return;
        for (
          var i = value.indexOf(':');
          i >= 0;
          i = value.indexOf(':', i + 1)
        ) {
          final before = i > 0 ? value[i - 1] : '';
          final after = i + 1 < value.length ? value[i + 1] : '';
          final time =
              (RegExp(r'\d').hasMatch(before) &&
                  RegExp(r'\d').hasMatch(after)) ||
              (before == '}' && after == '{');
          if (time || before == '\u00a0' || before == '\u202f') continue;
          wrong.add('$key: ${value.substring(i < 20 ? 0 : i - 20, i + 1)}');
        }
      });
    }
    expect(wrong, isEmpty, reason: '${wrong.length} texts');
  });
}
