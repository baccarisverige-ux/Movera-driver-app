import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/privacy/local_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The booked rides whose pop-up on Home this driver answered (× or Match):
/// it does not come again, not even after the app was closed. The ride
/// itself stays in Scheduled rides. Only trip ids are kept, the last [limit],
/// until sign-out.
abstract final class HiddenBookedPopups {
  static const String key = 'home_booked_popups_hidden';
  static const int limit = 100;

  static List<String> _ids = const <String>[];

  /// [load] has run: nothing shows before.
  static bool get loaded => _loaded;
  static bool _loaded = false;

  /// Per driver: another one on this phone still sees the pop-up.
  static String _entry(String tripId) =>
      '${DriverLegal.instance.driverId ?? ''}/$tripId';

  static Future<void> load() async {
    if (_loaded) return;
    try {
      final store = await SharedPreferences.getInstance();
      _ids = [...?store.getStringList(key), ..._ids];
      _giveToOwner(store);
    } catch (_) {
      // Storage off: only this run remembers.
    }
    _loaded = true;
  }

  /// One closed before the driver was read is the driver's who is signed in
  /// on this phone.
  static void _giveToOwner(SharedPreferences store) {
    final owner = store.getString(localDataOwnerKey);
    if (owner == null) return;
    _ids = [for (final id in _ids) id.startsWith('/') ? '$owner$id' : id];
  }

  static bool contains(String tripId) =>
      _ids.contains(_entry(tripId)) ||
      // At app start the driver is not read yet: hidden by anyone here, so
      // one he closed never flashes up again.
      (DriverLegal.instance.driverId == null &&
          _ids.any((entry) => entry.endsWith('/$tripId')));

  static Future<void> add(String tripId) async {
    if (tripId.isEmpty || contains(tripId)) return;
    final ids = [..._ids, _entry(tripId)];
    _ids = ids.length > limit ? ids.sublist(ids.length - limit) : ids;
    try {
      final store = await SharedPreferences.getInstance();
      _giveToOwner(store);
      await store.setStringList(key, _ids);
    } catch (_) {}
  }

  /// Signed out: the next driver starts without them.
  static void clearMemory() => _ids = const <String>[];

  /// Tests: as after the app was closed.
  static void forget() {
    _ids = const <String>[];
    _loaded = false;
  }
}
