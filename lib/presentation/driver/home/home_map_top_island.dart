part of 'home.dart';

// Split from home_map_sheet.dart (rule 25, job 9): the top island and the
// map dim / radar layer / inactive dock builders. Same code, no change.
extension _HomeMapTopIsland on _DriverHomeState {
  /// The top of Home (owner 2026-12-23): a round menu button on the left, a
  /// round destination search button on the right, both always in place,
  /// and the nearly white island alone in the middle. The earnings are
  /// hidden until tapped; messages grow the island up to the buttons.
  Widget _buildTopIsland(double viewportWidth) {
    // At launch the island is small, then grows; a message widens it.
    // R10-7: with no message passing, a hold keeps its reason on the
    // island.
    final hold = _islandMessage == null && _islandWake >= 2
        ? _HomeAccount(this)._islandHold()
        : null;
    final message = _islandMessage ?? hold;
    final maxWidth = HomeIslandLook.widest(viewportWidth);
    final rest = math.min(HomeIslandLook.width, maxWidth);
    // A reservation request up: calendar and "Today 06:35 · Reservation".
    final reservation =
        message == null && _HomeReservation(this)._reservationOnDock
        ? DigitalReservationFace.whenOf(
            _reservation.request!,
            ScheduledClock.instance.now(),
          )
        : null;
    // An Exclusive offer up: check and "Exclusive · Pickup 4 min".
    final exclusive =
        message == null &&
            reservation == null &&
            _HomeExclusive(this)._exclusiveOnIsland
        ? _exclusive.shown!.pickupMinutes
        : null;
    // D4 (owner 2026-11-13 "Show \"No connection\""): online with the
    // offer feed down for more than 10 s, the island says "No connection"
    // until the feed is back. A passing message, an offer or a
    // reservation to answer goes first; menu and search stay.
    final feedDown =
        _noFeed.sync(_isOnline && _driverSession.activeTripId == null) &&
            message == null &&
            reservation == null &&
            exclusive == null &&
            _islandWake >= 2
        ? HomeIslandNotices.offerFeedDown
        : null;
    // Radar offers open (owner N1, live test 2026-10-26): the middle
    // says "1 offer · radar" and opens the full-screen radar; the menu
    // and the search keep their own jobs. It stays while offers remain
    // and leaves on its own when none is left.
    final radarOffers =
        message == null &&
            reservation == null &&
            exclusive == null &&
            feedDown == null &&
            _isOnline &&
            _radarHomeOffers.isNotEmpty
        ? _HomeOfferRadar(this)._radarTripTotal()
        : 0;
    final radar = radarOffers > 0;
    // Destination mode: pin and "Centralplan 15 · 35 min", menu kept.
    final destination =
        message == null &&
        reservation == null &&
        exclusive == null &&
        feedDown == null &&
        !radar &&
        _destinationModeActive;
    // R13-1: online on Home with no offer and no trip, the island says
    // "Finding trips" and now and then a short message. A message passing
    // (e.g. "Radar online") goes first.
    final waitingShown = _islandWaiting.sync(_waitingForTrips);
    final waitingTip = _islandWaiting.tip;
    final waiting =
        waitingShown &&
        message == null &&
        reservation == null &&
        exclusive == null &&
        feedDown == null &&
        !radar &&
        !destination;
    final waitingTitle = waitingTip?.title ?? DigitalWaitingFace.findingTitle;
    // The island is as wide as its words need, never taller, and never
    // reaches the two buttons.
    double around(double words, {bool messageFace = false}) =>
        (words + 2 * HomeIslandLook.ends + 4)
            .clamp(
              messageFace
                  ? math.min(HomeIslandLook.messageWidth, maxWidth)
                  : rest,
              maxWidth,
            )
            .toDouble();
    final double width;
    if (feedDown != null) {
      width = around(
        HomeMessageFace.widthFor(context, feedDown.title),
        messageFace: true,
      );
    } else if (message != null) {
      width = around(
        HomeMessageFace.widthFor(
          context,
          message.title,
          tappable: hold != null,
        ),
        messageFace: true,
      );
    } else if (reservation != null) {
      width = around(DigitalReservationFace.widthFor(context, reservation));
    } else if (exclusive != null) {
      width = around(DigitalExclusiveFace.widthFor(context, exclusive));
    } else if (radar) {
      width = around(DigitalRadarOffersFace.widthFor(context, radarOffers));
    } else if (waiting) {
      width = around(
        DigitalWaitingFace.widthFor(
          context,
          waitingTitle,
          dots: waitingTip == null,
        ),
      );
    } else if (destination) {
      width = around(
        DigitalDestinationFace.widthFor(
          context,
          _destinationShortLabel,
          _destinationEta,
        ),
      );
    } else {
      width = _islandWake >= 1 ? rest : 72;
    }
    const buttonInset = HomeIslandLook.side - HomeIslandLook.slop;
    return SizedBox(
      width: viewportWidth,
      height:
          HomeIslandLook.above + HomeIslandLook.height + HomeIslandLook.slop,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          PointerInterceptor(
            child: Listener(
              // Any touch on the island: normal behaviour at once (R13-1).
              onPointerDown: (_) => _islandWaiting.touch(),
              child: HomeIslandShell(
                width: width,
                // Radar offers put a ring around it.
                offers:
                    _isOnline &&
                    (_hasRideOffers || _radarHomeOffers.isNotEmpty),
                touch: (island) => ExcludeSemantics(
                  excluding:
                      message == null &&
                      reservation == null &&
                      exclusive == null &&
                      feedDown == null &&
                      !radar &&
                      !waiting &&
                      !destination &&
                      _islandWake < 2,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragEnd: (details) {
                      if (_islandFace == _IslandFace.history &&
                          (details.primaryVelocity ?? 0).abs() > 80) {
                        _openRideHistoryFromIsland();
                      }
                    },
                    child: InkWell(
                      key: const ValueKey<String>('last-trip-launcher'),
                      splashFactory: NoSplash.splashFactory,
                      highlightColor: Colors.transparent,
                      onTap: hold != null
                          ? hold.onTap
                          : message != null
                          ? () => _onIslandMessageTap(message)
                          : reservation != null ||
                                exclusive != null ||
                                feedDown != null
                          ? null
                          : radar
                          ? _openRideOffers
                          : destination
                          ? _openDestinationDetails
                          : _onIslandEarningsTap,
                      // Online, the island is the top of the Radar: holding
                      // it asks "Go offline?" (Q19), unless an offer is up.
                      // Offline, holding it goes straight to Ride history.
                      onLongPress: reservation != null || exclusive != null
                          ? null
                          : _isOnline
                          // One haptic: going offline plays its own
                          // (follow-up 2026-11-26).
                          ? () => unawaited(_confirmGoOffline())
                          : message != null || destination
                          ? null
                          : () {
                              HapticFeedback.mediumImpact();
                              _openRideHistoryFromIsland();
                            },
                      child: island,
                    ),
                  ),
                ),
                child: HomeFaceSwitcher(
                  width: width,
                  child: hold != null
                      ? _islandMessageView(hold, width: width, hold: true)
                      : message != null
                      ? _islandMessageView(message, width: width)
                      : feedDown != null
                      ? _islandFeedDownView(feedDown, width)
                      : reservation != null
                      ? DigitalReservationFace(
                          key: const ValueKey<String>(
                            'island-reservation-face',
                          ),
                          when: reservation,
                        )
                      : exclusive != null
                      ? DigitalExclusiveFace(
                          key: const ValueKey<String>('island-exclusive-face'),
                          pickupMinutes: exclusive,
                        )
                      : radar
                      ? DigitalRadarOffersFace(
                          key: const ValueKey<String>(
                            'island-radar-offers-face',
                          ),
                          count: radarOffers,
                        )
                      : waiting
                      ? (waitingTip == null
                            ? const DigitalWaitingFace.finding(
                                key: ValueKey<String>('island-finding'),
                              )
                            : DigitalWaitingFace(
                                key: ValueKey<String>(
                                  'island-tip-${waitingTip.id}',
                                ),
                                title: waitingTip.title,
                                picture: islandTipPicture(waitingTip.look),
                              ))
                      : destination
                      ? DigitalDestinationFace(
                          key: const ValueKey<String>(
                            'island-destination-face',
                          ),
                          place: _destinationShortLabel,
                          eta: _destinationEta,
                        )
                      : _islandWake >= 2
                      ? _islandFaceView()
                      : const SizedBox(key: ValueKey<String>('island-asleep')),
                ),
              ),
            ),
          ),
          Positioned(
            left: buttonInset,
            bottom: 0,
            child: PointerInterceptor(
              child: Builder(
                builder: (context) => Tooltip(
                  message: tr.menu,
                  child: HomeTopButton(
                    onTap: () => Scaffold.of(context).openDrawer(),
                    child: const HomeMenuIcon(),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: buttonInset,
            bottom: 0,
            child: PointerInterceptor(
              child: Tooltip(
                message: tr.searchDestination,
                child: HomeTopButton(
                  tapKey: const ValueKey<String>('destination-mode-open'),
                  // Decision 4: greyed while a Match or Accept is with
                  // dispatch; the mode cannot change until it is answered.
                  onTap: _HomeOfferRules(this)._claimInFlight
                      ? null
                      : _openDestinationModePicker,
                  child: Opacity(
                    opacity: _HomeOfferRules(this)._claimInFlight ? 0.4 : 1,
                    child: const HomeSearchIcon(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// D4: "No connection" while the offer feed stays down; one face for
  /// the whole outage (no replay of the switch on every build).
  Widget _islandFeedDownView(IslandMessage line, double width) {
    return HomeMessageFace(
      key: const ValueKey<String>('island-offer-feed-down'),
      title: line.title,
      picture: HomeIslandLook.pictureOf(line),
      islandWidth: width,
    );
  }

  /// The short messages the app has facts for; in the demo, all of them.
  List<IslandWaitingTip> _waitingTips() {
    final dispatch = _dispatch;
    final signals = _ownsDispatch && dispatch is DemoDispatchRepository
        ? IslandWaitingSignals.demo(_adminHomeConfig)
        : IslandWaitingSignals.fromHome(
            _adminHomeConfig,
            now: ScheduledClock.instance.now(),
            // Contract v0.7.2 §17: inside a surge zone or within 3 km.
            boostNearby: nearSurgeZone(
              GeoPoint(_driverPosition.latitude, _driverPosition.longitude),
              _surgeMap?.zones ?? const [],
            ),
            // G4-F6: "Peak hours start at" the real start of an event.
            liveEvents: DriverEvents.instance.visible(),
            // Fix job 9 (§60): his real place in an airport queue.
            airportQueuePlace: AirportQueue.instance.place,
          );
    return signals.tips();
  }

  /// The map darkens a little as the sheet rises over it.
  Widget _homeMapDim() {
    return IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: _panelSlidePosition,
        builder: (context, position, _) => position <= 0.001
            ? const SizedBox.shrink()
            : ColoredBox(
                key: const ValueKey<String>('home-map-dim'),
                color: const Color(
                  0xFF0A0E10,
                ).withValues(alpha: 0.22 * position.clamp(0.0, 1.0)),
              ),
      ),
    );
  }

  /// The radar never moves: it sits in the dock, closed or open. With the
  /// sheet open and Radar on, the same radar reads "Hold · OFF" and a
  /// one-second hold goes offline.
  Widget _homeRadarLayer() {
    // Owner 2026-10-31: set offline, the "You're offline" card takes the
    // place of the radar and the dock's icons.
    if (_HomeOnlineGate(this)._offlineCardShown) {
      return _HomeOnlineGate(this)._offlineCardLayer();
    }
    return _homeRadarLayerPlain();
  }

  /// The radar as always (also under the slid sheet while the card shows).
  Widget _homeRadarLayerPlain() {
    if (_homeSheetInactive) {
      // Account on hold: the radar rides the red sheet's notch.
      return ValueListenableBuilder<double>(
        valueListenable: _panelSlidePosition,
        builder: (context, position, child) => Positioned(
          left: 0,
          right: 0,
          bottom:
              MoveraSheetMetrics.collapsedHeight -
              50 +
              (_homeExpandedHeight(context) -
                      MoveraSheetMetrics.collapsedHeight) *
                  position,
          child: child!,
        ),
        child: Center(child: _radarDragToSheet(child: _buildGoOnlineButton())),
      );
    }
    return Positioned(
      left: 0,
      right: 0,
      bottom: MoveraSheetMetrics.collapsedHeight - 50,
      child: Center(
        child: _radarDragToSheet(
          child: ValueListenableBuilder<double>(
            valueListenable: _panelSlidePosition,
            builder: (context, position, _) {
              final holdOff = _isOnline && position >= 0.5;
              // A reservation request or an Exclusive offer brings its
              // own Accept orb on its sheet, over this one. Offers on the deck: the radar takes
              // the front trip.
              final front = !holdOff && _isOnline && _outsideRadarOffer == null
                  ? _HomeOfferRadar(this)._radarFrontOffer()
                  : null;
              final face = _isOnline
                  ? (holdOff
                        ? 'radar-hold-off'
                        : front != null
                        ? 'radar-accept'
                        : 'radar-online')
                  : _isGoingOnline
                  ? 'radar-connecting'
                  : 'radar-offline';
              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 420),
                reverseDuration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.97,
                      end: 1.0,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey<String>(face),
                  child: _isOnline
                      ? (holdOff
                            ? _holdOffRadar()
                            : front != null
                            ? _radarLongPressOff(_acceptRadar(front))
                            : _buildTripRadarButton())
                      : _isGoingOnline
                      ? _buildGoingOnlineButton()
                      : _buildGoOnlineButton(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Account on hold: the red dock, faded out as the red sheet opens.
  Widget? _inactiveDock() {
    if (!_homeSheetInactive) {
      return null;
    }
    return _sheetPointer(
      DriverSheetNav.collapsedDock(
        context: context,
        scaffoldKey: _scaffoldKey,
        isOnline: _isOnline,
        hasRideOffers: _hasRideOffers || _radarHomeOffers.isNotEmpty,
        hasScheduledRideOffers: _hasScheduledRideOffers,
        goOnlinePulseController: _goOnlinePulseController,
        onOpenScheduledRides: _openScheduledRides,
        inactive: true,
      ),
    );
  }
}
