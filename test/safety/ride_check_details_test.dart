// Ride check answers (contract v0.18.285, W1-1): what the driver chose on the
// card goes with the report as `details { reasonCode, answers?, note? }`. The
// answer word stays as before; a server that refuses the details still gets
// the answer at once.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/safety/driver_sos.dart';
import 'package:movera/core/safety/live_safety_alert_repository.dart';
import 'package:movera/core/safety/ride_check.dart';
import 'package:movera/core/safety/ride_check_controller.dart';
import 'package:movera/core/safety/ride_check_detector.dart';
import 'package:movera/core/safety/ride_check_log.dart';
import 'package:movera/core/safety/ride_check_services.dart';
import 'package:movera/core/safety/safety_alert_repository.dart';

void main() {
  late List<http.Request> sent;
  late List<Duration> waits;

  /// The status the server gives this call; 200 when null.
  late int? Function(Map<String, dynamic> body) statusOf;

  Map<String, dynamic> body(http.Request r) =>
      jsonDecode(r.body) as Map<String, dynamic>;
  List<Object?> words() => [for (final r in sent) body(r)['answer']];
  Object? details(http.Request r) => body(r)['details'];

  setUp(() {
    sent = [];
    waits = [];
    statusOf = (_) => null;
  });

  LiveSafetyAlertRepository repo() => LiveSafetyAlertRepository(
    api: ApiClient(
      client: MockClient((request) async {
        sent.add(request);
        final asked = body(request);
        final status = statusOf(asked) ?? 200;
        return http.Response(
          jsonEncode(
            status == 200
                ? {
                    'checkId': asked['checkId'],
                    'tripId': 'trp_1',
                    'receivedAt': '2026-12-25T10:00:01Z',
                    if (asked['answer'] == 'need_help') 'incidentId': 'inc_7',
                  }
                : {
                    'code': status == 400 ? 'invalid_request' : 'unavailable',
                    if (status == 400) 'reason': 'invalid_body',
                    'message': 'x',
                    'requestId': 'r',
                    'retryable': status != 400,
                  },
          ),
          status,
        );
      }),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore(),
    ),
    sleep: (wait) async => waits.add(wait),
  );

  Future<RideCheckController> open(RideCheckTrigger trigger) async {
    final controller = RideCheckController(
      services: RideCheckServices(
        alerts: repo(),
        log: MemoryRideCheckLog(),
        launch: (_) async => true,
        sos: () async => DriverSosOutcome.sent,
      ),
      tripId: 'trp_1',
      tripDetails: () => const SafetyAlertTrip(
        tripId: 'trp_1',
        riderName: 'Rider',
        riderRating: null,
        pickup: 'A',
        dropoff: 'B',
        fare: '126 kr',
        category: 'Comfort',
        driverName: 'Driver',
        vehicle: 'Volvo XC60',
        plate: 'ABC 123',
      ),
    );
    addTearDown(controller.dispose);
    unawaited(
      controller.open(
        RideCheckDetector().demo(
          trigger,
          DateTime.utc(2026, 12, 25, 10),
          destination: 'B',
        ),
        instant: true,
      ),
    );
    await controller.settleAlerts();
    return controller;
  }

  test('a topic goes with "ok": the rider changed destination', () async {
    final c = await open(RideCheckTrigger.droppedFar);
    c.choose(RideCheckTopic.riderChangedDestination);
    await c.done();
    await c.settleAlerts();
    expect(words(), [null, 'ok']);
    expect(body(sent.first).containsKey('details'), isFalse, reason: 'shown');
    expect(details(sent.last), {'reasonCode': 'rider_changed_destination'});
  });

  test('a red topic goes with "need_help" at once, its follow-up answers '
      'after it', () async {
    final c = await open(RideCheckTrigger.longStop);
    c.choose(RideCheckTopic.accident);
    await c.settleAlerts();
    expect(words(), [null, 'need_help']);
    expect(details(sent.last), {'reasonCode': 'accident'});
    c.answer(RideCheckQuestion.anyoneHurt, RideCheckQuestion.notSure);
    await c.settleAlerts();
    c.answer(RideCheckQuestion.carSafe, RideCheckQuestion.no);
    await c.settleAlerts();
    expect(details(sent.last), {
      'reasonCode': 'accident',
      'answers': [
        {'questionId': 'anyone_hurt', 'optionId': 'not_sure'},
        {'questionId': 'car_safe_place', 'optionId': 'no'},
      ],
    });
    final before = sent.length;
    await c.done();
    await c.settleAlerts();
    expect(sent, hasLength(before), reason: 'Movera has it all already');
    expect(words().skip(1).toSet(), {'need_help'});
    expect(sent.map((r) => body(r)['checkId']).toSet(), hasLength(1));
  });

  test('the follow-up answer of a topic that is not red', () async {
    final c = await open(RideCheckTrigger.offRoute);
    c.choose(RideCheckTopic.carProblem);
    c.answer(RideCheckQuestion.canContinue, RideCheckQuestion.no);
    await c.done();
    await c.settleAlerts();
    expect(words(), [null, 'ok']);
    expect(details(sent.last), {
      'reasonCode': 'car_problem',
      'answers': [
        {'questionId': 'can_continue', 'optionId': 'no'},
      ],
    });
  });

  test('own words go as the note, cut at 280, and never to a log', () async {
    final logged = <String>[];
    final old = debugPrint;
    debugPrint = (message, {wrapWidth}) => logged.add('$message');
    addTearDown(() => debugPrint = old);
    final c = await open(RideCheckTrigger.longStop);
    c.choose(RideCheckTopic.somethingElse);
    // The pair of the emoji stands on the limit: it is not split.
    c.setNote('  ${'q' * 279}🚕 more words ');
    statusOf = (_) => 503;
    await c.done();
    await c.settleAlerts();
    expect(details(sent.last), {
      'reasonCode': 'something_else',
      'note': 'q' * 279,
    });
    expect(logged.where((line) => line.contains('qqq')), isEmpty);
  });

  test('something else without words sends no note', () async {
    final c = await open(RideCheckTrigger.longStop);
    c.choose(RideCheckTopic.somethingElse);
    c.setNote('   ');
    await c.done();
    await c.settleAlerts();
    expect(details(sent.last), {'reasonCode': 'something_else'});
  });

  test('"I\'m OK" and Call 112 without a topic send no details', () async {
    var c = await open(RideCheckTrigger.longStop);
    await c.imOk();
    await c.settleAlerts();
    expect(words(), [null, 'ok']);
    c = await open(RideCheckTrigger.longStop);
    await c.callEmergency();
    await c.done();
    await c.settleAlerts();
    expect(words(), [null, 'ok', null, 'need_help']);
    expect(sent.where((r) => body(r).containsKey('details')), isEmpty);
  });

  test('details refused (400): the answer goes once more without them, at '
      'once and with a new Idempotency-Key', () async {
    statusOf = (b) => b.containsKey('details') ? 400 : null;
    final c = await open(RideCheckTrigger.longStop);
    c.choose(RideCheckTopic.unsafe);
    await c.settleAlerts();
    expect(words(), [null, 'need_help', 'need_help']);
    expect(details(sent[1]), {'reasonCode': 'feel_unsafe'});
    expect(body(sent[2]).containsKey('details'), isFalse);
    expect(
      {...body(sent[1])}..remove('details'),
      body(sent[2]),
      reason: 'the same report',
    );
    // The server refuses a key it knows with another body (409).
    expect(
      sent[2].headers['Idempotency-Key'],
      isNot(sent[1].headers['Idempotency-Key']),
    );
    expect(waits, isEmpty);
    expect(c.alertSent, isTrue);
  });

  test('details refused, then the server is away: "need_help" is still '
      'tried again without them', () async {
    var plain = 0;
    statusOf = (b) => b.containsKey('details')
        ? 400
        : b['answer'] == 'need_help' && ++plain == 1
        ? 503
        : null;
    final c = await open(RideCheckTrigger.longStop);
    c.choose(RideCheckTopic.hurt);
    await c.settleAlerts();
    expect(words(), [null, 'need_help', 'need_help', 'need_help']);
    expect(c.alertSent, isTrue);
  });

  test('a report without details that is refused is not repeated', () async {
    statusOf = (_) => 400;
    final c = await open(RideCheckTrigger.longStop);
    expect(sent, hasLength(1));
    await c.imOk();
    await c.settleAlerts();
    expect(sent, hasLength(2));
  });

  test('an alert that did not go out: Done sends "need_help" again, never '
      '"ok"', () async {
    final c = await open(RideCheckTrigger.longStop);
    statusOf = (_) => 503;
    c.choose(RideCheckTopic.unsafe);
    await c.settleAlerts();
    expect(c.alertFailed, isTrue);
    statusOf = (_) => null;
    final before = sent.length;
    await c.done();
    await c.settleAlerts();
    expect(words().skip(before), ['need_help']);
    expect(details(sent.last), {'reasonCode': 'feel_unsafe'});
    expect(c.record!.alertSent, isTrue);
  });

  test('Call 112 after a row that is not red: "need_help" with the row, and '
      'Done sends no "ok"', () async {
    final c = await open(RideCheckTrigger.longStop);
    c.choose(RideCheckTopic.somethingElse);
    await c.callEmergency();
    await c.settleAlerts();
    expect(words(), [null, 'need_help']);
    expect(details(sent.last), {'reasonCode': 'something_else'});
    c.setNote('smoke from the engine');
    await c.done();
    await c.settleAlerts();
    expect(words(), [null, 'need_help', 'need_help']);
    expect(details(sent.last), {
      'reasonCode': 'something_else',
      'note': 'smoke from the engine',
    });
  });

  test('the next question opens while an alert goes again: its own '
      '"need_help" still goes out', () async {
    final c = await open(RideCheckTrigger.longStop);
    statusOf = (_) => 503;
    c.choose(RideCheckTopic.unsafe);
    await c.settleAlerts();
    statusOf = (_) => null;
    c.serverAsked(
      RideCheckDetector().demo(
        RideCheckTrigger.offRoute,
        DateTime.utc(2026, 12, 25, 10, 5),
        destination: 'B',
      ),
      checkId: 'srv_1',
      stillOpen: () => true,
      instant: true,
    );
    sent.clear();
    await c.done();
    expect(c.record!.id, 'srv_1');
    await pumpEventQueue();
    expect(words(), ['need_help'], reason: 'the first check');
    expect(c.alertSent, isFalse, reason: 'the second has no alert yet');
    c.choose(RideCheckTopic.accident);
    await c.settleAlerts();
    expect(words(), ['need_help', 'need_help']);
    expect(body(sent.last)['checkId'], 'srv_1');
    expect(details(sent.last), {'reasonCode': 'accident'});
  });

  test('the code of every topic', () async {
    final codes = <String, Object?>{};
    for (final trigger in RideCheckTrigger.values) {
      for (final topic in RideCheckTopic.forDriver(trigger)) {
        final c = await open(trigger);
        c.choose(topic);
        await c.done();
        await c.settleAlerts();
        codes[topic.name] = (details(sent.last) as Map?)?['reasonCode'];
      }
    }
    expect(codes, {
      'accident': 'accident',
      'hurt': 'someone_hurt',
      'unsafe': 'feel_unsafe',
      'carProblem': 'car_problem',
      'riderAskedStop': 'rider_asked_stop',
      'traffic': 'traffic',
      'riderStopHere': 'rider_stop_here',
      'riderChangedDestination': 'rider_changed_destination',
      'roadClosed': 'road_closed',
      'riderOtherRoute': 'rider_other_route',
      'somethingElse': 'something_else',
    });
  });

  test('the ids of every question and option', () async {
    final ids = <Object?>{};
    for (final topic in RideCheckTopic.values) {
      for (final question in topic.questions) {
        for (final option in question.options) {
          final c = await open(RideCheckTrigger.longStop);
          c.choose(topic);
          c.answer(question, option);
          await c.done();
          await c.settleAlerts();
          final answers = (details(sent.last) as Map?)?['answers'] as List?;
          final one = answers?.single as Map?;
          ids.add('${one?['questionId']}/${one?['optionId']}');
        }
      }
    }
    expect(ids, {
      'anyone_hurt/yes',
      'anyone_hurt/no',
      'anyone_hurt/not_sure',
      'car_safe_place/yes',
      'car_safe_place/no',
      'other_person_ok/yes',
      'other_person_ok/no',
      'other_person_ok/not_sure',
      'who_needs_help/me',
      'who_needs_help/the_rider',
      'who_needs_help/someone_else',
      'in_danger/yes',
      'in_danger/no',
      'can_continue/yes',
      'can_continue/no',
    });
  });
}
