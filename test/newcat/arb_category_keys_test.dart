import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

/// Rules plan/NEWCAT-STEPS-S1.md DRIVER-1 + section F (owner 2026-12-09
/// "Add now"): the driver labels of the new categories Wheelchair, Booster
/// seat (the existing child_seat extra, section E: no new key), Pet,
/// Premium Electric, Women for women, Courier and Transport, in sv, en and
/// fr. Labels only: no screen change; new rows are normal categories the
/// admin turns on per country.
const _keys = [
  'categoryWheelchair',
  'categoryBoosterSeatForChildren',
  'categoryPet',
  'categoryPremiumElectric',
  'categoryWomenForWomen',
  'categoryCourier',
  'categoryTransport',
];

void main() {
  test('arb_category_keys: every new label in sv, en and fr', () {
    for (final lang in ['en', 'sv', 'fr']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
              as Map<String, dynamic>;
      for (final key in _keys) {
        expect(arb[key], isA<String>(), reason: '$key $lang');
        expect((arb[key] as String).trim(), isNotEmpty, reason: '$key $lang');
      }
    }
  });

  test('the new category ids have driver labels; old ids keep theirs '
      '(Rule 21: keys stay, child_seat is still Booster Seat)', () {
    expect(CategoryCatalog.labelOf('wheelchair'), 'Wheelchair');
    expect(CategoryCatalog.labelOf('premium_electric'), 'Premium Electric');
    expect(CategoryCatalog.labelOf('women_for_women'), 'Women for women');
    expect(CategoryCatalog.labelOf('courier'), 'Courier');
    expect(CategoryCatalog.labelOf('transport'), 'Transport');
    expect(CategoryCatalog.labelOf('child_seat'), 'Booster Seat');
    expect(CategoryCatalog.labelOf('pet'), 'Movera Pet');
    expect(CategoryCatalog.idForLabel('Courier'), 'courier');
    // The seed every app must know is unchanged (new rows come from the
    // admin catalog).
    expect(CategoryCatalog.seed, hasLength(8));
  });

  test('the screens show the new names in the driver\'s language', () {
    expect(categoryNameText('Wheelchair'), tr.categoryWheelchair);
    expect(categoryNameText('Premium Electric'), tr.categoryPremiumElectric);
    expect(categoryNameText('Women for women'), tr.categoryWomenForWomen);
    expect(categoryNameText('Courier'), tr.categoryCourier);
    expect(categoryNameText('Transport'), tr.categoryTransport);
    expect(categoryNameText('Pet'), tr.categoryPet);
    expect(tr.categoryBoosterSeatForChildren, 'Booster seat for children');
    // Brand names stay as they are.
    expect(categoryNameText('Movera Pet'), 'Movera Pet');
  });
}
