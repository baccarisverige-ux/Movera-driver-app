// Every step a driver sends, on a bad line: the screen ends where the SERVER
// is, within 90 s and without a restart, and the server does the step once.
//
// One table: each step x each moment. All waiting is the test's fake time.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/ride/cancel_reasons.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/home/components/home_island_notices.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

import '../../integration_test/hold_ride_button.dart';
import '../s6/s6_harness.dart';

const _before = ActiveRideStage.headingToPickup;
const _waiting = ActiveRideStage.waitingForRider;
const _driving = ActiveRideStage.onTrip;

enum _Step {
  arrive('arrive', 'driver_to_pickup', _before, _waiting),
  board('board', 'arrived', _waiting, _driving),
  start('start', 'arrived', _waiting, _driving),
  complete('complete', 'in_trip', _driving, null),
  noShow('no-show', 'arrived', _waiting, null),
  cancelBefore('cancel', 'driver_to_pickup', _before, null),
  cancelOnBoard('cancel', 'in_trip', _driving, null);

  const _Step(this.verb, this.from, this.shown, this.then);
  final String verb;
  final String from;

  /// The screen before the step, and after it; null = the trip screen is
  /// gone.
  final ActiveRideStage shown;
  final ActiveRideStage? then;
}

enum _Moment {
  lost('(a) done on the server, the answer lost'),
  never('(b) never arrived'),
  late('(c) done, its news first, the answer 12 s later'),
  background('(d) the answer lost, the app in the background and back'),
  again('(e) the answer lost, the step pressed again');

  const _Moment(this.words);
  final String words;
}

enum _Line { good, answerLost, down, slow, held, broken }

/// As the server: a step is done once per key, and only from its state.
class _Server extends FakeServer {
  _Line line = _Line.good;
  String? verb;

  /// The stream says nothing about the step either.
  bool silent = false;

  /// The trip cannot be read either.
  bool readsDown = false;

  /// What a [_Line.held] step is answered, when the test says so; the
  /// server does not do it.
  final Completer<http.StreamedResponse> heldAnswer = Completer();

  /// Movera takes the ride back.
  void takeBack() {
    trip = null;
    activeTripId = null;
    eventsMode = 'gone';
    for (final c in connections) {
      if (!c.closed) unawaited(c.close());
    }
  }

  final List<String> applied = [];
  final Map<String, Map<String, Object?>> _first = {};

  static const _next = {
    'head-to-pickup': ({'accepted'}, 'driver_to_pickup'),
    'arrive': ({'driver_to_pickup'}, 'arrived'),
    'board': ({'arrived'}, 'rider_onboard'),
    'start': ({'rider_onboard'}, 'in_trip'),
    'complete': ({'in_trip', 'approaching_dropoff'}, 'completed'),
    'no-show': ({'arrived'}, 'no_show'),
  };

  final _at = DateTime.now()
      .toUtc()
      .subtract(const Duration(minutes: 20))
      .toIso8601String();

  @override
  void change(
    String status, {
    String kind = 'trip_projection',
    Map<String, Object?> extra = const {},
    bool send = true,
    String tripKind = 'now',
  }) => super.change(
    status,
    kind: kind,
    extra: {
      'terms': {
        'currency': 'SEK',
        'freeWaitMin': 0,
        'waitPerMin': money(500),
        'noShowAfterMin': 0,
        'noShowFee': money(5000),
      },
      if (status == 'arrived')
        'waiting': {
          'arrivedAt': _at,
          'freeUntil': _at,
          'noShowAt': _at,
          'chargedSeconds': 0,
        },
      // src/trips/projection.ts: a trip that ends with the rider on board carries
      // its finish.
      if (status == 'completed' || status == 'cancelled_by_driver')
        'finish': {
          'endedEarly': status != 'completed',
          if (status != 'completed') 'endedBy': 'driver',
          'total': money(6800),
          'driverTotal': money(5400),
          'ratingAllowed': true,
        },
      ...extra,
    },
    send: send && !silent,
    tripKind: tripKind,
  );

