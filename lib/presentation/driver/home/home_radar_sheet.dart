part of 'home.dart';

/// The Radar trips on Home (owner 24 Dec): the front trip's sheet stands on
/// the phone's bottom edge, over the dock and the round radar button, the
/// next two as edges behind it. What the offers do stays in
/// home_offer_radar.dart.
extension _HomeRadarSheet on _DriverHomeState {
  /// The Radar trips are on screen.
  bool get _radarSheetUp =>
      _mainPanelPosition <= 0.04 &&
      _outsideRadarOffer == null &&
      _radarHomeOffers.isNotEmpty;

  /// The round buttons on the map and beside the island: away while an
  /// Exclusive offer, Radar trips or a booked ride's sheet are up.
  bool get _mapButtonsShown =>
      _exclusive.shown == null &&
      !_radarSheetUp &&
      !_HomeReservation(this)._reservationOnDock;

  Widget _radarSheetLayer() {
    if (!_radarSheetUp) {
      return const SizedBox.shrink(
        key: ValueKey<String>('radar-home-deck-away'),
      );
    }
    return Positioned(
      key: const ValueKey<String>('radar-home-deck-slot'),
      left: 0,
      right: 0,
      bottom: 0,
      // On web the interceptor keeps pointers off the map view.
      child: PointerInterceptor(
        child: GestureDetector(
          key: const ValueKey<String>('radar-home-deck-guard'),
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: (_) {},
          child: _HomeOfferRoute(this)._measureOfferCard(
            ConstrainedBox(
              constraints: BoxConstraints(
                // The interceptor loosens the width on the iPhone and the
                // web: the sheet keeps the whole width there too.
                minWidth: double.infinity,
                // Leaves the top island and some map above the sheet.
                maxHeight: math.max(
                  240.0,
                  MediaQuery.sizeOf(context).height - _homeTop - 96,
                ),
              ),
              child: RadarDeckRise(
                child: _HomeOfferRadar(this)._buildRadarOffersTray(),
              ),
            ),
            (height) => _HomeOfferRoute(this)._offerCardMeasured(deck: height),
          ),
        ),
      ),
    );
  }
}
