/// The waybill's "To" after a route change: the stops on the way, then the
/// drop-off ("Fridhemsplan → Brommaplan").
String waybillRouteLabel(String dropoff, List<String> stops) =>
    stops.isEmpty ? dropoff : [...stops, dropoff].join(' → ');

/// The places of a [waybillRouteLabel]: the stops, then the drop-off.
List<String> waybillRoutePlaces(String label) => label.split(' → ');