  http.StreamedResponse _json(int status, Object? body) =>
      http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(body))),
        status,
        headers: {'content-type': 'application/json'},
      );

  http.StreamedResponse _do(String verb, String key) {
    if (_first[key] case final first?) return _json(200, first);
    final now = trip;
    if (now == null) {
      return _json(404, {'code': 'not_found', 'reason': 'trip_not_found'});
    }
    final status = now['status']! as String;
    http.StreamedResponse done(Map<String, Object?> answer) {
      applied.add(verb);
      return _json(200, _first[key] = answer);
    }

    if (verb == 'cancel') {
      if (status != 'in_trip' && status != 'rider_onboard') {
        final version = (now['version']! as int) + 1;
        trip = null;
        activeTripId = null;
        eventsMode = 'gone';
        if (!silent) {
          for (final c in connections) {
            if (!c.closed) unawaited(c.close());
          }
        }
        return done({...now, 'status': 'searching', 'version': version});
      }
      change('cancelled_by_driver');
      return done(trip!);
    }
    final rule = _next[verb];
    if (rule == null || !rule.$1.contains(status)) {
      return _json(409, {
        'code': 'invalid_transition',
        'message': 'no',
        'projection': now,
      });
    }
    change(rule.$2);
    return done(trip!);
  }

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) async {
    final path = request.url.path;
    if (path.endsWith('/complete-preview')) {
      return _json(404, {'code': 'not_found'});
    }
    if (readsDown && path == '/api/v1/trips/$tripId') {
      throw http.ClientException('no connection');
    }
    if (request.method != 'POST' || !path.startsWith('/api/v1/trips/')) {
      return super.handle(request);
    }
    seen.add(request);
    final sent = path.split('/').last;
    final now = sent == verb ? line : _Line.good;
    if (now == _Line.down) throw http.ClientException('no connection');
    if (now == _Line.held) return heldAnswer.future;
    final answer = _do(
      sent,
      request.headers.entries
          .firstWhere((h) => h.key.toLowerCase() == 'idempotency-key')
          .value,
    );
    if (now == _Line.answerLost) throw http.ClientException('answer lost');
    if (now == _Line.slow) {
      await Future<void>.delayed(const Duration(seconds: 12));
    }
    return answer;
  }
}

class _H extends Harness {
  _H(super.tester);
  final _Server _server = _Server();
  @override
  _Server get server => _server;

  Finder _key(String name) => find.byKey(ValueKey<String>(name));

  /// The stage the trip screen shows; null when it is not there.
  ActiveRideStage? get stage {
    if (find.byType(AcceptRide).evaluate().isEmpty) return null;
    for (final s in ActiveRideStage.values) {
      if (_key('active-ride-panel-${s.name}').evaluate().isNotEmpty) return s;
    }
    return null;
  }

  Future<void> _tap(String name) async {
    await tester.ensureVisible(_key(name));
    await frames(const Duration(milliseconds: 300));
    await tester.tap(_key(name));
    await frames(const Duration(seconds: 1));
  }

  Future<void> openAt(_Step step, {String? from}) async {
    for (final s in const [
      'accepted',
      'driver_to_pickup',
      'arrived',
      'rider_onboard',
      'in_trip',
    ]) {
      server.change(s, send: false);
      if (s == (from ?? step.from)) break;
    }
    server.activeTripId = tripId;
    await rides.save(savedTrip(step.shown));
    await openHome();
    await frames(const Duration(seconds: 2));
    expect(stage, step.shown);
  }

  /// The step as the driver does it on the screen.
  Future<void> press(_Step step) async {
    unawaited(
      tester
          .widget<SlidingUpPanel>(find.byType(SlidingUpPanel).last)
          .controller!
          .open(),
    );
    await frames(const Duration(seconds: 2));
    switch (step) {
      case _Step.arrive:
        await _tap('active-ride-arrived-button');
      case _Step.board || _Step.start || _Step.complete:
        final finish = find.text('Finish ride');
        // The sheet he confirms the finish on may still be there.
        if (finish.evaluate().isEmpty) {
          await tester.ensureVisible(heldRideButton);
          await holdRideButton(tester, heldRideButton);
        }
        if (step == _Step.complete) {
          await frames(const Duration(seconds: 1));
          await tester.tap(finish);
        }
      case _Step.noShow:
        await _tap('active-ride-wait-phase');
        await _tap('waiting-no-show-cancel');
        await _tap('confirm-trip-cancellation');
      case _Step.cancelBefore || _Step.cancelOnBoard:
        await _tap('current-trip-more');
        await _tap('active-ride-cancel-option');
        await _tap(
          step == _Step.cancelBefore
              ? 'trip-cancel-reason-driver_emergency_before_start'
              : 'trip-cancel-reason-rider_requested_early_end',
        );
        await _tap('confirm-trip-cancellation');
    }
    await frames(const Duration(seconds: 1));
  }

