import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/logging/driver_log.dart';

/// The driver's trips for Support: this phone's own and the server's newest
/// page, so a new phone has them too. The server's row wins, as in Ride
/// history (its places are masked). Never throws: a driver whose trips
/// cannot be read still writes to Movera.
Future<List<TripHistoryRecord>> supportTrips({
  Future<List<TripHistoryRecord>> Function()? phone,
  Future<List<TripHistoryRecord>> Function()? server,
  Duration wait = const Duration(seconds: 5),
}) async {
  Future<List<TripHistoryRecord>> read(
    Future<List<TripHistoryRecord>> Function() from,
  ) async {
    try {
      return await from().timeout(wait);
    } catch (error) {
      DriverLog.warn('Support trips not read: ${DriverLog.scrub(error)}');
      return const [];
    }
  }

  final (own, live) = await (
    read(phone ?? PrefsTripHistoryRepository().list),
    read(server ?? _serverPage),
  ).wait;
  return LiveTripHistory.merge(server: live, phone: own);
}

Future<List<TripHistoryRecord>> _serverPage() async {
  final history = LiveDriverServices.instance?.tripHistory;
  if (history == null) return const [];
  return (await history.page(limit: 50)).items;
}
