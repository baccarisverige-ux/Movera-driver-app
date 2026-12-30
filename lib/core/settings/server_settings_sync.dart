import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/storage/local_write_session.dart';
import 'package:movera/core/vehicle/ride_categories.dart';

/// BASE B13 (contract v0.18.26 §47, `contract.json#phoneDataToServer`; owner
/// 2026-11-03 "Phone-only data: Yes, all to server"): Ride preferences and
/// Emergency contacts are kept on the server, not only on this phone.
///
/// [SettingsRepository] asks this for the two sections it covers:
/// `categories` (`GET|PUT /driver/preferences`, the switched-off categories;
/// the server then stops sending them) and `contacts`
/// (`GET|PUT /driver/emergency-contacts`). The phone copy stays as the
/// offline fallback. When the server never had the section (`updatedAt`
/// null), the phone's own values are uploaded once.
abstract class RemoteSettings {
  bool handles(String section);

  /// The server's values for [section] in the phone's format. [local] is the
  /// phone copy: uploaded when the server has never saved this section.
  Future<Map<String, dynamic>> read(String section, Map<String, dynamic> local);

  Future<void> save(String section, Map<String, dynamic> values);
}

class ServerSettingsSync implements RemoteSettings {
  ServerSettingsSync({
    required ApiClient api,
    Future<bool> Function()? signedIn,
  }) : _api = api,
       _signedIn = signedIn;

  final ApiClient _api;

  /// Contract `auth.beforeSignIn`: no signed-in call without a session; the
  /// phone copy is used until then.
  final Future<bool> Function()? _signedIn;

  static const categoriesSection = DriverCategoryChoice.section;
  static const contactsSection = 'contacts';
  static const _preferences = '/api/v1/driver/preferences';
  static const _contacts = '/api/v1/driver/emergency-contacts';

  /// The local session in which the server's contacts were last read.
  int? _contactsReadIn;

  /// W1-17: a contacts save replaces the server's whole list, so it goes out
  /// only once that list was read in this session.
  bool mayReplace(String section) =>
      section != contactsSection ||
      _contactsReadIn == LocalWriteSession.generation;

  @override
  bool handles(String section) =>
      section == categoriesSection || section == contactsSection;

  @override
  Future<Map<String, dynamic>> read(
    String section,
    Map<String, dynamic> local,
  ) async {
    if (_signedIn != null && !await _signedIn()) return local;
    final path = section == categoriesSection ? _preferences : _contacts;
    final session = LocalWriteSession.generation;
    final answer = await _api.get(path);
    if (section == contactsSection) _contactsReadIn = session;
    if (answer['updatedAt'] == null) {
      // Never saved on the server: the phone's choice goes up once.
      if (local.isNotEmpty) await save(section, local);
      return local;
    }
    return section == categoriesSection
        ? {'selected': selectedFromOff(_strings(answer['categoriesOff']))}
        : {'rows': rowsFromItems(answer['items'])};
  }

  @override
  Future<void> save(String section, Map<String, dynamic> values) async {
    if (!mayReplace(section)) {
      throw StateError('The server list was not read in this session');
    }
    if (section == categoriesSection) {
      await _api.put(
        _preferences,
        body: {'categoriesOff': offFromSelected(values['selected'])},
      );
    } else {
      await _api.put(_contacts, body: {'items': itemsFromRows(values['rows'])});
    }
  }

  /// Contract 0.18.346: the driver's saved offer sound as the server
  /// answers it (`DriverPreferences.offerSoundId`): an id, null (none
  /// saved), or [absent] (an older server). Signed out: [absent], no call.
  static const Object absent = Object();
  Future<Object?> readOfferSound() async {
    if (_signedIn != null && !await _signedIn()) return absent;
    final answer = await _api.get(_preferences);
    return answer.containsKey('offerSoundId') ? answer['offerSoundId'] : absent;
  }

  /// Saves the offer sound ([id]; null = back to the start sound). The PUT
  /// must carry categoriesOff: the server's own, read first, so the Ride
  /// preferences never change here; the phone's ([phoneOff]) when the
  /// server never saved any (the one-time upload). Signed out: false, no
  /// call.
  Future<bool> saveOfferSound(String? id, List<String> phoneOff) async {
    if (_signedIn != null && !await _signedIn()) return false;
    final answer = await _api.get(_preferences);
    await _api.put(
      _preferences,
      body: {
        'categoriesOff': answer['updatedAt'] == null
            ? phoneOff
            : _strings(answer['categoriesOff']),
        'offerSoundId': id,
      },
    );
    return true;
  }

  static List<String> _strings(Object? value) => value is List
      ? [
          for (final v in value)
            if (v is String) v,
        ]
      : const <String>[];

  /// The phone's `selected` list (indexed by [DriverCategoryAccess.all]) as
  /// the category ids switched off.
  static List<String> offFromSelected(Object? selected) {
    if (selected is! List) return const <String>[];
    const all = DriverCategoryAccess.all;
    final off = <String>{};
    for (var i = 0; i < selected.length && i < all.length; i++) {
      if (selected[i] != false) continue;
      final id = CategoryCatalog.idForLabel(all[i]);
      if (id != null) off.add(id);
    }
    return off.toList();
  }

  /// The server's switched-off ids as the phone's `selected` list.
  static List<bool> selectedFromOff(List<String> off) => [
    for (final name in DriverCategoryAccess.all)
      !off.contains(CategoryCatalog.idForLabel(name)),
  ];

  static String _digits(String phone) =>
      phone.replaceAll(RegExp(r'[\s()-]'), '');

  /// The phone's contact rows as `EmergencyContact`s (112 is built in and
  /// never stored).
  static List<Map<String, String>> itemsFromRows(Object? rows) => [
    if (rows is List)
      for (final row in rows)
        if (row is Map &&
            row['name'] is String &&
            row['phone'] is String &&
            _digits(row['phone'] as String) != '112' &&
            RegExp(
              r'^\+?[0-9]{3,15}$',
            ).hasMatch(_digits(row['phone'] as String)))
          {
            'name': (row['name'] as String).trim(),
            'phone': _digits(row['phone'] as String),
            if (row['relation'] is String &&
                (row['relation'] as String).trim().isNotEmpty)
              'relation': (row['relation'] as String).trim(),
          },
  ];

  static List<Map<String, String>> rowsFromItems(Object? items) => [
    if (items is List)
      for (final item in items)
        if (item is Map && item['name'] is String && item['phone'] is String)
          {
            'name': item['name'] as String,
            'phone': item['phone'] as String,
            if (item['relation'] is String)
              'relation': item['relation'] as String,
          },
  ];
}