  /// [total] with the stream alive but without news.
  Future<void> run(Duration total) async {
    for (var s = 0; s < total.inSeconds; s += 10) {
      server.live?.heartbeat();
      await frames(const Duration(seconds: 10));
    }
  }

  Future<void> backgroundAndBack() async {
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ].forEach(lifecycle);
    await frames(const Duration(seconds: 5));
    [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(lifecycle);
  }
}

Map<String, Object?> _row(String status) => {
  'tripId': 'trp_b',
  'status': status,
  'version': 3,
  'scheduledAt': DateTime.now()
      .toUtc()
      .add(const Duration(hours: 9))
      .toIso8601String(),
  'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'Sergels torg 1'},
  'dropoff': {'lat': 59.34, 'lng': 18.08, 'address': 'Kungsgatan 40'},
  'mustBeOnlineAt': DateTime.now()
      .toUtc()
      .add(const Duration(hours: 8))
      .toIso8601String(),
  'categoryId': 'economy',
  'earnings': money(20000),
};

/// The booked rides: whose trp_b is.
class _Booked extends FakeServer {
  _Line line = _Line.good;
  bool his = false;
  bool listDown = false;

  /// What a [_Line.broken] request is answered, and whether the server did
  /// it before that.
  int trouble = 500;
  bool doneInTrouble = true;
  final List<String> applied = [];
  final Set<String> _keys = {};

  http.StreamedResponse _json(int status, Object? body) =>
      http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(body))),
        status,
        headers: {'content-type': 'application/json'},
      );

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) async {
    final path = request.url.path;
    const base = '/api/v1/driver/reservations';
    if (path == base) {
      if (listDown) throw http.ClientException('no connection');
      final mine = request.url.queryParameters['scope'] == 'accepted';
      return _json(200, {
        'items': [if (mine == his) _row(his ? 'accepted' : 'requested')],
        'nextCursor': null,
      });
    }
    if (request.method != 'POST' || !path.startsWith('$base/')) {
      return super.handle(request);
    }
    if (line == _Line.down) throw http.ClientException('no connection');
    final verb = path.split('/').last;
    final key = request.headers.entries
        .firstWhere((h) => h.key.toLowerCase() == 'idempotency-key')
        .value;
    if (line == _Line.broken && !doneInTrouble) {
      return _json(trouble, {'code': 'unavailable'});
    }
    if (_keys.add(key)) {
      if (his == (verb == 'accept')) {
        return _json(409, {'code': 'conflict', 'reason': 'taken'});
      }
      his = verb == 'accept';
      applied.add(verb);
    }
    if (line == _Line.answerLost) throw http.ClientException('answer lost');
    if (line == _Line.broken) return _json(trouble, {'code': 'unavailable'});
    if (line == _Line.slow) {
      await Future<void>.delayed(const Duration(seconds: 12));
    }
    return _json(200, {'tripId': 'trp_b', 'status': 'accepted', 'version': 4});
  }
}

class _B extends Harness {
  _B(super.tester);
  final _Booked _server = _Booked();
  @override
  _Booked get server => _server;

  bool get isHis => ScheduledRideStore.upcoming.any((r) => r.id == 'trp_b');

  /// His Scheduled rides, over Home.
  Future<void> openList({required bool accepted}) async {
    unawaited(
      Navigator.of(tester.element(find.byType(Scaffold).first)).push(
        MaterialPageRoute<void>(
          builder: (_) => ScheduledRidesScreen(accepted: accepted),
        ),
      ),
    );
    await frames(const Duration(seconds: 1));
  }

