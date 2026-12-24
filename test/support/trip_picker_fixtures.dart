import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/history/trip_history.dart';

/// The clock of the trip picker tests and pictures: Thursday 24 Dec 2026,
/// 22:00 local.
final pickerNow = DateTime(2026, 12, 24, 22);

TripHistoryRecord pickerTrip(
  String id,
  DateTime at,
  String dropoff, {
  String fare = '244 kr',
  String category = 'Comfort',
  TripStatus status = TripStatus.completed,
  String pickup = 'Storgatan 12, Södertälje',
}) => TripHistoryRecord(
  tripId: id,
  riderName: 'Ida',
  whenLabel: '',
  pickup: pickup,
  dropoff: dropoff,
  fare: fare,
  category: category,
  completedAt: at,
  status: status,
);

/// Example trips only (the picture's places): three today, four yesterday,
/// two in the week before this one (14 to 20 Dec), one older.
List<TripHistoryRecord> pickerTrips() => [
  pickerTrip(
    'MV-48213',
    DateTime(2026, 12, 24, 21, 14),
    'Centralstationen, Stockholm',
  ),
  pickerTrip(
    'MV-48190',
    DateTime(2026, 12, 24, 18, 40),
    'Karolinska, Solna',
    fare: '189 kr',
    category: 'Economy',
  ),
  pickerTrip(
    'MV-48157',
    DateTime(2026, 12, 24, 16, 5),
    'Arlanda, Terminal 5',
    fare: '412 kr',
    category: 'XL',
  ),
  pickerTrip(
    'MV-47988',
    DateTime(2026, 12, 23, 22, 31),
    'Lina Hage',
    fare: '0 kr',
    status: TripStatus.cancelledByRider,
  ),
  pickerTrip(
    'MV-47941',
    DateTime(2026, 12, 23, 19, 12),
    'Rönninge station',
    fare: '158 kr',
  ),
  pickerTrip(
    'MV-47902',
    DateTime(2026, 12, 23, 15, 47),
    'Storgatan 30',
    fare: '305 kr',
  ),
  pickerTrip(
    'MV-47880',
    DateTime(2026, 12, 23, 13, 20),
    'Södertälje sjukhus',
    fare: '112 kr',
  ),
  pickerTrip(
    'MV-47001',
    DateTime(2026, 12, 16, 9, 5),
    'Kungsgatan 8, Stockholm',
    fare: '99 kr',
  ),
  pickerTrip(
    'MV-46950',
    DateTime(2026, 12, 14, 8, 0),
    'Salem centrum',
    fare: '120 kr',
  ),
  pickerTrip(
    'MV-45000',
    DateTime(2026, 12, 2, 12, 0),
    'Telge Park',
    fare: '80 kr',
  ),
];
