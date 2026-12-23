import 'package:movera/core/api/api_client.dart';

/// v0.18.178 (contract.json#carCatalogue): the car makes and models the
/// driver picks from on Lägg till bil / Lägg till fordon. A help to pick:
/// make/model are always the stored strings; makeId/modelId null means the
/// driver typed it (Annat). Loaded once per app run from
/// `GET /driver/car-catalogue`; when it cannot be read the fields stay plain
/// text and a car can always be added.
class CarOption {
  const CarOption(this.id, this.name);

  final String id;
  final String name;
}

class CarMake extends CarOption {
  const CarMake(super.id, super.name, this.models);

  final List<CarOption> models;
}

class CarCatalogue {
  const CarCatalogue({
    required this.version,
    required this.attribution,
    required this.makes,
  });

  final int version;
  final String attribution;
  final List<CarMake> makes;

  static CarCatalogue fromJson(Map<String, dynamic> json) {
    final makes = <CarMake>[];
    for (final m in (json['makes'] as List? ?? const [])) {
      if (m is! Map) continue;
      final id = m['makeId'], name = m['name'];
      if (id is! String || name is! String) continue;
      makes.add(
        CarMake(id, name, [
          for (final d in (m['models'] as List? ?? const []))
            if (d is Map && d['modelId'] is String && d['name'] is String)
              CarOption(d['modelId'] as String, d['name'] as String),
        ]),
      );
    }
    return CarCatalogue(
      version: (json['version'] as num?)?.toInt() ?? 0,
      attribution: json['attribution'] as String? ?? '',
      makes: makes,
    );
  }

  CarMake? makeById(String? id) {
    if (id == null) return null;
    for (final m in makes) {
      if (m.id == id) return m;
    }
    return null;
  }
}

/// Case- and accent-insensitive key: "skoda" finds "Škoda" (same rule as
/// the server's name_key).
String carKey(String text) {
  const from = 'àáâãäåāăąçćčďèéêëēėęěìíîïīįłñńňòóôõöøōőřśšşťùúûüūůűųýÿžźżæœß';
  const to = 'aaaaaaaaacccdeeeeeeeeiiiiiilnnnoooooooorsssttuuuuuuuuyyzzzæœß';
  final out = StringBuffer();
  for (final ch in text.replaceAll('+', ' plus ').toLowerCase().split('')) {
    final i = from.indexOf(ch);
    out.write(i < 0 ? ch : to[i]);
  }
  return out.toString().replaceAll(RegExp(r'[^a-z0-9æœß]+'), ' ').trim();
}

/// The rows whose name holds the search (all when it is empty), in order.
List<T> filterCars<T extends CarOption>(List<T> options, String query) {
  final key = carKey(query);
  if (key.isEmpty) return options;
  return [
    for (final o in options)
      if (carKey(o.name).contains(key)) o,
  ];
}

/// One read per app run; failures are not cached (next screen tries again).
class CarCatalogueStore {
  CarCatalogueStore._();

  static final instance = CarCatalogueStore._();
  static const path = '/api/v1/driver/car-catalogue';

  CarCatalogue? _cached;
  Future<CarCatalogue?>? _loading;

  CarCatalogue? get cached => _cached;

  /// The server refused an id of this list (`unknown_make`,
  /// `unknown_model`): the list is old; the next [load] reads it again.
  void forget() {
    _cached = null;
    _loading = null;
  }

  /// Tests only.
  void reset([CarCatalogue? value]) {
    _cached = value;
    _loading = null;
  }

  Future<CarCatalogue?> load(ApiClient api) {
    final have = _cached;
    if (have != null) return Future.value(have);
    return _loading ??= () async {
      try {
        final c = CarCatalogue.fromJson(await api.get(path));
        if (c.makes.isEmpty) return null;
        return _cached = c;
      } catch (_) {
        return null;
      } finally {
        _loading = null;
      }
    }();
  }
}
