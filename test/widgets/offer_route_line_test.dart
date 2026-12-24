import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/widgets/driver_route_style.dart';
import 'package:movera/widgets/offer_route_line.dart';

// R14-2 / owner round 4: the offer line's motion is a bright band in the
// route's own colours flowing pickup → drop-off; nothing white.
void main() {
  OfferLinePhase at(int ms) =>
      OfferRouteLine.phaseAt(Duration(milliseconds: ms));

  test('the band runs pickup → drop-off over 2 s, then the line rests', () {
    expect(at(0).resting, isFalse);
    expect(at(0).front, -OfferRouteLine.band / 2, reason: 'enters from before');
    // Half-way through the 2 s run (ease-in-out: exactly half).
    expect(at(1000).front, closeTo(0.5, 1e-9));
    expect(at(1999).front, closeTo(1 + OfferRouteLine.band / 2, 0.01));
    expect(at(2000).resting, isTrue);
    expect(at(2500).resting, isTrue);
    // Repeats every 2.6 s.
    expect(at(2600 + 1000), at(1000));
    expect(OfferRouteLine.cycle.inMilliseconds, 2600);
  });

  test('the band is the bright shade of the line colour, fading to the dark '
      'line at both ends; nothing white', () {
    const route = [GeoPoint(59.30, 18.00), GeoPoint(59.40, 18.00)];
    final lines = OfferRouteLine.flow(route, at(1000)).toList()
      ..sort(
        (a, b) => a.points.first.latitude.compareTo(b.points.first.latitude),
      );
    expect(lines, hasLength(OfferRouteLine.bandSteps));
    // Centred on the middle of the route, 26 % long.
    expect(lines.first.points.first.latitude, closeTo(59.337, 1e-3));
    expect(lines.last.points.last.latitude, closeTo(59.363, 1e-3));
    expect(lines.map(OfferRouteLine.isBand), everyElement(isTrue));
    final middle = lines[OfferRouteLine.bandSteps ~/ 2];
    final end = lines.first;
    // The middle is near the bright shade, the ends near the dark line.
    expect(
      (middle.color.g - DriverRouteStyle.lightAt(0.5).g).abs(),
      lessThan(0.03),
    );
    expect(end.color.g, lessThan(middle.color.g));
    // As bright at its ends as before (a fifth of the way), now from the
    // near-black line.
    final fifth = Color.lerp(
      OfferRouteLine.ink,
      DriverRouteStyle.lightAt(0.383),
      0.19,
    )!;
    expect((end.color.g - fifth.g).abs(), lessThan(0.01));
    for (final line in lines) {
      expect(line.color, isNot(const Color(0xFFFFFFFF)));
      expect(line.color.a, 1.0);
      expect(line.zIndex, greaterThan(2));
    }
    // At rest there is no band; entering, only the part on the route.
    expect(OfferRouteLine.flow(route, at(2300)), isEmpty);
    expect(OfferRouteLine.flow(route, at(0)), isEmpty, reason: 'not in yet');
    final entering = OfferRouteLine.flow(route, at(600));
    expect(entering.length, inInclusiveRange(1, OfferRouteLine.bandSteps - 1));
    for (final line in entering) {
      expect(line.points.first.latitude, greaterThanOrEqualTo(59.30));
    }
  });

  test('the line is near-black over a white edge, 6 / 8 px and 3 more', () {
    final lines = OfferRouteLine.polylines(const [
      LatLng(59.3, 18.0),
      LatLng(59.35, 18.001),
      LatLng(59.4, 18.0),
    ]);
    expect(lines, hasLength(2));
    final core = lines.singleWhere(OfferRouteLine.isCore);
    final edge = lines.singleWhere(OfferRouteLine.isEdge);
    expect(core.polylineId.value, OfferRouteLine.coreId);
    expect(core.color, const Color(0xFF22262B));
    expect(core.width, 6);
    expect(edge.color, const Color(0xFFFFFFFF));
    expect(edge.width, 9);
    expect(edge.points, core.points);
    expect(edge.zIndex, lessThan(core.zIndex));
    for (final line in lines) {
      expect(line.startCap, Cap.roundCap);
      expect(line.endCap, Cap.roundCap);
      expect(line.jointType, JointType.round);
    }
    // R15-8: 6 on every offer zoom, 8 only close up; band and edge follow.
    const route = [GeoPoint(59.30, 18.00), GeoPoint(59.40, 18.00)];
    for (final (zoom, width) in [(10.0, 6), (12.0, 6), (14.0, 6), (16.0, 8)]) {
      final sized = OfferRouteLine.sized({
        ...lines,
        ...OfferRouteLine.flow(route, at(1000)),
      }, zoom);
      for (final line in sized) {
        expect(
          line.width,
          OfferRouteLine.isEdge(line) ? width + 3 : width,
          reason: 'zoom $zoom ${line.polylineId}',
        );
      }
      expect(
        OfferRouteLine.flow(route, at(1000), zoom: zoom).first.width,
        width,
      );
    }
  });
}
