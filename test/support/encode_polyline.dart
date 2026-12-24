import 'package:movera/core/geo/geo_point.dart';

/// Google's encoded polyline of [points].
String encodePolyline(List<GeoPoint> points) {
  final out = StringBuffer();
  var lat = 0, lng = 0;
  void value(int v) {
    var x = v < 0 ? ~(v << 1) : v << 1;
    while (x >= 0x20) {
      out.writeCharCode((0x20 | (x & 0x1f)) + 63);
      x >>= 5;
    }
    out.writeCharCode(x + 63);
  }

  for (final p in points) {
    final la = (p.latitude * 1e5).round(), ln = (p.longitude * 1e5).round();
    value(la - lat);
    value(ln - lng);
    (lat, lng) = (la, ln);
  }
  return out.toString();
}
