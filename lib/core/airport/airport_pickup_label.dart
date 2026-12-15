// AIRPORT-TERMINAL (contract v0.18.224, airportPickup.driver): a pickup the
// rider set at an airport terminal point carries `airportLabel`, for example
// "CDG · Terminal 2F". The driver sees it on the offer, trip and pickup
// cards. It is put first so a one-line card never cuts it off.

/// The pickup text a card shows: "CDG · Terminal 2F · <address>" when the
/// place carries an airport label, otherwise the address unchanged.
String withAirportLabel(String address, Object? place) {
  final label = place is Map ? place['airportLabel'] : null;
  if (label is! String || label.trim().isEmpty) return address;
  final clean = label.trim();
  if (address.trim().isEmpty) return clean;
  if (address.contains(clean)) return address;
  return '$clean · $address';
}
