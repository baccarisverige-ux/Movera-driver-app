import 'package:movera/core/airport/airport_pickup_label.dart';
import 'package:movera/core/payments/card_method.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/realtime/reconnect_backoff.dart';
import 'package:movera/core/zones/zone_clock.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/contracts/zone_settings.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/dispatch/one_stream_fallback.dart';
import 'package:movera/core/dispatch/owes_movera_refusal.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/routing/offer_routes.dart';
import 'package:movera/core/scheduled/kept_for_later.dart';
import 'package:movera/core/live/quiet_cancel.dart';
import 'package:movera/core/logging/trace_log.dart';

part 'one_stream_backup.dart';

/// Contract v0.4.0 `Offer` → [RideOffer] (`openapi.yaml#Offer`).
abstract final class OfferWire {
  static const Map<String, String> _payments = {
    'cash': 'Cash',
    'card': 'Card',
    'apple_pay': 'Apple Pay',
    // v0.18.223 (cardPayments.googlePay): Google Pay is back, like Apple Pay.
    'google_pay': 'Google Pay',
    'wallet': 'Wallet',
  };

  /// Contract `PaymentMethod`, the v0.3 ids (`apple`, `google`) read as
  /// their v0.4 names like the config reader does. Unknown: Card.
  static String _payment(Object? id) {
    final key = id is String ? id.trim() : null;
    return _payments[ZoneDefaults.paymentMethodAliases[key] ?? key] ?? 'Card';
  }

  /// Throws [FormatException] when a required field is missing or wrong.
  static RideOffer parse(Map<String, dynamic> json) {
    // v0.18.193 (contract.json#diagnosticTrace, area ride): an offer came.
    TraceLog.instance.record('ride', 'offer_shown', {
      'offerId': json['offerId'],
      'tripId': json['tripId'],
      'type': json['mode'] ?? json['kind'],
    });
    String text(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Offer.$key missing', value);
      }
      return value;
    }

    int whole(String key) {
      final value = json[key];
      if (value is! num) throw FormatException('Offer.$key missing', value);
      return value.toInt();
    }

    Money? money(String key) {
      final value = json[key];
      return value is Map
          ? Money.fromJson(Map<String, dynamic>.from(value))
          : null;
    }

    Map<String, dynamic> place(Object? value) {
      if (value is! Map || value['lat'] is! num || value['lng'] is! num) {
        throw FormatException('Offer place missing', value);
      }
      return Map<String, dynamic>.from(value);
    }

    GeoPoint point(Map<String, dynamic> p) =>
        GeoPoint((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble());

    final pickup = place(json['pickup']);
    final dropoff = place(json['dropoff']);
    final stops = json['stops'];
    final rating = json['riderRating'];
    final scheduled = json['scheduledAt'];
    final instant = scheduled is String ? DateTime.tryParse(scheduled) : null;
    // Job 3 / L18: the badge reads the zone's clock.
    final at = instant == null ? null : zoneWallTime(instant);
    String two(int n) => n.toString().padLeft(2, '0');
    // v0.18.168 (contract.json#offerRouteLine): the trip's Google road, drawn
    // by the offer preview with no route request.
    final line = json['routePolyline'];
    if (line is String && line.isNotEmpty) {
      OfferRoutes.remember(
        [
          point(pickup),
          if (stops is List)
            for (final stop in stops) point(place(stop)),
          point(dropoff),
        ],
        line,
        tripSeconds: json['tripSeconds'] is num
            ? (json['tripSeconds'] as num).toInt()
            : 0,
      );
    }
    // v0.18.229 (appPaymentMethods.viewers.driver): "card" + appPaymentMethod.
    PaidInApp.note(
      json['tripId'] is String ? json['tripId'] as String : null,
      json,
    );
    return RideOffer(
      id: text('offerId'),
      tripId: text('tripId'),
      version: whole('version'),
      category: CategoryCatalog.labelOf(text('categoryId')),
      fare:
          money('fare') ?? (throw const FormatException('Offer.fare missing')),
      driverBonus: money('driverBonus'),
      driverEarnings: money('driverEarnings'),
      pickupPay: money('pickupPay'),
      // v0.18.89 §90: the card's one number and the rider's cash.
      driverTotal: money('driverTotal'),
      cashToCollect: money('cashToCollect'),
      fareBoost: money('fareBoost'),
      priority: json['priority'] == true,
      source: OfferSource.fromWire(json['source']),
      groupId: json['groupId'] is String ? json['groupId'] as String : null,
      // G4 decision 3: the rider's real average, or nothing at all (no
      // made-up value); the card shows it with one decimal.
      rating: rating is num && rating.isFinite && rating >= 0 && rating <= 5
          ? rating.toStringAsFixed(2)
          : '',
      riderTrips: (json['riderTrips'] as num?)?.toInt() ?? 0,
      pickupMinutes: (whole('pickupEtaSeconds') / 60).ceil(),
      pickupKm: whole('pickupMeters') / 1000,
      tripMinutes: (whole('tripSeconds') / 60).ceil(),
      tripKm: whole('tripMeters') / 1000,
      pickup: withAirportLabel(pickup['address'] as String? ?? '', pickup),
      dropoff: dropoff['address'] as String? ?? '',
      pickupPosition: point(pickup),
      dropoffPosition: point(dropoff),
      stops: [
        if (stops is List)
          for (final stop in stops)
            ReservationStop(
              address: place(stop)['address'] as String? ?? '',
              point: point(place(stop)),
            ),
      ],
      payment: _payment(json['paymentMethod']),
      paymentMethod: wirePaymentMethod(json['paymentMethod']),
      kind: OfferKind.fromWire(json['kind']),
      expiresAt: json['expiresAt'] is String
          ? DateTime.tryParse(json['expiresAt'] as String)
          : null,
      reservationTime: json['kind'] == 'reservation' && at != null
          ? '${two(at.hour)}:${two(at.minute)}'
          : null,
      bookedTime: json['reservation'] == true && at != null
          ? '${two(at.hour)}:${two(at.minute)}'
          : null,
      bookedAt: instant,
      // The server already sent only what this driver may see.
      isNearby: true,
      followsDestination: true,
    );
  }
}

/// A driver offer feed event (`openapi.yaml#OfferEvent`). The feed also
/// tolerates an admin dispatch `assignment_locked` (§3.1) for a trip:
/// every offer of it is then gone, taken by another driver.
class OfferFeedEvent {
  const OfferFeedEvent._({
    required this.kind,
    required this.sequence,
    this.offerJson,
    this.tripId,
  });

