import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/island/trip_island_controller.dart';

import 'ride_top.dart';

import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/safety/ride_check_l10n.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_check_card.dart';
import 'package:movera/presentation/driver/accept%20ride/navigation_instruction_banner.dart';
import 'package:movera/core/payments/paid_in_app.dart';

/// The top of the ride: the road in the black part, the messages and the
/// waiting clock in the grey space under it ([RideTop]).
class AdaptiveTripIsland extends StatefulWidget {
  const AdaptiveTripIsland({
    super.key,
    this.banner,
    required this.status,
    required this.address,
    required this.detail,
    required this.eta,
    this.arrival,
    this.arrived = false,
    required this.progress,
    this.waitingSeconds,
    this.paidSeconds,
    this.waitingAtStop = false,
    this.navigationStatus,
    this.reroutes = 0,
    required this.waitingMessage,
    this.paidWait = false,
    this.paidByCash = false,
    this.paidByCard = false,
    required this.lastTripLabel,
    this.radarVisible = false,
    this.radarOn = false,
    required this.onRadar,
    required this.onMenu,
    required this.onSearch,
    required this.onHistory,
    required this.onRoute,
    required this.onSafety,
    required this.onWait,
    this.rideCheck = false,
    this.rideCheckCovered = false,
    this.onRideCheckDemo,
    this.pointKind,
    this.pointLabel,
    this.bags = 0,
    this.notice,
    this.noticeNews = TripNews.done,
    this.noticeKey = 0,
    this.alert,
    this.alertNews = TripNews.paidWaiting,
    this.alertKey = 0,
    this.nextTripFare,
    this.sheetPosition,
    this.sheetRaisedAt = 1,
    this.greyRoom = true,
  });

  /// The point the trip heads to now and its label ("Stop 1").
  final ArrivalPointKind? pointKind;
  final String? pointLabel;

  /// Bags from the booking; said once while heading to the pickup.
  final int bags;

  /// A line the strip says once each time [noticeKey] changes (a moved
  /// pickup, contract v0.18.7).
  final String? notice;
  final TripNews noticeNews;
  final int noticeKey;

  /// Contract v0.18.8 `waiting.alerts` (owner G6 decision 6): a one-off
  /// island message, no sound, said once each time [alertKey] changes.
  final String? alert;
  final TripNews alertNews;
  final int alertKey;

  /// Fare of a secured next trip; said once right after it is secured.
  final String? nextTripFare;

  /// The trip sheet's position (0 down .. 1 full). Above [sheetRaisedAt]
  /// no road message is shown.
  final ValueListenable<double>? sheetPosition;
  final double sheetRaisedAt;

  /// False while something stands where the grey space opens (an on-trip
  /// offer on a small phone or with large text): only the black shows.
  final bool greyRoom;

  /// Arriving this close (or there): the messages close.
  static const tuckWithinMeters = 60.0;

  /// A Ride check is open: the black shows its pulsing pill and the
  /// card grows from there (see [RideCheckLayer]).
  final bool rideCheck;

  /// The card has grown out of the pill and covers it.
  final bool rideCheckCovered;

  /// Demo tools: opens the Ride check card for a trigger.
  final ValueChanged<RideCheckTrigger>? onRideCheckDemo;

  final NavigationBanner? banner;
  final String status, address, detail, eta, waitingMessage, lastTripLabel;
  final String? arrival;
  final double progress;
  final int? waitingSeconds, paidSeconds;
  final bool waitingAtStop;
  final String? navigationStatus;

  /// Completed reroutes, see [TripIslandInput.reroutes].
  final int reroutes;
  final bool paidWait, paidByCash, arrived;

  /// v0.18.223: explicit card / apple_pay trip (server paymentMethod).
  final bool paidByCard;

  /// Radar on/off during the trip: in the long-press tools sheet only
  /// (the island has no radar button).
  final bool radarVisible, radarOn;
  final VoidCallback onRadar,
      onMenu,
      onSearch,
      onHistory,
      onRoute,
      onSafety,
      onWait;

