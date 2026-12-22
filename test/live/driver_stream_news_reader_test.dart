// LiveTripNews in the real stream reader with the real trip commands: what
// is handed to the screen after the driver's own tap, and what stays dropped.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/live/api_driver_realtime.dart';
import 'package:movera/core/live/live_trip_commands.dart';
import 'package:movera/core/realtime/driver_realtime.dart';

void main() {
  final origin = Uri.parse('https://api.test.movera.se');
  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  // The phone's clock in these tests.
  final now = DateTime.utc(2026, 11, 19, 16, 10, 30);
  const askedAt = '2026-11-19T16:10:00Z';
  const answerBy = '2026-11-19T16:12:00Z';

  late List<FutureOr<http.Response> Function(http.Request)> answers;
  late LiveTripCommands trips;
  late ApiDriverRealtime realtime;
  late List<StreamController<List<int>>> streams;
  late List<DriverRealtimeEvent> events;
  late StreamSubscription<DriverRealtimeEvent> sub;

  setUp(() {
    answers = [];
    streams = [];
    events = [];
    final tokens = MemoryTokenStore()..save(access: 'a1', refresh: 'r1');
    trips = LiveTripCommands(
      api: ApiClient(
        client: MockClient((request) async => answers.removeAt(0)(request)),
        baseUri: origin,
        tokens: tokens,
      ),
    );
    realtime = ApiDriverRealtime(
      client: MockClient.streaming((request, _) async {
        final stream = StreamController<List<int>>();
        streams.add(stream);
        return http.StreamedResponse(stream.stream, 200);
      }),
      apiBase: origin.replace(path: '/api/v1'),
      accessToken: tokens.readAccess,
      trips: trips,
      reconnectDelay: (_) => Duration.zero,
      now: () => now,
    );
  });
  tearDown(() async {
    await sub.cancel();
    realtime.dispose();
  });

  Map<String, dynamic> check(
    String checkId, {
    String answerBy = answerBy,
    Map<String, dynamic> answers = const <String, dynamic>{},
  }) => {
    'checkId': checkId,
    'trigger': 'long_stop',
    'askedAt': askedAt,
    'answerBy': answerBy,
    'answers': answers,
  };

  Map<String, dynamic> trip(
    String status,
    int version, [
    Map<String, dynamic> more = const {},
  ]) => {'tripId': 't1', 'status': status, 'version': version, ...more};

  Future<void> send(
    int sequence,
    Map<String, dynamic> projection, {
    String kind = 'trip_projection',
  }) async {
    final envelope = {
      'eventId': 'e$sequence',
      'tripId': 't1',
      'sequence': sequence,
      'version': projection['version'],
      'kind': kind,
      'occurredAt': askedAt,
      'serverTime': askedAt,
      'projection': projection,
    };
    streams.last.add(
      utf8.encode('id: $sequence\ndata: ${jsonEncode(envelope)}\n\n'),
    );
    await pumpEventQueue();
  }

  Future<void> listen([String tripId = 't1']) async {
    sub = realtime.subscribe(tripId).listen(events.add);
    await pumpEventQueue();
  }

  /// This phone's own Start: board (rider_onboard v8), start (in_trip v9).
  Future<void> ownStart() async {
    trips.observe({'tripId': 't1', 'status': 'arrived', 'version': 7});
    answers
      ..add(
        (_) => json(200, {
          'tripId': 't1',
          'status': 'rider_onboard',
          'version': 8,
        }),
      )
      ..add(
        (_) => json(200, {'tripId': 't1', 'status': 'in_trip', 'version': 9}),
      );
    expect((await trips.start('t1')).ok, isTrue);
  }

  Iterable<DriverRealtimeEvent> withCheck(String checkId) =>
      events.where((e) => e.live?.rideCheck?.checkId == checkId);

  const waiting = {
    'arrivedAt': '2026-11-19T16:00:00Z',
    'freeUntil': '2026-11-19T16:05:00Z',
    'noShowAt': '2026-11-19T16:05:00Z',
  };
  Map<String, dynamic> away(String since) => {
    'waiting': {
      ...waiting,
      'away': {'since': since},
    },
  };
  Map<String, dynamic> back(int seconds) => {
    'waiting': {...waiting, 'pausedSeconds': seconds},
  };

  Future<void> ownArrived() async {
    trips.observe(trip('driver_to_pickup', 6));
    answers.add((_) => json(200, trip('arrived', 7, {'waiting': waiting})));
    expect((await trips.arrive('t1')).ok, isTrue);
  }

  test('after own Arrived: the echo is dropped, the pause passes once and '
      'without a status, the same pause again is dropped', () async {
    await ownArrived();
    await listen();
    await send(10, trip('arrived', 7, {'waiting': waiting}));
    expect(events, isEmpty);
    await send(11, trip('arrived', 7, away(askedAt)));
    expect(events, hasLength(1));
    expect(events.single.status, isNull);
    expect(events.single.projection!.containsKey('status'), isFalse);
    expect(events.single.live!.waiting!.paused, isTrue);
    await send(12, trip('arrived', 7, away(askedAt)));
    expect(events, hasLength(1));
    await send(13, trip('arrived', 7, back(60)));
    expect(events, hasLength(2));
    expect(events.last.live!.waiting!.paused, isFalse);
    expect(trips.projectionOf('t1')!['waiting'], back(60)['waiting']);
  });

  test('the echo before the answer to the tap is no news; the answer then '
      'changes nothing, and the next news passes', () async {
    trips.observe(trip('driver_to_pickup', 6));
    final answer = Completer<http.Response>();
    answers.add((_) => answer.future);
    await listen();
    final tap = trips.arrive('t1');
    await pumpEventQueue();
    await send(10, trip('arrived', 7, {'waiting': waiting}));
    expect(events, isEmpty);
    answer.complete(json(200, trip('arrived', 7, {'waiting': waiting})));
    expect((await tap).ok, isTrue);
    expect(events, isEmpty);
    await send(11, trip('arrived', 7, away(askedAt)));
    expect(events.single.live!.waiting!.paused, isTrue);
  });

  test('a replay after a reading that was newer ends as the server has '
      'it', () async {
    await ownArrived();
    await listen();
    trips.observe(trip('arrived', 7, back(60)));
    await send(11, trip('arrived', 7, away(askedAt)));
    await send(12, trip('arrived', 7, back(60)));
    expect(events.last.live!.waiting!.paused, isFalse);
    expect(events.last.live!.waiting!.pausedSeconds, 60);
    expect(trips.projectionOf('t1')!['waiting'], back(60)['waiting']);
  });

  test('an older version stays dropped, a newer one passes whole', () async {
    await ownArrived();
    await listen();
    await send(11, trip('arrived', 6, away(askedAt)));
    expect(events, isEmpty);
    await send(12, trip('arrived', 8, away(askedAt)));
    expect(events.single.status, TripStatus.arrived);
  });

  test('own cancel and own Finish: changed waiting on their echo is '
      'dropped', () async {
    await ownArrived();
    await listen();
    answers.add((_) => json(200, trip('searching', 8)));
    expect((await trips.cancel('t1', reasonCode: 'other')).ok, isTrue);
    await send(11, trip('searching', 8, back(5)));
    await send(12, trip('searching', 8, back(6)), kind: 'driver_cancelled');
    expect(events, isEmpty);
    trips.observe(trip('in_trip', 9));
    answers.add((_) => json(200, trip('completed', 10)));
    expect((await trips.complete('t1')).ok, isTrue);
    await send(13, trip('completed', 10, back(7)));
    expect(events, isEmpty);
  });

  test('a Ride Check question passes whole and once, also next to new stop '
      'content; the same event is not cut to the content', () async {
    await ownStart();
    await listen();
    final stop = {
      'stops': [
        {'lat': 59.3, 'lng': 18.0, 'arrivedAt': askedAt},
      ],
    };
    final question = {...stop, 'rideCheck': check('srv_a')};
    await send(20, trip('in_trip', 9, question));
    expect(events.single.status, TripStatus.inTrip);
    expect(withCheck('srv_a'), hasLength(1));
    await send(21, trip('in_trip', 9, question));
    expect(events, hasLength(1));
    await send(
      22,
      trip('in_trip', 9, {
        ...question,
        'stops': [
          {
            'lat': 59.3,
            'lng': 18.0,
            'arrivedAt': askedAt,
            'away': {'since': askedAt},
          },
        ],
      }),
    );
    expect(events, hasLength(2));
    expect(events.last.status, isNull);
    expect(events.last.live!.stopVisits!.single.paused, isTrue);
    expect(withCheck('srv_a'), hasLength(1));
  });
}
