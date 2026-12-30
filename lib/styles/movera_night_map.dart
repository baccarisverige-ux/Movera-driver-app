import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../widgets/driver_route_style.dart';
import '../widgets/movera_page_style.dart';
import '../widgets/offer_route_line.dart';

/// Dark mode G3: what changes on a map by night, besides its style. Every
/// map draws through CustomGoogleMap, which sends its lines through
/// [lines] when the app is dark; the callers keep their day colours, so
/// nothing that reads a line's colour changes. Every colour is a PROPOSAL.
abstract final class MoveraNightMap {
  /// The route's far end by night: the Movera dark (#12201C) cannot be
  /// seen on the night land, so the line runs from the Movera green to the
  /// lighter Movera green (#8ADBA3, the offer motion's own green).
  static final Color routeEnd = MoveraTokens.dark.routeFar;

  /// The straight estimate by night: the dark text grey at 50 %.
  static final Color approximate = MoveraTokens.dark.textMuted.withValues(
    alpha: .5,
  );

  /// The offer line by night: light grey (dark textSoft) on a dark edge.
  static final Color offerInk = MoveraTokens.dark.textSoft;
  static final Color offerEdge = MoveraTokens.dark.surface;

  /// The route colour at [t] by night (0 = pickup, 1 = destination).
  static Color at(double t) =>
      Color.lerp(DriverRouteStyle.pickupColor, routeEnd, t.clamp(0, 1))!;

  static final Map<Color, Color> _byDay = {
    for (var s = 0; s < DriverRouteStyle.gradientSteps; s++)
      DriverRouteStyle.gradientColors[s]: at(
        (s + 0.5) / DriverRouteStyle.gradientSteps,
      ),
    DriverRouteStyle.color: at(0.5),
    DriverRouteStyle.destinationColor: routeEnd,
    DriverRouteStyle.approximateColor: approximate,
    OfferRouteLine.ink: offerInk,
    OfferRouteLine.edge: offerEdge,
  };

  /// [colour] by night: a day route colour turns to its night one; every
  /// other colour (the greens, the offer motion) stays.
  static Color line(Color colour) => _byDay[colour] ?? colour;

  /// [day] with every line in its night colour.
  static Set<Polyline> lines(Set<Polyline> day) => {
    for (final l in day)
      _byDay.containsKey(l.color) ? l.copyWith(colorParam: line(l.color)) : l,
  };
}