  /// The ride check's pill, and its card, start here.
  static double islandTop(BuildContext context) =>
      math.max(MediaQuery.paddingOf(context).top - 4, 10.0);

  @override
  State<AdaptiveTripIsland> createState() => AdaptiveTripIslandState();
}

class AdaptiveTripIslandState extends State<AdaptiveTripIsland>
    with SingleTickerProviderStateMixin {
  late final TripIslandController _controller;
  final _strip = TripStripController();

  /// 0 only the black .. 1 the grey space is open.
  late final AnimationController _grey = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  RideTopMessage? _message, _lastMessage;
  bool _sheetRaised = false, _synced = false;
  TripIslandInput get _input => TripIslandInput(
    status: widget.status,
    address: widget.address,
    waitingMessage: widget.waitingMessage,
    banner: widget.banner,
    arrival: widget.arrival,
    arrived: widget.arrived,
    waitingSeconds: widget.waitingSeconds,
    paidSeconds: widget.paidSeconds,
    paidWait: widget.paidWait,
    waitingAtStop: widget.waitingAtStop,
    navigationStatus: widget.navigationStatus,
    reroutes: widget.reroutes,
    alert: widget.alert,
    alertNews: widget.alertNews,
    alertKey: widget.alertKey,
  );
  void _changed() {
    if (mounted) setState(_syncGrey);
  }

  void _faceChanged() {
    _syncStrip();
    _changed();
  }

  @override
  void initState() {
    super.initState();
    _controller = TripIslandController(_input);
    _sheetRaised = _raised;
    _syncStrip();
    // Listen only after the first sync: no rebuild requests in initState.
    _controller.addListener(_faceChanged);
    _strip.addListener(_changed);
    widget.sheetPosition?.addListener(_sheetMoved);
  }

  @override
  void didUpdateWidget(AdaptiveTripIsland oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sheetPosition != widget.sheetPosition) {
      oldWidget.sheetPosition?.removeListener(_sheetMoved);
      widget.sheetPosition?.addListener(_sheetMoved);
    }
    _sheetRaised = _raised;
    _controller.update(_input);
    _syncStrip();
    _syncGrey();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncGrey();
  }

  @override
  void dispose() {
    widget.sheetPosition?.removeListener(_sheetMoved);
    _controller.removeListener(_faceChanged);
    _controller.dispose();
    _strip.dispose();
    _grey.dispose();
    super.dispose();
  }

  bool get _raised => (widget.sheetPosition?.value ?? 0) > widget.sheetRaisedAt;

  void _sheetMoved() {
    final raised = _raised;
    if (raised == _sheetRaised) return;
    _sheetRaised = raised;
    _syncStrip();
    _changed();
  }

  bool get _routeFace {
    final kind = _controller.face.kind;
    return !widget.rideCheck &&
        (kind == TripIslandKind.guidance || kind == TripIslandKind.arrival);
  }

  /// Meters to the point while arriving, from the live instruction.
  double? get _arrivalMeters {
    final meters = widget.banner?.distanceMeters;
    if (meters != null) return meters;
    final parts = _distanceParts(widget.banner?.distanceLabel);
    final value = double.tryParse(parts?.$1.replaceAll(',', '.') ?? '');
    if (parts == null || value == null) return null;
    return parts.$2 == 'km' ? value * 1000 : value;
  }

  /// Road messages close when arriving at the point or while the driver
  /// has the trip sheet slid up.
  void _syncStrip() {
    final face = _controller.face;
    final meters = _arrivalMeters;
    final arriving =
        face.kind == TripIslandKind.arrival &&
        (widget.arrived ||
            (widget.banner?.symbol.isArrival == true &&
                meters != null &&
                meters <= AdaptiveTripIsland.tuckWithinMeters));
    _strip.update(
      _stripInput,
      hidden: _routeFace && (arriving || _sheetRaised),
    );
  }

  static const _saidWhileWaiting = {
    TripNews.pickupMoved,
    TripNews.routeAccepted,
    TripNews.routeChanged,
    TripNews.routeRefused,
    TripNews.unanswered,
    TripNews.cash,
    TripNews.paid,
    TripNews.nextTrip,
  };

  /// What the grey space says now; null: it is closed. Lanes cannot wait;
  /// a short message comes before the waiting clock, which comes back.
  RideTopMessage? _greyMessage() {
    if (widget.rideCheck) return null;
    final strip = _strip.current;
    final lanes = widget.banner?.lanes ?? const <RouteLane>[];
    if (strip.kind == TripStripKind.lanes && lanes.isNotEmpty) {
      return RideTopMessage.lanes(lanes, widget.banner?.laneModifier ?? '');
    }
    if (_controller.notice case final notice?) {
      return RideTopMessage(notice.title, notice.news ?? TripNews.done);
    }
    final waiting = _controller.waiting;
    // Standing there, only what changed is said, nothing about the road.
    if (strip.kind == TripStripKind.message &&
        (waiting == null || _saidWhileWaiting.contains(strip.news))) {
      return RideTopMessage(strip.text, strip.news ?? TripNews.done);
    }
    if (waiting == null) return null;
    final news = waiting.news ?? TripNews.waiting;
    return waiting.kind == TripIslandKind.waitingTimer
        ? RideTopMessage.clock(waiting.subtitle, waiting.title, news)
        : RideTopMessage(waiting.title, news, waiting: true);
  }

  /// Opens or closes the grey space; closing, it keeps its last words.
  void _syncGrey() {
    final first = !_synced;
    _synced = true;
    final open = _message != null;
    _message = _greyMessage();
    _lastMessage = _message ?? _lastMessage;
    final opens = _message != null;
    if (opens == open) return;
    // Open from the first frame when the ride opens with something to say.
    if (first || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _grey.value = opens ? 1 : 0;
    } else {
      _grey.animateTo(
        opens ? 1 : 0,
        curve: opens ? Curves.easeOutCubic : Curves.easeInCubic,
      );
    }
  }

  TripStripInput get _stripInput {
    final b = widget.banner;
    final leg = switch (widget.pointKind) {
      ArrivalPointKind.pickup => TripLeg.pickup,
      ArrivalPointKind.stop => TripLeg.stop,
      ArrivalPointKind.destination => TripLeg.dropoff,
      null => null,
    };
    final lanes = b?.lanes ?? const <RouteLane>[];
    return TripStripInput(
      leg: leg,
      stopLabel: leg == TripLeg.stop ? widget.pointLabel : null,
      etaMinutes: int.tryParse(
        RegExp(r'^(\d+)\s*min').firstMatch(widget.eta)?.group(1) ?? '',
      ),
      bags: widget.bags,
      notice: widget.notice,
      noticeNews: widget.noticeNews,
      noticeKey: widget.noticeKey,
      nextTripFare: widget.nextTripFare,
      pickupSide: b?.symbol == NavigationBannerSymbol.arriveLeft
          ? 'left'
          : b?.symbol == NavigationBannerSymbol.arriveRight
          ? 'right'
          : null,
      // A toll the island already shows as the cue needs no message.
      toll: (b?.toll ?? false) && b?.symbol != NavigationBannerSymbol.toll,
      laneKey: !_routeFace || !RouteLane.matter(lanes)
          ? null
          : [
              b!.symbol.name,
              b.roadName,
              b.exitNumber,
              for (final l in lanes) l.valid ? 'u' : 'o',
            ].join('-'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final message = _lastMessage;
    return Stack(
      children: [
        // The black lies over the grey: its shadow falls on it.
        Padding(
          padding: EdgeInsets.only(top: RideTop.blackBottom(context)),
          child: message == null || !widget.greyRoom
              ? const SizedBox(width: double.infinity)
              : AnimatedBuilder(
                  animation: _grey,
                  builder: (context, grey) => _grey.value == 0
                      ? const SizedBox(width: double.infinity)
                      : DecoratedBox(
                          decoration: const BoxDecoration(
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x4D000000),
                                blurRadius: 8,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: ClipRect(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              heightFactor: _grey.value,
                              child: IgnorePointer(
                                ignoring: _message == null,
                                child: grey,
                              ),
                            ),
                          ),
                        ),
                  child: RideTopGrey(message: message, onClock: widget.onWait),
                ),
        ),
        RideTopBlack(
          child: widget.rideCheck
              ? _rideCheckPill(context)
              : _road(_controller.road),
        ),
      ],
    );
  }

  /// The ride check's pill, where its card grows from.
  Widget _rideCheckPill(BuildContext context) => widget.rideCheckCovered
      ? const SizedBox.shrink()
      : Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            AdaptiveTripIsland.islandTop(context),
            12,
            0,
          ),
          child: LayoutBuilder(
            builder: (context, box) => Align(
              alignment: Alignment.topCenter,
              child: SizedBox.fromSize(
                size: RideCheckPillFace.sizeFor(box.maxWidth),
                child: const RideCheckPillFace(),
              ),
            ),
          ),
        );

  static final _distanceText = RegExp(
    r'(?:\s*·\s*|\s+in\s+|\s+)?(\d+(?:[.,]\d+)?)\s?(km|m)\b',
    caseSensitive: false,
  );

  /// The large number from the banner's meters: 300 -> ("300", "m"),
  /// 1200 -> ("1.2", "km") ("1,2" in French and Swedish), under 25 m
  /// ("Now", null). Without meters, read from the label.
  static (String, String?)? _bannerDistance(NavigationBanner? banner) {
    final meters = banner?.distanceMeters;
    if (meters == null || !meters.isFinite) {
      return _distanceParts(banner?.distanceLabel);
    }
    if (meters < RouteInstructionCopy.nowMeters) return (tr.now, null);
    // driver-u89: rounded before the unit, like the banner's own words.
    return RouteInstructionCopy.distanceValue(meters);
  }

  /// "300 m" -> ("300", "m"); "now" -> ("Now", null).
  static (String, String?)? _distanceParts(String? text) {
    if (text == null) return null;
    if (RegExp(r'^\s*now\s*$', caseSensitive: false).hasMatch(text)) {
      return (tr.now, null);
    }
    final match = _distanceText.firstMatch(text);
    if (match == null) return null;
    return (match.group(1)!, match.group(2)!.toLowerCase());
  }

  static const _iconSize = 62.0;

  static String _distanceLine((String, String?)? parts) =>
      parts == null ? '' : [parts.$1, ?parts.$2].join(' ');

  Widget _road(TripIslandFace face) => switch (face.kind) {
    TripIslandKind.arrival => _arrivalRoad(),
    TripIslandKind.status => RideTopRoad(
      key: const ValueKey('trip-status-island'),
      icon: RideTopIcons.image(RideTopIcons.fault(face.title), _iconSize),
      title: face.title,
    ),
    _ => _guidanceRoad(face),
  };

  /// "Storgatan 5, 151 62 Södertälje" -> the street and the area.
  (String, String) get _streetAndArea {
    final address = widget.address.trim();
    final comma = address.indexOf(',');
    return comma < 0
        ? (address, '')
        : (
            address.substring(0, comma).trim(),
            address.substring(comma + 1).trim(),
          );
  }

  /// The distance to the next maneuver, the instruction without it, then
  /// the street with road signs. Without a maneuver: where the trip heads.
  Widget _guidanceRoad(TripIslandFace face) {
    final live = widget.banner;
    if (_onTheWay(live) case final title?) return _onTheWayRoad(live, title);
    // The distance to the maneuver, never of the whole route.
    final distance = _bannerDistance(live) ?? _distanceParts(face.title);
    final instruction = live?.instruction;
    var title = instruction != null && face.title == live?.primary
        ? instruction
        : face.title
              .replaceAll(_distanceText, '')
              .replaceAll(RegExp(r'\s*·\s*$'), '')
              .trim();
    if (title.isEmpty) title = face.title;
    final road = live?.roadName?.trim() ?? '';
    final shields = live?.shields ?? const <RoadShield>[];
    final towards = live?.towards?.trim() ?? '';
    final parts = [
      for (final part in face.subtitle.split(' · '))
        if (part.isNotEmpty &&
            _distanceParts(part) == null &&
            !title.contains(part))
          part,
      if (road.isNotEmpty &&
          !title.contains(road) &&
          !face.subtitle.contains(road))
        road,
    ];
    // With signs the place reads "towards Södertälje"; the street stays
    // when nothing is signposted.
    final line2 = shields.isNotEmpty && towards.isNotEmpty
        ? tr.navTowards(towards)
        : [
            ...parts,
            if (towards.isNotEmpty) tr.navTowards(towards),
          ].join(' · ');
    return RideTopRoad(
      key: const ValueKey('trip-guidance-island'),
      icon: _cue(live),
      cue: _cueWords(live),
      progress: _progress,
      above: _distanceLine(distance),
      title: title,
      under: line2,
      shields: shields,
    );
  }

  /// "Heading to pickup" where no maneuver is known (no road yet, or only
  /// the point itself ahead); null while there is a maneuver to show.
  String? _onTheWay(NavigationBanner? live) {
    final noManeuver =
        live == null ||
        live.symbol.isArrival ||
        (live.symbol == NavigationBannerSymbol.straight &&
            live.primary == tr.navToPickup);
    if (!noManeuver) return null;
    return switch (widget.pointKind) {
      ArrivalPointKind.pickup => tr.headingToPickup,
      ArrivalPointKind.stop => tr.toNextStop,
      ArrivalPointKind.destination => tr.toDropOff,
      null => live == null ? widget.status : null,
    };
  }

  Widget _onTheWayRoad(NavigationBanner? live, String title) {
    final distance = _bannerDistance(live);
    return RideTopRoad(
      key: const ValueKey('trip-guidance-island'),
      icon: RideTopIcons.image(
        RideTopIcons.onTheWay(widget.pointKind),
        _iconSize,
      ),
      // How far, or what the road waits for ("Route updating…"); the
      // server's own "4 min · 1,2 km" as it is.
      above: live != null && live.distanceMeters != null && distance != null
          ? _distanceLine(distance)
          : live?.distanceLabel ?? '',
      title: title,
      under: _streetAndArea.$1,
      progress: _progress,
    );
  }

  (String, String) get _progress =>
      (widget.eta, tr.rcPercent((widget.progress.clamp(0, 1) * 100).round()));

  static String _cueWords(NavigationBanner? live) {
    if (live == null || live.goalPicture) return '';
    final cue = live.symbol.cueLabel();
    final exit = live.exitNumber ?? live.exitRef;
    return exit == null ? cue : tr.navExitSemantics(cue, exit);
  }

  /// The picture of the next maneuver.
  Widget _cue(NavigationBanner? live) {
    // A2-2 point 7: a turn of an unknown kind has the goal's picture.
    if (live != null && live.goalPicture) {
      return RideTopIcons.image(
        RideTopIcons.onTheWay(widget.pointKind),
        _iconSize,
      );
    }
    final symbol = live?.symbol;
    if (live != null && symbol != null && symbol.isRoundabout) {
      // Hand-made banners without the numbers: read the exit in the text.
      final (name, :mirrored) = RideTopIcons.roundabout(
        live,
        live.exitNumber ??
            live.exitRef ??
            RegExp(
              r'exit\s+(\d+)',
              caseSensitive: false,
            ).firstMatch(live.primary)?.group(1),
      );
      return RideTopIcons.image(name, _iconSize, mirrored: mirrored);
    }
    return RideTopIcons.image(
      (symbol == null ? null : RideTopIcons.maneuver(symbol)) ??
          RideTopIcons.onTheWay(widget.pointKind),
      _iconSize,
    );
  }

  /// One small line, the address big, the area under it.
  Widget _arrivalRoad() {
    final (street, area) = _streetAndArea;
    final live = widget.banner;
    // At the point (near it, waiting there) no distance.
    final distance = widget.arrived || live?.symbol.isArrival != true
        ? null
        : _bannerDistance(live);
    return RideTopRoad(
      key: const ValueKey('trip-guidance-island'),
      icon: RideTopIcons.image(
        RideTopIcons.arrived(widget.pointKind),
        _iconSize,
      ),
      above: [
        widget.arrived ? tr.arriving : tr.arrivingSoon,
        if (widget.pointKind == ArrivalPointKind.stop) ?widget.arrival,
        if (distance != null) _distanceLine(distance),
      ].join(' · '),
      title: street,
      under: area,
    );
  }

  /// The tools the island opened with a long touch until decision 318: no
  /// touch on the black opens anything now. Kept, with nothing leading to
  /// it, until the owner says otherwise.
  @visibleForTesting
  Future<void> showTools() async {
    // driver-u21: a GPS or route fault keeps its face on the island (S03),
    // so the menu button there cannot show; the menu is here meanwhile.
    final fault = widget.navigationStatus ?? widget.banner?.status;
    final menuHere = fault != null && fault.isNotEmpty;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (menuHere)
                ListTile(
                  leading: const Icon(Icons.menu_rounded),
                  title: Text(tr.menu),
                  onTap: () => popOwned(context, 'menu'),
                ),
              ListTile(
                leading: const Icon(Icons.alt_route_rounded),
                title: Text(tr.tripRouteAndOptions),
                onTap: () => popOwned(context, 'route'),
              ),
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: Text(tr.safetyToolkit),
                onTap: () => popOwned(context, 'safety'),
              ),
              if (widget.radarVisible)
                ListTile(
                  leading: const Icon(Icons.radar_rounded),
                  title: Text(
                    widget.radarOn
                        ? tr.turnExclusiveOffersOff
                        : tr.turnExclusiveOffersOn,
                  ),
                  onTap: () => popOwned(context, 'radar'),
                ),
              ListTile(
                leading: Icon(
                  widget.paidByCash
                      ? Icons.payments_rounded
                      : Icons.credit_card_rounded,
                ),
                title: Text(
                  widget.paidByCash
                      ? tr.cashCollectInCar
                      : widget.paidByCard
                      ? collectNothingText(PaidInApp.current())
                      : tr.paidByCard,
                ),
              ),
              if (widget.onRideCheckDemo != null) ...[
                const Divider(height: 1),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      tr.rideCheckDemo,
                      style: TextStyle(
                        color: Color(0xFF7D898F),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                for (final (trigger, icon) in _rideCheckDemos)
                  ListTile(
                    key: ValueKey('ride-check-demo-${trigger.name}'),
                    leading: RideCheckStyle.icon(
                      icon,
                      color: const Color(0xFF45525A),
                    ),
                    title: Text(tr.demoValue(trigger.text.toLowerCase())),
                    onTap: () =>
                        popOwned(context, 'ride-check-${trigger.name}'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'menu':
        widget.onMenu();
      case 'route':
        widget.onRoute();
      case 'safety':
        widget.onSafety();
      case 'radar':
        widget.onRadar();
    }
    for (final trigger in RideCheckTrigger.values) {
      if (action == 'ride-check-${trigger.name}') {
        widget.onRideCheckDemo?.call(trigger);
      }
    }
  }

  static final _rideCheckDemos = [
    for (final trigger in RideCheckTrigger.values)
      (trigger, RideCheckStyle.triggerIcon(trigger)),
  ];
}
