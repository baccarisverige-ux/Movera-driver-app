/// Contract v0.18.286 (`contract.json#bookLater.driver.start`): true for an
/// accepted booked ride ([trip], a `TripProjection`) the server keeps for
/// later: taken before its search starts (`reservation.dispatchAt`). It
/// waits in Scheduled rides and only Start begins it. Read at the server's
/// time (`updatedAt`), so a wrong phone clock changes nothing, and a ride
/// kept once stays kept until its status moves.
///
/// Not `reservation.mustBeOnlineAt`: it stays on a ride a driver gave back.
bool keptForLater(Map<dynamic, dynamic>? trip) {
  final reservation = trip?['reservation'];
  if (trip == null ||
      trip['kind'] != 'scheduled' ||
      trip['status'] != 'accepted' ||
      reservation is! Map ||
      reservation['mode'] != 'list') {
    return false;
  }
  DateTime? at(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
  final searchAt = at(reservation['dispatchAt']);
  return searchAt != null &&
      searchAt.isAfter(at(trip['updatedAt']) ?? DateTime.now());
}
