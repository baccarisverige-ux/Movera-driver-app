import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/custom_google_map.dart';

import '_home.dart';

// SPEC-BUILD (owner 24 Dec 01:33): the driver's map is flat: buildings not
// raised and the tilt gesture off; two-finger rotation stays.
void main() {
  testWidgets('Home\'s map: no raised buildings, no tilt, rotation stays', (
    tester,
  ) async {
    await pumpHome(tester, language: 'en');
    final maps = tester.widgetList<CustomGoogleMap>(
      find.byType(CustomGoogleMap),
    );
    expect(maps, isNotEmpty);
    for (final map in maps) {
      expect(map.buildingsEnabled, isFalse);
      expect(map.tiltGesturesEnabled, isFalse);
      expect(map.rotateGesturesEnabled, isTrue);
    }
  });
}
