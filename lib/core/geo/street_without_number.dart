import 'package:movera/core/geo/compact_address.dart';

/// A past trip's place as the server gives it to the driver (owner
/// 2026-12-16, movera-server `maskedAddress`): the street without its house
/// number, and the town. For a place only this phone knows; a place the
/// server has masked already stays as it is.
String streetWithoutNumber(String address) {
  final parts = <String>[];
  for (final raw in compactAddress(address).split(',')) {
    final part = _words(raw.trim().replaceFirst(_postalFirst, ''));
    if (part.isNotEmpty) parts.add(part);
  }
  return parts.join(', ');
}

/// "151 72 Södertälje", "75001 Paris".
final _postalFirst = RegExp(
  r'^(?:(?:[A-Z]{1,2}[-\s]?)?\d{3}\s?\d{2}\s+|\d{4,5}\s+)',
);

/// E4, A6, D906: a road, not a house.
final _road = RegExp(r'^[A-Z]{1,3}\d{1,4}$');
final _digit = RegExp(r'\d');
final _bis = RegExp(r'^(?:bis|ter|quater)$', caseSensitive: false);

/// The word and the number after it ("lgh 1101", "nr 5").
const _labels = {
  'lgh', 'lgh.', 'lägenhet', 'apt', 'apt.', 'appt', 'appt.', 'apartment', //
  'porte', 'bâtiment', 'bat', 'bât.',
  'n°', 'nº', 'no', 'no.', 'nr', 'nr.', 'num', 'num.',
};

/// "Avenue du 8 Mai 1945" is a name.
const _months = {
  'januari', 'februari', 'mars', 'april', 'maj', 'juni', 'juli', 'augusti', //
  'september', 'oktober', 'november', 'december', 'janvier', 'février',
  'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre',
  'novembre', 'décembre', 'january', 'february', 'march', 'may', 'june',
  'july', 'august', 'october',
};

String _words(String part) {
  final words = part.split(RegExp(r'\s+'));
  final kept = <String>[];
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    final next = i + 1 < words.length ? words[i + 1] : '';
    final before = i > 0 ? words[i - 1] : '';
    if (_labels.contains(word.toLowerCase()) && _digit.hasMatch(next)) {
      i++;
      continue;
    }
    if (_bis.hasMatch(word) && _digit.hasMatch(before)) continue;
    if (_digit.hasMatch(word) &&
        !_road.hasMatch(word) &&
        !(word.length <= 2 && _months.contains(next.toLowerCase())) &&
        !(word.length == 4 && _months.contains(before.toLowerCase()))) {
      continue;
    }
    kept.add(word);
  }
  return kept.join(' ');
}
