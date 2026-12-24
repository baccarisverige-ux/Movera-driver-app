import 'dart:ui' show Color;

import 'package:movera/core/vehicle/car_catalogue.dart';

/// P3 (driver new design, SPEC-BUILD.md "Points to watch";
/// CAR-PICTURES-AI.md): until there is a picture per model, the driver's car
/// is OUR car of the same kind, tinted to the car's own colour, with the
/// brand logo of its make.
enum CarKind { sedan, van }

/// More than 5 seats = van; unknown seats = sedan.
CarKind carKindFor(int? seats) =>
    seats != null && seats > 5 ? CarKind.van : CarKind.sedan;

/// The white picture of [kind] (the rider app's own car pictures).
String carPictureAsset(CarKind kind) => switch (kind) {
  CarKind.sedan => 'assets/images/cars/car_sedan.webp',
  CarKind.van => 'assets/images/cars/car_van.webp',
};

/// The tint (BlendMode.modulate on the white car: glass, wheels and shadow
/// stay dark) for the colour words the app knows (the words of
/// localizedCarColor, en / sv / fr). White and unknown words: null = the
/// white car as it is.
Color? carTintFor(String? colour) {
  final key = colour?.trim().toLowerCase() ?? '';
  for (final (words, tint) in _tints) {
    if (words.contains(key)) return tint;
  }
  return null;
}

const _tints = <(List<String>, Color)>[
  (['black', 'svart', 'noir'], Color(0xFF2A2C30)),
  (['gray', 'grey', 'grå', 'gris', 'grise'], Color(0xFF9A9DA3)),
  (['silver', 'argent', 'argenté', 'silvrig'], Color(0xFFC9CCD1)),
  (['red', 'röd', 'rouge'], Color(0xFFC8352B)),
  (['blue', 'blå', 'bleu'], Color(0xFF3366B8)),
  (['green', 'grön', 'vert'], Color(0xFF3E8A55)),
  (['yellow', 'gul', 'jaune'], Color(0xFFE8C43A)),
  (['orange'], Color(0xFFE5832E)),
  (['brown', 'brun', 'marron'], Color(0xFF7A5536)),
  (['purple', 'lila', 'violet'], Color(0xFF74519E)),
  (['pink', 'rosa', 'rose'], Color(0xFFE48AAE)),
];

/// The brand logo of [make] (simple-icons 9.21.0, CC0; only the makes of
/// our catalogue that the set has: 31 of 40). Null: no logo, only the name.
/// Brand logos are trademarks: on the lawyer list before release.
String? brandLogoAsset(String? make) {
  final slug = _logos[carKey(make ?? '')];
  return slug == null ? null : 'assets/brands/$slug.svg';
}

const _logos = <String, String>{
  'alfa romeo': 'alfaromeo',
  'audi': 'audi',
  'bmw': 'bmw',
  'chevrolet': 'chevrolet',
  'citroen': 'citroen',
  'dacia': 'dacia',
  'fiat': 'fiat',
  'ford': 'ford',
  'honda': 'honda',
  'hyundai': 'hyundai',
  'jaguar': 'jaguar',
  'jeep': 'jeep',
  'kia': 'kia',
  'land rover': 'landrover',
  'mazda': 'mazda',
  'mercedes benz': 'mercedes',
  'mercedes': 'mercedes',
  'mg': 'mg',
  'mini': 'mini',
  'mitsubishi': 'mitsubishi',
  'nissan': 'nissan',
  'opel': 'opel',
  'peugeot': 'peugeot',
  'renault': 'renault',
  'seat': 'seat',
  'skoda': 'skoda',
  'subaru': 'subaru',
  'suzuki': 'suzuki',
  'tesla': 'tesla',
  'toyota': 'toyota',
  'volkswagen': 'volkswagen',
  'vw': 'volkswagen',
  'volvo': 'volvo',
};