  static OfferFeedEvent? tryParse(Map<String, dynamic> json) {
    final kind = json['kind'];
    final sequence = json['sequence'];
    if (kind is! String || sequence is! int || sequence < 1) return null;
    final offer = json['offer'];
    final trip = json['tripId'] ?? (offer is Map ? offer['tripId'] : null);
    return OfferFeedEvent._(
      kind: kind,
      sequence: sequence,
      offerJson: offer is Map ? Map<String, dynamic>.from(offer) : null,
      tripId: trip is String ? trip : null,
    );
  }

  final String kind;
  final int sequence;
  final Map<String, dynamic>? offerJson;
  final String? tripId;
}

/// Dispatch over the contract's driver offer endpoints:
/// `GET /driver/offers`, `GET /driver/offers/stream`,
/// `POST /offers/{offerId}/accept` and `POST /offers/{offerId}/decline`.
///
/// A live build (`MOVERA_AUTH_REQUIRED`) installs it through
/// `LiveDriverServices`; the demo builds use the in-process demo dispatch.
/// L20 stream (contract v0.18.122, contract.json#driverOneStream; owner
/// 2026-11-17 "Yes, with switch (Rec.)"): how the offer feed shares ONE
/// connection, `GET /driver/stream`, with the settings stream. Set by
/// `linkOneStream` (live/one_stream.dart). [wanted] is the zone's
/// `DriverAppConfig.realtime.oneStream`; [deliver] gets the settings events
/// (`config_published`, `driver_reservations_changed`); [attached] tells the
/// settings to close (true) or keep (false) their own stream; [opened]
/// runs on every open of the one stream. [fallback] (v0.18.150) is the
/// zone's `realtime.oneStreamFallback`: when to use the two old streams as
/// a backup, and for how long.
class OneStreamLink {
  const OneStreamLink({
    required this.wanted,
    required this.zoneId,
    required this.configVersion,
    required this.deliver,
    required this.attached,
    required this.opened,
    this.fallback = _defaultFallback,
  });

  static OneStreamFallback _defaultFallback() => const OneStreamFallback();

  final bool Function() wanted;
  final String? Function() zoneId;
  final int Function() configVersion;
  final void Function(Map<String, dynamic> event) deliver;
  final void Function(bool on) attached;
  final void Function() opened;
  final OneStreamFallback Function() fallback;
}

class ApiDispatchRepository implements DispatchRepository, OfferFeedHealth {
  ApiDispatchRepository({
    required http.Client client,
    required Uri baseUri,
    required Future<String?> Function() accessToken,
    String Function()? idempotencyKey,
    Duration Function(int attempt)? reconnectDelay,
    this.feedIdleTimeout = defaultFeedIdleTimeout,
    this.renewSession,
    this.onAccepted,
    DateTime Function()? now,
    this.acceptAnswerTimeout = const Duration(seconds: 8),
    this.acceptCheckEvery = const Duration(seconds: 2),
    this.acceptCheckFor = const Duration(seconds: 20),
    @visibleForTesting Stopwatch Function()? stopwatch,
    @visibleForTesting Timer Function(Duration, void Function())? backupTimer,
  }) : _backupTimer = backupTimer ?? Timer.new,
       _client = client,
       _stopwatch = stopwatch ?? Stopwatch.new,
       _base = baseUri,
       _token = accessToken,
       _key = idempotencyKey ?? _randomKey,
       _reconnectDelay = reconnectDelay ?? _backoff,
       _now = now ?? DateTime.now;

  final http.Client _client;
  final Uri _base;
  final Future<String?> Function() _token;
  final String Function() _key;
  final Duration Function(int attempt) _reconnectDelay;
  final DateTime Function() _now;

  /// Owner, live test 2026-10-26 ("driver don't receive offers"): a feed
  /// that goes silent without closing (an iPhone that locked or changed
  /// network leaves the socket half open) is closed and opened again after
  /// this long with nothing on it. The server sends `: heartbeat` every
  /// 15 s, so a healthy feed is never this quiet.
  final Duration feedIdleTimeout;

  static const defaultFeedIdleTimeout = Duration(seconds: 45);

  /// Renews the access token after a `401` (the app's [ApiClient] refresh),
  /// so a command is sent once more and the feed reconnects with the new
  /// token. Null: a 401 is only an error.
  final Future<void> Function()? renewSession;

  /// The trip (`TripProjection`) an accepted offer answered with: its
  /// version is the trip's first `expectedVersion`.
  final void Function(Map<String, dynamic> trip)? onAccepted;

  /// The server took the driver offline (`OfferEvent.driverOffline`, the
  /// row of missed Exclusive offers). Set when a session attaches.
  void Function()? onDriverOffline;

  /// Driver group 3 live test (2026-10-30, "the first Go online after every
  /// start is undone a second later"): when the server answered the
  /// driver's latest Go online, on this phone's clock. A `driverOffline`
  /// that happened before it is history (an old auto-offline replayed by
  /// the feed), not a reason to go offline now.
  DateTime? _onlineSince;

  /// The server just answered Go online ([LivePresence.goOnline]): every
  /// `driverOffline` that happened before now is old news.
  void markOnline() => _onlineSince = _now();

  /// When [event] happened on this phone's clock: the server's own age of
  /// the event (`serverTime` − `occurredAt`) taken from now, so a phone
  /// clock that is off does not matter. Null without both times.
  DateTime? _happenedAt(Map<String, dynamic> event) {
    final occurred = event['occurredAt'];
    final server = event['serverTime'];
    if (occurred is! String || server is! String) return null;
    final at = DateTime.tryParse(occurred);
    final sent = DateTime.tryParse(server);
    if (at == null || sent == null) return null;
    return _now().subtract(sent.difference(at));
  }

  /// True when the event's `driverOffline` is older than the driver's
  /// latest Go online (a replay), so it must not set him offline again.
  bool _staleOffline(Map<String, dynamic> event) {
    final since = _onlineSince;
    if (since == null) return false;
    final at = _happenedAt(event);
    return at != null && at.isBefore(since);
  }

  /// G4 decision 4 (contract v0.18.6 `driverOffers.acceptCheck`): no
  /// answer to an Accept within this long is a lost answer
  /// (`answerTimeoutSeconds`, 8).
  final Duration acceptAnswerTimeout;

  /// After a lost Accept answer, `GET /driver/offers/{offerId}` every
  /// [acceptCheckEvery] (`checkEverySeconds`, 2) for up to
  /// [acceptCheckFor] (`checkForSeconds`, 20).
  final Duration acceptCheckEvery;
  final Duration acceptCheckFor;

  /// Measures the [acceptCheckFor] window (tests pass a fake one).
  final Stopwatch Function() _stopwatch;

