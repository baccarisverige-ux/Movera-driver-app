import 'package:movera/constants/appassets.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/history/trip_path.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/trip_finish.dart';

// v0.18.226 P1c: moved word for word from history_detail.dart (which exports
// them), so today's page (history_detail_legacy.dart) can use them without
// importing history_detail.dart outside the deferred part.

/// The route of a past ride: the server's path (contract v0.17.0 §25,
/// driven or planned), else the two pins this phone saved, else nothing.
Future<TripPath?> loadPastRidePath(TripHistoryRecord record) async {
  final api = LiveDriverServices.instance?.api;
  final fromServer = api == null
      ? null
      : await LiveTripPath(api: api).load(record.tripId);
  if (fromServer != null) return fromServer;
  final pickup = record.pickupPoint;
  final dropoff = record.dropoffPoint;
  return pickup != null && dropoff != null
      ? TripPath.pinsOnly(pickup, dropoff)
      : null;
}

/// v0.18.10 (owner G8 item 1): a tip the rider gave after the driver left
/// the finished screen: the server's receipt (`GET /driver/trips/{id}/
/// receipt`) has it. Null without a live build, a tip or an answer.
Future<String?> loadPastRideTip(TripHistoryRecord record) async {
  final api = LiveDriverServices.instance?.api;
  if (api == null) return null;
  try {
    final receipt = await api.get(
      '/api/v1/driver/trips/${Uri.encodeComponent(record.tripId)}/receipt',
    );
    return TripTipInfo.tryParse(receipt['tip'])?.amount.formatted;
  } catch (_) {
    return null;
  }
}

/// The Movera line icon of a ride category (the Preferences grid's icons);
/// the car for a category admin added.
String rideCategoryIcon(String category) =>
    switch (category.trim().toLowerCase()) {
      'movera' || 'economy' => AppAssets.rideMovera,
      'comfort' => AppAssets.rideComfort,
      'premium' => AppAssets.ridePremium,
      'priority' => AppAssets.ridePriority,
      'xl' || 'movera xl' => AppAssets.rideXl,
      'electric' => AppAssets.rideElectric,
      'pet' || 'movera pet' => AppAssets.ridePet,
      'booster seat' || 'child_seat' => AppAssets.rideBooster,
      _ => AppAssets.solarCar,
    };
