import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Job 33: the iPhone's camera question names the face scan, in the app's
/// three languages (Fable 2, 2026-12-22: "right as written").
void main() {
  const texts = {
    'en':
        'Movera Driver uses the camera for the vehicle and document photos you choose to attach, and for the short face scan that verifies your identity.',
    'fr':
        "Movera Driver utilise l'appareil photo pour les photos de véhicule et de documents que vous choisissez de joindre, et pour le court scan du visage qui vérifie votre identité.",
    'sv':
        'Movera Driver använder kameran för de fordons- och dokumentfoton du väljer att bifoga och för den korta ansiktsskanningen som bekräftar din identitet.',
  };

  for (final MapEntry(key: code, value: text) in texts.entries) {
    test('$code camera text', () {
      expect(
        File('ios/Runner/$code.lproj/InfoPlist.strings').readAsStringSync(),
        contains('"NSCameraUsageDescription" = "$text";'),
      );
    });
  }

  test('Info.plist has the English text', () {
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      matches(
        '<key>NSCameraUsageDescription</key>\\s*'
        '<string>${RegExp.escape(texts['en']!)}</string>',
      ),
    );
  });
}