  final Map<String, RideOffer> _offers = <String, RideOffer>{};
  final Map<String, RideOffer> _nextTrips = <String, RideOffer>{};
  final StreamController<List<RideOffer>> _nearby =
      StreamController<List<RideOffer>>.broadcast();
  final StreamController<List<RideOffer>> _next =
      StreamController<List<RideOffer>>.broadcast();
  final StreamController<OfferWithdrawal> _withdrawals =
      StreamController<OfferWithdrawal>.broadcast();
  int _lastSequence = 0;

  /// True once the server gave a cursor (an `id:`, `id: 0` too) or an
  /// event: a reconnect then sends `after=` (also `after=0`), so nothing
  /// made while the phone was away is skipped.
  bool _hasCursor = false;

  /// The driver the cursor and the offers belong to.
  Object? _driver;

  /// Sign-out, or another driver's token: offer sequences are per driver,
  /// so the cursor and the offers of the last one are let go.
  void forget() {
    _lastSequence = 0;
    _hasCursor = false;
    // v0.18.150: another driver starts without this one's backup.
    _clearBackup();
    _clear();
  }

  void _clear() {
    if (_offers.isNotEmpty || _nextTrips.isNotEmpty) {
      _offers.clear();
      _nextTrips.clear();
      _emit();
    }
  }

  /// Set when the feed was lost: the next open feed also reloads the open
  /// offers (`GET /driver/offers`), in case events were missed.
  bool _reloadOnOpen = false;

  /// Offers withdrawn by the feed while a [_load] was under way: an older
  /// snapshot does not bring them back.
  final Set<String> _goneDuringLoad = <String>{};

  /// Offers the feed made or changed while a [_load] was under way: an
  /// older snapshot does not drop them (the feed's copy is kept).
  final Set<String> _cameDuringLoad = <String>{};
  StreamSubscription<String>? _feed;

  /// The main feed's idle timer (owned by [_main], v0.18.150).
  void _stopIdle() {
    _main?.idle?.cancel();
    _main?.idle = null;
  }

  /// D12-5: when the open feed last sent a line (a heartbeat counts).
  DateTime? _lastLine;

  /// D12-5: a feed with a line this recent is alive; a resume keeps it.
  static const freshFor = Duration(seconds: 20);

  /// D12-5: the feed is open, live and sent a line in the last
  /// [freshFor], so a resume needs neither a new feed nor a fresh read.
  bool get feedFresh {
    final last = _lastLine;
    return _feed != null &&
        _feedLive &&
        last != null &&
        _now().difference(last) < freshFor;
  }

  final StreamController<bool> _live = StreamController<bool>.broadcast();
  bool _feedLive = false;
  int _reconnects = 0;
  Timer? _reconnect;
  bool _disposed = false;

  /// False after [disconnect]: a lost feed is not opened again.
  bool _wanted = true;

  /// MF-1: true only between [connect] and [disconnect] (the driver is
  /// online); [reopen] does nothing while it is false.
  bool _feedOpen = false;

  /// L20 stream: set by `linkOneStream`; null = always the old offer feed.
  OneStreamLink? oneStream;

  /// The server answered 404 to `GET /driver/stream` (an older server): the
  /// two streams until the app restarts (contract.json#driverOneStream.driver).
  bool get oneStreamRefused => _oneStreamRefused;
  bool _oneStreamRefused = false;

  /// MF-2: a 404 `zone_not_found` (stale zoneId) opens the two old streams
  /// for the next try only; the one stream is asked again after that.
  bool _oldStreamsOnce = false;

  /// L20 stream backup (contract v0.18.150, contract.json#driverOneStreamFallback;
  /// owner 2026-11-21 "Switch to old two (Rec.)"): failed tries of the one
  /// stream in a row (D2: a 200 alone is not connected; a renewed 401 and a
  /// 404 do not count). At `fallback.failuresInARow` the two old streams are
  /// used until [_backupUntil]; a connected try resets the count. Kept in
  /// memory only: an app restart asks the one stream first again.
  int _oneFailures = 0;
  bool _oneConnected = false;
  DateTime? _backupUntil;
  Timer? _backupEnd;

  /// The return try while on backup (one_stream_backup.dart): the one stream
  /// opened next to the working old streams, adopted once connected.
  _FeedOwner? _probe;

  /// The main feed's owner (its idle timer); null before the first open.
  _FeedOwner? _main;
  final Timer Function(Duration, void Function()) _backupTimer;

  /// Whether the two old streams are used as the one stream's backup now.
  bool get oneStreamBackup => _backupUntil != null;

  /// Failed tries of the one stream in a row (for tests and logs).
  @visibleForTesting
  int get oneStreamFailures => _oneFailures;

  /// Whether the feed now open (or being opened) is the one stream.
  bool get usesOneStream => _oneMode;
  bool _oneMode = false;

  /// L20 stream: the switch or the zone changed; an online feed opens again
  /// in the right form (offers lose nothing: it resumes from its cursor).
  void reopen() {
    if (_feedOpen && _wanted && !_disposed) unawaited(connect());
  }

  /// Bumped by every [connect] and [disconnect]: an older answer that
  /// arrives late is not the feed.
  int _generation = 0;

  /// One Idempotency-Key per offer command (its route and body) until the
  /// server answers it: a retry after no answer, the app's or the
  /// driver's, is the same command (openapi `Unavailable`: "retry with
  /// the same Idempotency-Key"). A new body is a new command.
  final Map<String, String> _commandKeys = <String, String>{};

  static final math.Random _random = math.Random.secure();

  static String _randomKey() => List<String>.generate(
    32,
    (_) => _random.nextInt(16).toRadixString(16),
  ).join();

  /// The offer feed cursor, for `?after=` replay.
  int get lastSequence => _lastSequence;

  /// The longest any request waits for the server's answer (driver-r5-21):
  /// a stalled connection is then no answer, as when it drops, so a claim
  /// ends as a network error (same Idempotency-Key on a retry) instead of
  /// leaving Home "Matching" until the OS gives up on the socket.
  static const requestTimeout = Duration(seconds: 10);

  /// 1 s, 2 s, 4 s … up to 30 s between tries, ±10 % jitter (D12-6).
  static Duration _backoff(int attempt) => reconnectBackoff(attempt);

  /// True while the offer feed is open. When it is not, the offer list
  /// is the last one known and may be stale; it reconnects by itself.
  @override
  bool get feedLive => _feedLive;

  /// [feedLive] as it changes.
  @override
  Stream<bool> watchFeedLive() => _live.stream;

