import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/vehicle/car_look.dart';
import 'package:movera/widgets/car_picture.dart';

/// P3 (SPEC-BUILD.md "Points to watch", CAR-PICTURES-AI.md): our car
/// picture in the car's own colour (a tint of the white car; colour words
/// the app knows, else white) and kind (more than 5 seats = van); the brand
/// logo by the car's make from simple-icons 9.21.0, only the makes of our
/// catalogue; no logo = only the name.
void main() {
  test('kind: more than 5 seats is a van, else a sedan; unknown = sedan', () {
    expect(carKindFor(4), CarKind.sedan);
    expect(carKindFor(5), CarKind.sedan);
    expect(carKindFor(6), CarKind.van);
    expect(carKindFor(8), CarKind.van);
    expect(carKindFor(null), CarKind.sedan);
  });

  test(
    'tint: the colour words the app knows, in en/sv/fr; else none (white)',
    () {
      expect(carTintFor('Black'), carTintFor('svart'));
      expect(carTintFor('noir'), isNotNull);
      expect(carTintFor('Grey'), carTintFor('gris'));
      expect(carTintFor('Silver'), isNotNull);
      expect(carTintFor('blå'), carTintFor('blue'));
      expect(carTintFor('White'), isNull);
      expect(carTintFor('vit'), isNull);
      expect(carTintFor('Pärlemor'), isNull);
      expect(carTintFor(''), isNull);
      expect(carTintFor(null), isNull);
    },
  );

  const withLogo = [
    'Alfa Romeo',
    'Audi',
    'BMW',
    'Chevrolet',
    'Citroën',
    'Dacia',
    'Fiat',
    'Ford',
    'Honda',
    'Hyundai',
    'Jaguar',
    'Jeep',
    'Kia',
    'Land Rover',
    'Mazda',
    'Mercedes-Benz',
    'MG',
    'MINI',
    'Mitsubishi',
    'Nissan',
    'Opel',
    'Peugeot',
    'Renault',
    'SEAT',
    'Škoda',
    'Subaru',
    'Suzuki',
    'Tesla',
    'Toyota',
    'Volkswagen',
    'Volvo',
  ];
  const withoutLogo = [
    'BYD',
    'Cupra',
    'DS',
    'Geely',
    'Lexus',
    'Lynk & Co',
    'Polestar',
    'SsangYong',
    'XPeng',
  ];

  test('logo: the 31 catalogue makes in simple-icons have one, on disk', () {
    for (final make in withLogo) {
      final asset = brandLogoAsset(make);
      expect(asset, isNotNull, reason: make);
      expect(File(asset!).existsSync(), isTrue, reason: asset);
    }
    expect(brandLogoAsset('mercedes-benz'), brandLogoAsset('Mercedes-Benz'));
    expect(brandLogoAsset('skoda'), brandLogoAsset('Škoda'));
    expect(brandLogoAsset('VW'), brandLogoAsset('Volkswagen'));
  });

  test('logo: the other 9 makes, typed makes and empty have none', () {
    for (final make in [...withoutLogo, 'Annat märke', '', null]) {
      expect(brandLogoAsset(make), isNull, reason: '$make');
    }
  });

  testWidgets('CarPicture: van for 8 seats, tinted black; white has no tint', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            CarPicture(key: ValueKey('a'), colour: 'Svart', seats: 8),
            CarPicture(key: ValueKey('b'), colour: 'White', seats: 4),
          ],
        ),
      ),
    );
    Image imageIn(String k) => t.widget<Image>(
      find.descendant(
        of: find.byKey(ValueKey(k)),
        matching: find.byType(Image),
      ),
    );
    expect(
      (imageIn('a').image as AssetImage).assetName,
      carPictureAsset(CarKind.van),
    );
    expect(imageIn('a').color, carTintFor('black'));
    expect(imageIn('a').colorBlendMode, BlendMode.modulate);
    expect(
      (imageIn('b').image as AssetImage).assetName,
      carPictureAsset(CarKind.sedan),
    );
    expect(imageIn('b').color, isNull);
  });

  testWidgets('BrandLogo: Toyota draws its logo; BYD draws nothing', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            BrandLogo(key: ValueKey('t'), make: 'Toyota'),
            BrandLogo(key: ValueKey('b'), make: 'BYD'),
          ],
        ),
      ),
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('t')),
        matching: find.byType(SvgPicture),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('b')),
        matching: find.byType(SvgPicture),
      ),
      findsNothing,
    );
  });
}