  Future<void> _tapLast(Finder what) async {
    await tester.ensureVisible(what.last);
    await frames(const Duration(milliseconds: 300));
    await tester.tap(what.last);
    await frames(const Duration(milliseconds: 600));
  }

  Future<void> tapAccept() async {
    await _tapLast(find.textContaining('Sergels torg'));
    await _tapLast(find.byType(FilledButton));
  }

  Future<void> tapGiveBack() async {
    await _tapLast(find.textContaining('Sergels torg'));
    await _tapLast(find.text(tr.schedCancelReservation));
    await _tapLast(
      find.text(
        CancelReasons.current.of(CancelReasonGroup.scheduled).first.title,
      ),
    );
    await _tapLast(find.text(tr.navContinue));
    await _tapLast(find.text(tr.schedCancelReservation));
  }
}

void main() {
  for (final step in _Step.values) {
    for (final moment in _Moment.values) {
      testWidgets('${step.name} ${moment.words}', (tester) async {
        final h = _H(tester);
        await h.openAt(step);
        h.server
          ..verb = step.verb
          ..silent = moment != _Moment.late
          ..line = switch (moment) {
            _Moment.never => _Line.down,
            _Moment.late => _Line.slow,
            _ => _Line.answerLost,
          };
        await h.press(step);
        switch (moment) {
          case _Moment.never:
            await h.run(const Duration(seconds: 90));
            expect(h.server.applied, isNot(contains(step.verb)));
            // The first half of a Start is there: the rider is on board.
            if (step != _Step.start) {
              expect(h.stage, step.shown, reason: 'still there on the server');
            }
            h.server
              ..line = _Line.good
              ..silent = false;
            if (h.stage == step.shown) await h.press(step);
          case _Moment.background:
            await h.backgroundAndBack();
          case _Moment.again:
            h.server.line = _Line.good;
            if (h.stage == step.shown) await h.press(step);
          case _Moment.lost || _Moment.late:
        }
        await h.run(const Duration(seconds: 90));
        final shown = h.stage;
        final applied = [...h.server.applied];
        final status = h.server.trip?['status'];
        await h.leave();
        expect(shown, step.then, reason: 'the server is at $status');
        expect(
          applied.where((verb) => verb == step.verb),
          hasLength(1),
          reason: 'done once',
        );
        if (step.then == _driving) expect(status, 'in_trip');
      });
    }
  }

  testWidgets('a cancel without an answer, the line stays down, he opens the '
      'reasons again: the trip closes under them when the line is back', (
    tester,
  ) async {
    final h = _H(tester);
    await h.openAt(_Step.cancelBefore);
    h.server
      ..verb = 'cancel'
      ..silent = true
      ..line = _Line.answerLost
      ..readsDown = true;
    await h.press(_Step.cancelBefore);
    await h.run(const Duration(seconds: 30));
    expect(h.stage, _before, reason: 'nobody said anything yet');
    await h._tap('current-trip-more');
    await h._tap('active-ride-cancel-option');
    expect(
      h._key('trip-cancel-reason-driver_emergency_before_start'),
      findsOneWidget,
    );
    h.server.readsDown = false;
    await h.run(const Duration(seconds: 90));
    final shown = h.stage;
    final reasons = h
        ._key('trip-cancel-reason-driver_emergency_before_start')
        .evaluate()
        .length;
    await h.leave();
    expect(shown, isNull);
    expect(reasons, 0);
    expect(h.server.applied, ['cancel']);
  });

  testWidgets('a cancel that never arrived, and Movera takes the ride back '
      'later: it is told as taken back, not as his cancel', (tester) async {
    final h = _H(tester);
    await h.openAt(_Step.cancelBefore);
    h.server
      ..verb = 'cancel'
      ..line = _Line.down;
    await h.press(_Step.cancelBefore);
    await h.run(const Duration(seconds: 30));
    expect(h.stage, _before, reason: 'still his');
    h.server.takeBack();
    await h.run(const Duration(seconds: 30));
    final shown = h.stage;
    final told = h.islandTitles;
    await h.leave();
    expect(shown, isNull);
    expect(told, contains(HomeIslandNotices.tripRemoved.title));
    expect(h.server.applied, isEmpty);
  });

  for (final accept in [true, false]) {
    for (final moment in _Moment.values) {
      testWidgets('${accept ? 'accept' : 'give back'} a booked ride '
          '${moment.words}', (tester) async {
        final h = _B(tester);
        h.server.his = !accept;
        await h.openHome();
        final live = h.live.reservations;
        await ScheduledRideStore.syncFromServer(live);
        expect(h.isHis, !accept);
        if (!accept) await h.openList(accepted: true);

        Future<void> press() async {
          if (accept) {
            unawaited(claimBookedRide(live, 'trp_b'));
          } else {
            await h.tapGiveBack();
          }
        }

        h.server
          ..listDown = true
          ..line = switch (moment) {
            _Moment.never => _Line.down,
            _Moment.late => _Line.slow,
            _ => _Line.answerLost,
          };
        await press();
        await h.frames(const Duration(seconds: 15));
        h.server
          ..listDown = false
          ..line = _Line.good;
        if (moment == _Moment.background) {
          h.lifecycle(AppLifecycleState.inactive);
          h.lifecycle(AppLifecycleState.hidden);
          h.lifecycle(AppLifecycleState.paused);
          await h.frames(const Duration(seconds: 5));
          h.lifecycle(AppLifecycleState.hidden);
          h.lifecycle(AppLifecycleState.inactive);
          h.lifecycle(AppLifecycleState.resumed);
        }
        if (moment == _Moment.never || moment == _Moment.again) {
          if (moment == _Moment.never) expect(h.server.applied, isEmpty);
          if (h.isHis != accept) await press();
        }
        await h.frames(const Duration(seconds: 90));
        if (moment == _Moment.late && accept) {
          // Its answer came: the tap's own screen moves the ride.
          await ScheduledRideStore.syncFromServer(live);
        }
        final shown = h.isHis;
        final applied = [...h.server.applied];
        await h.leave();
        expect(shown, accept);
        expect(applied, [if (accept) 'accept' else 'release']);
      });
    }
  }

  // Booked ride, Accept: the server answers that it is in trouble. Nobody
  // said whether the ride is his.
  for (final trouble in [500, 503, 408]) {
    for (final done in [true, false]) {
      testWidgets('accept a booked ride, answered $trouble, '
          '${done ? 'done' : 'not done'} on the server: nothing says it is '
          'gone, and the list ends where the server is', (tester) async {
        final h = _B(tester);
        await h.openHome();
        await ScheduledRideStore.syncFromServer(h.live.reservations);
        await h.openList(accepted: false);
        h.server
          ..trouble = trouble
          ..doneInTrouble = done
          ..line = _Line.broken
          ..listDown = true;
        await h.tapAccept();
        await h.frames(const Duration(seconds: 1));
        final gone = find.text(tr.islandNoLongerAvailable).evaluate().length;
        final offered = ScheduledRideStore.openRequests.value == 1;
        await h.frames(const Duration(seconds: 20));
        h.server
          ..listDown = false
          ..line = _Line.good;
        await h.frames(const Duration(seconds: 40));
        final his = h.isHis;
        final still = ScheduledRideStore.openRequests.value == 1;
        await h.leave();
        expect(gone, 0, reason: 'nobody said so');
        expect(offered, isTrue, reason: 'it stays until the server says it');
        expect(his, done);
        expect(still, !done);
        expect(h.server.applied, [if (done) 'accept']);
      });
    }
  }

  testWidgets('accept a booked ride, answered that another driver has it: '
      'no longer available, at once', (tester) async {
    final h = _B(tester);
    await h.openHome();
    await ScheduledRideStore.syncFromServer(h.live.reservations);
    await h.openList(accepted: false);
    h.server.his = true;
    await h.tapAccept();
    final gone = find.text(tr.islandNoLongerAvailable).evaluate().length;
    await h.leave();
    expect(gone, 1);
  });

  /// On the trip screen; the server has only the first half of his Start.
  Future<_H> halfStarted(WidgetTester tester) async {
    final h = _H(tester);
    await h.openAt(_Step.cancelOnBoard, from: 'rider_onboard');
    return h;
  }

  testWidgets('the rider is on board, half started, and his cancel never '
      'arrives: the app starts nothing by itself', (tester) async {
    final h = await halfStarted(tester);
    h.server
      ..verb = 'cancel'
      ..line = _Line.down;
    await h.press(_Step.cancelOnBoard);
    await h.run(const Duration(seconds: 60));
    final applied = [...h.server.applied];
    final stage = h.stage;
    h.server.line = _Line.good;
    await h.press(_Step.cancelOnBoard);
    await h.run(const Duration(seconds: 30));
    final end = h.stage;
    await h.leave();
    expect(applied, isEmpty, reason: 'his last press was Cancel');
    expect(stage, _driving, reason: 'the rider is on board on the server');
    expect(end, isNull);
    expect(h.server.applied, ['cancel']);
  });

  testWidgets('his Start is half sent, the line stays down, and then he '
      'cancels: no Start follows by itself', (tester) async {
    final h = _H(tester);
    await h.openAt(_Step.start);
    h.server
      ..verb = 'start'
      ..silent = true
      ..readsDown = true
      ..line = _Line.down;
    await h.press(_Step.start);
    expect(h.server.applied, ['board']);
    h.server.verb = 'cancel';
    await h.press(_Step.cancelBefore);
    h.server.readsDown = false;
    await h.run(const Duration(seconds: 60));
    final applied = [...h.server.applied];
    final stage = h.stage;
    await h.leave();
    expect(applied, ['board']);
    expect(stage, _driving);
  });

  testWidgets('half started, and Finish is pressed: the Start is finished '
      'inside it, and the trip ends', (tester) async {
    final h = await halfStarted(tester);
    await h.press(_Step.complete);
    await h.run(const Duration(seconds: 30));
    final shown = h.stage;
    await h.leave();
    expect(shown, isNull);
    expect(h.server.applied, ['start', 'complete']);
  });

  http.StreamedResponse refused(int status, String reason) =>
      http.StreamedResponse(
        Stream.value(
          utf8.encode(jsonEncode({'code': 'conflict', 'reason': reason})),
        ),
        status,
        headers: {'content-type': 'application/json'},
      );

  for (final told in ['the stream closes', 'the news says so']) {
    testWidgets('Movera takes the ride back while his cancel waits ($told), '
        'and the cancel is refused: the trip closes, told as taken back', (
      tester,
    ) async {
      final h = _H(tester);
      await h.openAt(_Step.cancelBefore);
      h.server
        ..verb = 'cancel'
        ..line = _Line.held;
      await h.press(_Step.cancelBefore);
      if (told == 'the stream closes') {
        h.server.takeBack();
      } else {
        h.server
          ..change('searching')
          ..trip = null
          ..activeTripId = null;
      }
      await h.run(const Duration(seconds: 5));
      h.server.heldAnswer.complete(refused(409, 'invalid_transition'));
      await h.run(const Duration(seconds: 30));
      final shown = h.stage;
      final titles = h.islandTitles;
      final reads = h.server.seen
          .where((r) => r.url.path == '/api/v1/trips/$tripId')
          .length;
      await h.run(const Duration(seconds: 30));
      final later = h.server.seen
          .where((r) => r.url.path == '/api/v1/trips/$tripId')
          .length;
      await h.leave();
      expect(shown, isNull, reason: 'it is not his any more');
      expect(titles, contains(HomeIslandNotices.tripRemoved.title));
      expect(h.server.applied, isEmpty);
      expect(later, reads, reason: 'read once, not on and on');
    });
  }

  testWidgets('his cancel is refused and nobody took the ride back: he is '
      'still on it, and nothing is read', (tester) async {
    final h = _H(tester);
    await h.openAt(_Step.cancelBefore);
    h.server
      ..verb = 'cancel'
      ..line = _Line.held;
    await h.press(_Step.cancelBefore);
    int reads() => h.server.seen
        .where((r) => r.url.path == '/api/v1/trips/$tripId')
        .length;
    final before = reads();
    h.server.heldAnswer.complete(refused(409, 'cancel_not_now'));
    await h.run(const Duration(seconds: 30));
    final shown = h.stage;
    final after = reads();
    await h.leave();
    expect(shown, _before);
    expect(after, before);
  });
}