  void _setLive(bool live) {
    if (_feedLive == live) return;
    _feedLive = live;
    if (!_live.isClosed) _live.add(live);
  }

  Uri _uri(String path, [Map<String, String>? query]) => _base.replace(
    path: '${_base.path.replaceFirst(RegExp(r'/$'), '')}$path',
    queryParameters: query,
  );

  Future<Map<String, String>> _headers({String? idempotencyKey}) async {
    final token = await _token();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-Api-Version': '0.5',
      // v0.18.154 P16c: X-App-Version + X-App-Platform (Android / iOS).
      ...MinAppVersion.headers,
      if (token != null) 'Authorization': 'Bearer $token',
      if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
    };
  }

  /// POST [path] with [body] under the command's key. The key is dropped
  /// once the server answered (not on no answer or a 5xx).
  Future<http.Response> _command(
    String path,
    Map<String, Object?> body, {
    Duration timeout = requestTimeout,
  }) async {
    final text = jsonEncode(body);
    final command = '$path $text';
    final key = _commandKeys.putIfAbsent(command, _key);
    var response = await _client
        .post(
          _uri(path),
          headers: await _headers(idempotencyKey: key),
          body: text,
        )
        .timeout(timeout);
    final renew = renewSession;
    if (response.statusCode == 401 && renew != null) {
      // An expired access token: renewed once, then the same command.
      await renew();
      response = await _client
          .post(
            _uri(path),
            headers: await _headers(idempotencyKey: key),
            body: text,
          )
          .timeout(timeout);
    }
    if (response.statusCode < 500) _commandKeys.remove(command);
    return response;
  }

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => _withSnapshot(_nearby, () => _offers.values);

  @override
  Stream<List<RideOffer>> watchNextTripOffers() =>
      _withSnapshot(_next, () => _nextTrips.values);

  Stream<List<RideOffer>> _withSnapshot(
    StreamController<List<RideOffer>> source,
    Iterable<RideOffer> Function() now,
  ) => Stream<List<RideOffer>>.multi((sink) {
    final sub = source.stream.listen(sink.addSync, onDone: sink.closeSync);
    sink.onCancel = sub.cancel;
    sink.addSync(List<RideOffer>.unmodifiable(now()));
  }, isBroadcast: true);

  @override
  Stream<OfferWithdrawal> watchWithdrawals() => _withdrawals.stream;

  // Scheduled rides Movera assigns (Q29) are not mapped from the feed yet.
  @override
  Stream<ReservationRequestPreview> watchAssignments() =>
      const Stream<ReservationRequestPreview>.empty();

  /// The server puts a cancelled reservation back out itself.
  @override
  void releaseReservation(String reservationId) {}

  /// `GET /driver/offers?status=open`: the open offers replace the list.
  @override
  void refreshOffers() => unawaited(_load());

  Future<void> _load() async {
    _goneDuringLoad.clear();
    _cameDuringLoad.clear();
    try {
      final headers = await _headers();
      final response = await _client
          .get(
            _uri('/driver/offers', const {'status': 'open'}),
            headers: headers,
          )
          .timeout(requestTimeout);
      if (response.statusCode != 200) return;
      final body = jsonDecode(response.body);
      final items = body is Map ? body['items'] : null;
      if (items is! List || !_wanted || _disposed) return;
      final keepOffers = {
        for (final e in _offers.entries)
          if (_cameDuringLoad.contains(e.key)) e.key: e.value,
      };
      final keepNext = {
        for (final e in _nextTrips.entries)
          if (_cameDuringLoad.contains(e.key)) e.key: e.value,
      };
      _offers.clear();
      _nextTrips.clear();
      for (final item in items) {
        if (item is Map && !_goneDuringLoad.contains(item['offerId'])) {
          _upsert(Map<String, dynamic>.from(item));
        }
      }
      _offers.addAll(keepOffers);
      _nextTrips.addAll(keepNext);
      _emit();
    } catch (_) {
      // Offline: the list stays as it was.
    }
  }

  /// Opens `GET /driver/offers/stream` (SSE) from [lastSequence]. An
  /// error answer, a dropped connection or a feed the server ends is
  /// retried with backoff from the last sequence; [feedLive] says when.
  /// Lets go of an answer that is not kept: a 200 (an open event stream)
  /// is cancelled at once, an error body is read to its end.
  static void _discard(http.StreamedResponse response) {
    if (response.statusCode == 200) {
      unawaited(response.stream.listen(null).cancelQuietly());
    } else {
      unawaited(response.stream.drain<void>().catchError((_) {}));
    }
  }

  Future<void> connect() async {
    _wanted = true;
    _feedOpen = true;
    final generation = ++_generation;
    // A feed opened again (a resume) keeps the credit of its time up.
    _endUptime();
    _reconnect?.cancel();
    _stopIdle();
    final old = _feed;
    await old?.cancelQuietly();
    // v0.18.150 review: a return try adopted during that await is the feed
    // now (and bumped the generation): never drop it here.
    if (identical(_feed, old)) _feed = null;
    if (_disposed || generation != _generation) return;
    // L20 stream: the one connection while the zone's switch is on and the
    // server has it; the settings then close their own stream. Decided
    // before anything that can throw, so a failed try counts against the
    // stream it was for (v0.18.150).
    final link = oneStream;
    final skipOne = _oldStreamsOnce;
    _oldStreamsOnce = false;
    // v0.18.150: on backup after failed tries, the two old streams.
    final backup = _stillOnBackup();
    _oneConnected = false;
    final one =
        link != null &&
        !_oneStreamRefused &&
        !skipOne &&
        !backup &&
        link.wanted();
    _oneMode = one;
    link?.attached(one);
    final http.StreamedResponse response;
    try {
      // Owner 2026-11-15: the cursor is one driver's (the token's `sub`),
      // also when no sign-out came first. A token that cannot be read is
      // not another driver: his cursor and offers stay.
      final driver = tokenDriver(await _token());
      if (driver != null) {
        if (driver != _driver) forget();
        _driver = driver;
      }
      final headers = await _headers();
      if (generation != _generation) return;
      final zone = one ? link.zoneId() : null;
      final cursor = one
          ? '$_lastSequence.${link.configVersion()}'
          : '$_lastSequence';
      final request =
          http.Request(
              'GET',
              _uri(one ? '/driver/stream' : '/driver/offers/stream', {
                if (zone != null) 'zoneId': zone,
                if (_hasCursor) 'after': cursor,
              }),
            )
            ..headers.addAll({
              ...headers,
              'Accept': 'text/event-stream',
              if (_hasCursor) 'Last-Event-ID': cursor,
            });
      response = await _client.send(request).timeout(requestTimeout);
    } catch (_) {
      if (generation == _generation) _feedLost();
      return;
    }
    if (generation != _generation) {
      // L20 fix: a stale answer is closed at once; draining a 200 event
      // stream would keep that connection open for as long as it lives.
      _discard(response);
      return;
    }
    if (response.statusCode == 404 && _oneMode) {
      // L20 stream: an older server has no GET /driver/stream: the two
      // streams at once, and the one stream is not asked again. SF-1: a
      // 404 `zone_not_found` (stale zoneId) is not an older server. MF-2:
      // the server sends {code: not_found, reason: zone_not_found}; that
      // try opens the two old streams (offers need no zone) without the
      // mark, and the next reopen or zone change asks the one stream again.
      String? reason;
      try {
        final body = await response.stream.bytesToString().timeout(
          requestTimeout,
        );
        final decoded = jsonDecode(body);
        if (decoded is Map && decoded['reason'] is String) {
          reason = decoded['reason'] as String;
        }
      } catch (_) {
        // No readable body: the route is missing.
      }
      if (generation != _generation) return;
      _oneMode = false;
      oneStream?.attached(false);
      if (reason == 'zone_not_found') {
        _oldStreamsOnce = true;
        unawaited(connect());
        return;
      }
      _oneStreamRefused = true;
      unawaited(connect());
      return;
    }
    if (response.statusCode != 200) {
      // An error body is not the feed.
      unawaited(response.stream.drain<void>().catchError((_) {}));
      if (response.statusCode == 401) {
        try {
          await renewSession?.call();
        } catch (_) {
          // The next try asks again.
        }
      }
      // D3 (fix plan 2026-11-13, G34 load): a busy server's 503 / 429
      // says when to come back (Retry-After, at most 60 s); the feed does
      // not ask sooner.
      _feedLost(
        atLeast: streamRetryAfter(response.statusCode, response.headers),
        // v0.18.150: a 401 the app renews is not a failed try.
        oneTry: !(response.statusCode == 401 && renewSession != null),
      );
      return;
    }
    if (_disposed || !_wanted) {
      _discard(response);
      return;
    }
    // D2 (fix plan 2026-11-13, owner R3): a 200 alone is not "connected".
    // The backoff starts again only after an event or 30 s up
    // ([streamConnectedAfter]); a feed the busy server ends right after
    // it opened is one more failed try.
    _openedAt = _now();
    _setLive(true);
    final linked = _oneMode ? oneStream : null;
    linked?.opened();
    if (_reloadOnOpen) {
      // Belt and braces after a lost feed: the open offers come again.
      _reloadOnOpen = false;
      unawaited(_load());
    }
    final owner = _FeedOwner(() => generation == _generation, _feedLost);
    _main = owner;
    _feed = owner.sub = _listenFeed(response, owner, linked);
  }

  /// Reads one feed's lines for [owner] (the main feed, or the return try of
  /// one_stream_backup.dart): offers to [ingest], settings events to
  /// [linked], and the loss to `owner.lost` while the owner is current.
  StreamSubscription<String> _listenFeed(
    http.StreamedResponse response,
    _FeedOwner owner,
    OneStreamLink? linked,
  ) {
    final data = StringBuffer();
    final main = identical(owner, _main);
    void quiet() {
      if (!owner.isCurrent()) return;
      unawaited(owner.sub?.cancelQuietly());
      if (identical(_feed, owner.sub)) _feed = null;
      owner.lost();
    }

    owner.idle?.cancel();
    owner.idle = Timer(feedIdleTimeout, quiet);
    // D12-5: only a received line shows the feed is alive.
    if (main) _lastLine = null;
    int? blockId;
    return response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            // Any line, the heartbeat comment too, shows the feed is alive.
            if (identical(owner, _main)) _lastLine = _now();
            owner.lines++;
            if (owner.upLongEnough) {
              final adopt = owner.connected;
              owner.connected = null;
              adopt?.call();
            }
            owner.idle?.cancel();
            owner.idle = Timer(feedIdleTimeout, quiet);
            if (line.startsWith('data:')) {
              data.write(line.substring(5).trim());
            } else if (line.startsWith('id:')) {
              // L20 stream: '<offer sequence>.<config version>'; the
              // offer half is this feed's cursor.
              blockId = int.tryParse(line.substring(3).trim().split('.').first);
            } else if (line.isEmpty && data.isEmpty) {
              // An `id:` with no data is the feed's cursor (SSE): a feed
              // opened without one says where it starts (`id: 0` when the
              // driver has no events yet), and a reconnect goes on from
              // there with `after=`, `after=0` too.
              final id = blockId;
              blockId = null;
              if (id != null) {
                _hasCursor = true;
                if (id > _lastSequence) _lastSequence = id;
              }
            } else if (line.isEmpty && data.isNotEmpty) {
              blockId = null;
              final raw = data.toString();
              data.clear();
              try {
                final event = jsonDecode(raw);
                if (event is Map) {
                  // A real event: the feed is connected (owner R3); a
                  // return try is adopted as the feed (v0.18.150).
                  final adopt = owner.connected;
                  owner.connected = null;
                  adopt?.call();
                  if (owner.isCurrent()) {
                    _reconnects = 0;
                    if (linked != null) {
                      _oneConnected = true;
                      _oneFailures = 0;
                    }
                  }
                  final kind = event['kind'];
                  if (linked != null &&
                      (kind == 'config_published' ||
                          kind == 'driver_reservations_changed' ||
                          kind == 'airport_queue_changed')) {
                    // L20 stream: a settings event, to the settings.
                    if (owner.isCurrent()) {
                      linked.deliver(Map<String, dynamic>.from(event));
                    }
                  } else {
                    ingest(Map<String, dynamic>.from(event));
                  }
                }
              } on FormatException {
                // A broken event is skipped; the next resync fixes the list.
              }
            }
          },
          onError: (_) {
            if (owner.isCurrent()) owner.lost();
          },
          onDone: () {
            if (owner.isCurrent()) owner.lost();
          },
          cancelOnError: true,
        );
  }

  /// When the open feed answered 200; null while none is open.
  DateTime? _openedAt;

  /// Owner R3: a feed that stayed open [streamConnectedAfter] was
  /// connected, so the next wait is the shortest again.
  void _endUptime() {
    final opened = _openedAt;
    _openedAt = null;
    if (opened != null && _now().difference(opened) >= streamConnectedAfter) {
      _reconnects = 0;
      // v0.18.150 review: the one stream counts as connected on time only
      // when it delivered at least one line (a heartbeat counts).
      if (_oneMode && (_main?.lines ?? 0) > 0) _oneFailures = 0;
    }
  }

  /// The feed is gone: not live, and it tries again after a while, never
  /// sooner than [atLeast] (the server's Retry-After).
  void _feedLost({Duration? atLeast, bool oneTry = true}) {
    // v0.18.150: a failed try of the one stream counts; at the limit the
    // two old streams open at once (a Retry-After of GET /driver/stream is
    // not theirs).
    final backup = _oneMode && _countOneTry(counts: oneTry);
    _stopIdle();
    _endUptime();
    _setLive(false);
    if (_disposed || !_wanted) return;
    _reloadOnOpen = true;
    _reconnect?.cancel();
    if (backup) {
      _reconnect = Timer(Duration.zero, () => unawaited(connect()));
      return;
    }
    final backoff = _reconnectDelay(_reconnects++);
    _reconnect = Timer(
      atLeast != null && atLeast > backoff ? atLeast : backoff,
      () => unawaited(connect()),
    );
  }

  /// Closes the feed and forgets the offers (the driver went offline: the
  /// server withdraws them). [connect] opens it again from [lastSequence].
  Future<void> disconnect() async {
    _wanted = false;
    _feedOpen = false;
    _generation++;
    _reconnect?.cancel();
    _reconnect = null;
    // The next Go online starts again from the shortest wait.
    _reconnects = 0;
    _oneFailures = 0;
    // v0.18.150: no backup timer or return try while offline; the backup
    // time left is checked on the next connect.
    _pauseBackup();
    _openedAt = null;
    _stopIdle();
    final feed = _feed;
    _feed = null;
    _setLive(false);
    _clear();
    // L20 stream: offline, the settings keep their own single stream.
    if (_oneMode) {
      _oneMode = false;
      oneStream?.attached(false);
    }
    await feed?.cancelQuietly();
  }

  /// Applies one feed event (`offer_created`, `offer_updated`,
  /// `offer_withdrawn`, or a trip's `assignment_locked`). Replays and
  /// duplicates (sequence ≤ the last one) are ignored.
  void ingest(Map<String, dynamic> json) {
    final event = OfferFeedEvent.tryParse(json);
    if (event == null || event.sequence <= _lastSequence) return;
    _lastSequence = event.sequence;
    _hasCursor = true;
    // Contract v0.8.0 §6.7: the server set the driver offline after the
    // row of missed Exclusive offers; the app goes offline too, unless it
    // happened before the driver's latest Go online (a replayed old one).
    if (json['driverOffline'] == true && !_staleOffline(json)) {
      onDriverOffline?.call();
    }
    final offer = event.offerJson;
    switch (event.kind) {
      case 'offer_created' || 'offer_updated' when offer != null:
        if (offer['status'] == null || offer['status'] == 'open') {
          if (offer['offerId'] case final String id) _cameDuringLoad.add(id);
          _upsert(offer);
        } else {
          final reason = OfferGoneReason.fromWire(offer['status']);
          _withdraw(offer['offerId'], reason);
          // Won, but no Accept on this phone knows it: Home asks.
          if (reason == OfferGoneReason.his &&
              acceptsUnderWay == 0 &&
              !_won.contains(offer['offerId'])) {
            acceptNotWon.value++;
          }
        }
      case 'offer_withdrawn' when offer != null:
        // An offer taken back is never his, whatever an older server says.
        final reason = OfferGoneReason.fromWire(offer['status']);
        _withdraw(
          offer['offerId'],
          reason == OfferGoneReason.his
              ? OfferGoneReason.claimedElsewhere
              : reason,
        );
      case 'assignment_locked' when event.tripId != null:
        for (final gone in [
          ..._offers.values,
          ..._nextTrips.values,
        ].where((item) => item.tripId == event.tripId)) {
          _withdraw(gone.id, OfferGoneReason.claimedElsewhere, emit: false);
        }
      default:
        return;
    }
    _emit();
  }

  void _upsert(Map<String, dynamic> json) {
    final RideOffer offer;
    try {
      offer = OfferWire.parse(json);
    } on FormatException {
      return;
    }
    (json['kind'] == 'next_trip' ? _nextTrips : _offers)[offer.id] = offer;
  }

  void _withdraw(Object? offerId, OfferGoneReason reason, {bool emit = false}) {
    if (offerId is! String) return;
    _goneDuringLoad.add(offerId);
    final gone = _offers.remove(offerId) ?? _nextTrips.remove(offerId);
    if (gone == null) return;
    if (!_withdrawals.isClosed) {
      _withdrawals.add(
        OfferWithdrawal(offerId: offerId, tripId: gone.tripId, reason: reason),
      );
    }
    if (emit) _emit();
  }

  void _emit() {
    if (!_nearby.isClosed) {
      _nearby.add(List<RideOffer>.unmodifiable(_offers.values));
    }
    if (!_next.isClosed) {
      _next.add(List<RideOffer>.unmodifiable(_nextTrips.values));
    }
  }

  RideOffer? _find(String offerId) => _offers[offerId] ?? _nextTrips[offerId];

  /// `POST /offers/{offerId}/accept` with the offer's version. A stale
  /// version is retried once with the server's.
  ///
  /// G4 decision 4 (contract v0.18.6 `driverOffers.acceptCheck`): when the
  /// answer is lost (a network error, or none within
  /// [acceptAnswerTimeout]) the app asks `GET /driver/offers/{offerId}`
  /// until it knows ([_checkLostAccept]) instead of guessing.
  @override
  Future<ClaimResult> claimOffer(String offerId) async {
    // An Accept still unanswered is asked again even after its offer
    // left the feed (it ran out locally): only the server says it is gone.
    final offer = _find(offerId) ?? _unanswered[offerId];
    if (offer == null) return const ClaimResult.unavailable();
    _unanswered[offerId] = offer;
    acceptsUnderWay++;
    final ClaimResult outcome;
    try {
      outcome =
          await _sendAccept(offerId, offer, offer.version) ??
          await _checkLostAccept(offerId, offer);
    } finally {
      acceptsUnderWay--;
    }
    if (outcome.isSuccess) _won.add(offerId);
    if (outcome.outcome != ClaimOutcome.networkError) {
      _unanswered.remove(offerId);
    }
    if (!outcome.isSuccess && !_disposed) acceptNotWon.value++;
    return outcome;
  }

  /// Counts the Accepts that ended without a clear "yours": Home then asks
  /// the server for his current trip (L-ACCEPT-HANG-4S).
  final ValueNotifier<int> acceptNotWon = ValueNotifier<int>(0);

  /// Accepts without their end yet, and those won: a won one opens its trip
  /// itself.
  int acceptsUnderWay = 0;
  int get acceptsWon => _won.length;
  final Set<String> _won = <String>{};

  /// Offers whose Accept got no answer yet (IN-DL.9 #524 a).
  final Map<String, RideOffer> _unanswered = <String, RideOffer>{};

  /// One Accept (and its one stale-version retry). Null: no answer.
  Future<ClaimResult?> _sendAccept(
    String offerId,
    RideOffer offer,
    int version, {
    bool afterCheck = false,
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final http.Response response;
      try {
        response = await _command(
          '/offers/${Uri.encodeComponent(offerId)}/accept',
          {'expectedVersion': version},
          timeout: acceptAnswerTimeout,
        );
      } catch (_) {
        return null;
      }
      final body = _json(response.body);
      switch (response.statusCode) {
        case 200:
          // The body is the trip (TripProjection); the offer already
          // carries its tripId, so the trip opens under the server's id.
          if (body != null && body['tripId'] is String) {
            onAccepted?.call(body);
          }
          _offers.remove(offerId);
          _nextTrips.remove(offerId);
          _emit();
          return ClaimResult.success(
            offer,
            afterCheck: afterCheck,
            kept: keptForLater(body),
          );
        case 409:
          final current = body?['projection'];
          final status = current is Map ? current['status'] : null;
          if (body?['code'] == 'version_mismatch' &&
              status == 'open' &&
              current is Map &&
              current['version'] is int &&
              attempt == 0) {
            version = current['version'] as int;
            continue;
          }
          // `claimed` is claimed by HIM (another driver's is
          // claimed_elsewhere): the Accept before this one landed, so the
          // check brings the trip.
          if (status == 'claimed') return null;
          _withdraw(offerId, OfferGoneReason.fromWire(status), emit: true);
          // J11 (v0.18.84): a cash offer he may not take while he owes
          // Movera at or over the limit; gone for him, not taken by another
          // driver (the 409's code is conflict too).
          if (OwesMoveraRefusal.fromConflict(body) case final owes?) {
            return ClaimResult.owesMovera(owes, afterCheck: afterCheck);
          }
          // L-CLASH-WORDS: a booked ride of his is too close to this one;
          // gone for him, not taken by another driver.
          if (body?['reason'] == 'reservation_clash') {
            return ClaimResult.clash(afterCheck: afterCheck);
          }
          return status == 'expired'
              ? ClaimResult.expired(afterCheck: afterCheck)
              : status == 'claimed_elsewhere' || body?['code'] == 'conflict'
              ? ClaimResult.alreadyClaimed(afterCheck: afterCheck)
              : ClaimResult.unavailable(afterCheck: afterCheck);
        case 404:
          _withdraw(offerId, OfferGoneReason.withdrawn, emit: true);
          return ClaimResult.unavailable(afterCheck: afterCheck);
        case 426:
          // v0.18.154 P16c: below the zone's minimum version; the offer
          // stays the server's, the app shows "Update Movera to continue".
          MinAppVersion.markServerSaid(body);
          return ClaimResult.unavailable(afterCheck: afterCheck);
        default:
          return const ClaimResult.networkError();
      }
    }
    return ClaimResult.unavailable(afterCheck: afterCheck);
  }

  /// The Accept's answer was lost. `GET /driver/offers/{offerId}` →
  /// `OfferCheck { offer, trip? }` every [acceptCheckEvery] for up to
  /// [acceptCheckFor]:
  /// - `claimed` with the trip: it is his, the trip opens;
  /// - `open` and not run out: the SAME Accept again, with the SAME
  ///   Idempotency-Key (the server answers the first one if it ran). Any
  ///   other `open` is asked again, it never means gone: it can be from
  ///   before the Accept landed;
  /// - anything else, or `404 offer_not_found`: gone ("Offer no longer
  ///   available", not a miss).
  /// No answer to any check: a network error, as before.
  Future<ClaimResult> _checkLostAccept(String offerId, RideOffer offer) async {
    // At most [acceptCheckFor] in all, on a stopwatch (a phone clock that
    // jumps does not stretch or cut it), and never more checks than fit
    // in it.
    final until = _CheckBudget(
      acceptCheckFor.inMicroseconds ~/ acceptCheckEvery.inMicroseconds,
      _stopwatch()..start(),
      acceptCheckFor,
      acceptCheckEvery,
    );
    // Fix plan 2026-11-13 (G34 load: answers 2–10 s late on a busy
    // server): a check that is not answered before the next one is due is
    // not forgotten; the answer of ANY check still open is used, so a busy
    // server's late "claimed" opens the trip.
    // L-ACCEPT-HANG-4S: the next check leaves [acceptCheckEvery] after the
    // last one STARTED, also while that one hangs.
    final checks = _LostAcceptChecks(_askOffer);
    try {
      return await _untilKnown(offerId, offer, checks, until);
    } finally {
      checks.close();
    }
  }

  /// One `GET /driver/offers/{offerId}` that [giveUp] ends.
  Future<http.Response> _askOffer(String offerId, Future<void> giveUp) async {
    final request = http.AbortableRequest(
      'GET',
      _uri('/driver/offers/${Uri.encodeComponent(offerId)}'),
      abortTrigger: giveUp,
    )..headers.addAll(await _headers());
    return http.Response.fromStream(await _client.send(request));
  }

  Future<ClaimResult> _untilKnown(
    String offerId,
    RideOffer offer,
    _LostAcceptChecks checks,
    _CheckBudget until,
  ) async {
    // The last check sent before the newest Accept: an "open" from it or an
    // older one is from before that Accept, and never sends another.
    var beforeAccept = 0;
    while (true) {
      checks.send(offerId);
      final next = until.take();
      // The last check has its [acceptCheckEvery] too, past the window.
      var last = next == null;
      checks.openFor(next ?? acceptCheckEvery, last: last);
      while (true) {
        final answer = await checks.next();
        if (answer == null) break;
        final (number, response) = answer;
        if (_disposed) return const ClaimResult.networkError();
        if (response.statusCode == 404) {
          _withdraw(offerId, OfferGoneReason.withdrawn, emit: true);
          return const ClaimResult.unavailable(afterCheck: true);
        }
        final body = response.statusCode == 200 ? _json(response.body) : null;
        final checked = body?['offer'];
        // A 5xx or a body that is not an OfferCheck: ask again.
        if (checked is! Map) continue;
        final status = checked['status'];
        final trip = body?['trip'];
        if (status == 'claimed' && trip is Map && trip['tripId'] is String) {
          onAccepted?.call(Map<String, dynamic>.from(trip));
          _offers.remove(offerId);
          _nextTrips.remove(offerId);
          _emit();
          return ClaimResult.success(
            offer,
            afterCheck: true,
            kept: keptForLater(trip),
          );
        }
        final expires = checked['expiresAt'] is String
            ? DateTime.tryParse(checked['expiresAt'] as String)
            : null;
        if (status == 'open') {
          // Read at the server before the newest Accept, or after the
          // offer's time on this phone: only the server says it is gone. No
          // new Accept past the window; a "claimed" is still read.
          if (number <= beforeAccept ||
              (expires != null && !expires.isAfter(_now())) ||
              until.over) {
            continue;
          }
          final again = await _sendAccept(
            offerId,
            offer,
            offer.version,
            afterCheck: true,
          );
          if (again != null && again.outcome != ClaimOutcome.networkError) {
            return again;
          }
          // Past the window no check follows, but a "claimed" that came
          // while this Accept was waited for is still read.
          if (until.over) last = true;
          beforeAccept = checks.sent;
          continue;
        }
        // The server's word: claimed_elsewhere, expired, withdrawn,
        // declined, or claimed without a trip (no longer his): gone.
        final reason = OfferGoneReason.fromWire(status);
        _withdraw(offerId, reason, emit: true);
        return switch (reason) {
          OfferGoneReason.claimedElsewhere || OfferGoneReason.his =>
            const ClaimResult.alreadyClaimed(afterCheck: true),
          OfferGoneReason.expired => const ClaimResult.expired(
            afterCheck: true,
          ),
          OfferGoneReason.withdrawn => const ClaimResult.unavailable(
            afterCheck: true,
          ),
        };
      }
      if (_disposed || last) return const ClaimResult.networkError();
    }
  }

  /// `POST /offers/{offerId}/decline` with the offer's version.
  ///
  /// Live sweep 2026-11-02 M-4: a 409 kept the card ("1 offer · radar").
  /// A stale version (`version_mismatch`, e.g. the Exclusive turned into a
  /// Radar offer) is declined again once with the server's version; an
  /// offer that is no longer open (`invalid_transition`) leaves with its
  /// reason, so the screen says it was removed. True when it is gone.
  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async {
    final offer = _find(offerId);
    if (offer == null) return false;
    var version = offer.version;
    try {
      for (var attempt = 0; attempt < 2; attempt++) {
        final response =
            await _command('/offers/${Uri.encodeComponent(offerId)}/decline', {
              'expectedVersion': version,
              if (reasonCode != null) 'reasonCode': reasonCode,
            });
        if (response.statusCode == 200) {
          _goneDuringLoad.add(offerId);
          _offers.remove(offerId);
          _nextTrips.remove(offerId);
          _emit();
          return true;
        }
        if (response.statusCode != 409) return false;
        final body = _json(response.body);
        final projection = body?['projection'];
        final status = projection is Map ? projection['status'] : null;
        final fresh = projection is Map ? projection['version'] : null;
        if (body?['code'] == 'version_mismatch' &&
            status == 'open' &&
            fresh is num &&
            attempt == 0) {
          version = fresh.toInt();
          continue;
        }
        // Already declined (an earlier tap): just gone.
        if (status == 'declined') {
          _goneDuringLoad.add(offerId);
          _offers.remove(offerId);
          _nextTrips.remove(offerId);
          _emit();
          return true;
        }
        // Not open any more (or unreadable): it is gone, with its reason.
        _withdraw(
          offerId,
          status == null || status == 'open'
              ? OfferGoneReason.withdrawn
              : OfferGoneReason.fromWire(status),
          emit: true,
        );
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  static Map<String, dynamic>? _json(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _reconnect?.cancel();
    _pauseBackup();
    _stopIdle();
    await _feed?.cancelQuietly();
    await _live.close();
    await _nearby.close();
    await _next.close();
    await _withdrawals.close();
  }
}

/// The checks after a lost Accept answer, and their answers in the order
/// they come. None is given up before the end: a slow line's first answer
/// may be the one that says "yours". So 11 at most are open at once
/// (0, 2 ... 20 s, [_CheckBudget]).
class _LostAcceptChecks {
  _LostAcceptChecks(this._ask);

  final Future<http.Response> Function(String offerId, Future<void> giveUp)
  _ask;
  final Map<int, Completer<void>> _open = <int, Completer<void>>{};
  final List<(int, http.Response)> _ready = <(int, http.Response)>[];
  Completer<void>? _wake;
  Timer? _timer;
  bool _over = false;
  bool _last = false;

  /// How many have left; the newest check's number.
  int sent = 0;

  void send(String offerId) {
    final number = ++sent;
    final giveUp = _open[number] = Completer<void>();
    unawaited(
      _ask(offerId, giveUp.future).then(
        (response) {
          // Given up meanwhile: not used any more.
          if (_open.remove(number) == null) return;
          _ready.add((number, response));
          _awake();
        },
        onError: (Object _) {
          _open.remove(number);
          _awake();
        },
      ),
    );
  }

  /// Until the next check is due: [next] answers null after [wait].
  /// After the [last] check also at once when none is open any more.
  void openFor(Duration wait, {required bool last}) {
    _timer?.cancel();
    _over = false;
    _last = last;
    _timer = Timer(wait, () {
      _over = true;
      _awake();
    });
  }

  /// The next answer of any check, each once; null when the wait is over.
  Future<(int, http.Response)?> next() async {
    while (_ready.isEmpty) {
      if (_over || (_last && _open.isEmpty)) return null;
      await (_wake ??= Completer<void>()).future;
    }
    return _ready.removeAt(0);
  }

  void close() {
    _timer?.cancel();
    _open.keys.toList().forEach(_giveUp);
  }

  void _giveUp(int number) => _open.remove(number)?.complete();

  void _awake() {
    _wake?.complete();
    _wake = null;
  }
}

/// The checks after a lost Accept answer still allowed
/// (`checkForSeconds / checkEverySeconds`, 10 after the first).
class _CheckBudget {
  _CheckBudget(this._left, this._watch, this._window, this._every);

  int _left;
  final Stopwatch _watch;
  final Duration _window;
  final Duration _every;

  /// The [_window] (`checkForSeconds`) has run out.
  bool get over => _watch.elapsed >= _window;

  /// When the next check is due: after [_every], or when the window ends
  /// if that is sooner; null when the last one has left.
  Duration? take() {
    final left = _window - _watch.elapsed;
    if (left <= Duration.zero || _left <= 0) return null;
    _left--;
    return left < _every ? left : _every;
  }
}
