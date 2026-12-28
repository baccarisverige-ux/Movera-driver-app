// A Ride check report that does not get through is kept and reaches Movera
// later: the alarm, "I'm OK", a row that is not red, the later answers and
// the first report.
import 'dart:convert';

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
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late bool online;
  late List<Map<String, dynamic>> took;

  LiveSafetyAlertRepository repo() => LiveSafetyAlertRepository(
    api: ApiClient(
      client: MockClient((request) async {
        final b = jsonDecode(request.body) as Map<String, dynamic>;
        if (!online) throw http.ClientException('no network');
        took.add(b);
        return http.Response(
          jsonEncode({
            'checkId': b['checkId'],
            'tripId': 'trp_1',
            'receivedAt': '2026-10-28T10:00:01Z',
            if (b['answer'] == 'need_help') 'incidentId': 'inc_7',
            if (b['details'] != null) 'detailsStored': true,
          }),
          200,
        );
      }),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore(),
    ),
    sleep: (_) => Future<void>.delayed(const Duration(milliseconds: 1)),
  );
  const trip = SafetyAlertTrip(
    tripId: 'trp_1',
    riderName: 'Rider',
    riderRating: 4.9,
    pickup: 'Sergels torg 1',
    dropoff: 'Odenplan 2',
    fare: '126 kr',
    category: 'Comfort',
    driverName: 'Driver',
    vehicle: 'Car',
    plate: 'ABC 123',
  );
  RideCheckController controller() => RideCheckController(
    services: RideCheckServices(
      alerts: repo(),
      log: PrefsRideCheckLog(),
      launch: (_) async => true,
      sos: () async => DriverSosOutcome.failed,
    ),
    tripId: 'trp_1',
    tripDetails: () => trip,
  );
  RideCheckEvent event() => RideCheckDetector().demo(
    RideCheckTrigger.longStop,
    DateTime.now(),
    destination: 'Odenplan 2',
  );
  RideCheckTopic row(RideCheckController c, {required bool red}) =>
      c.topics.firstWhere((t) => t.red == red && t.questions.isNotEmpty);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    online = true;
    took = [];
  });

  /// The network is back; the trip screen goes.
  void later(RideCheckController c) {
    online = true;
    c.dispose();
  }

  /// Movera gets a report of check [id] with [answer] (and its answers to
  /// the questions) within a second.
  Future<void> expectTold(
    String id, {
    String? answer,
    bool withAnswers = false,
  }) async {
    bool told() => took.any(
      (b) =>
          b['checkId'] == id &&
          b['answer'] == answer &&
          (!withAnswers || (b['details'] as Map?)?['answers'] != null),
    );
    for (var i = 0; i < 100 && !told(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(told(), isTrue, reason: 'the report never reaches Movera');
  }

  test('the alarm of a red row that fails reaches Movera later', () async {
    final c = controller()..open(event(), instant: true);
    final id = c.record!.id;
    await c.settleAlerts();
    online = false;
    c.choose(row(c, red: true));
    await c.settleAlerts();
    await c.done();
    await c.settleAlerts();
    later(c);
    await expectTold(id, answer: 'need_help');
  });

  test('"I\'m OK" without network reaches Movera later', () async {
    final c = controller()..open(event(), instant: true);
    final id = c.record!.id;
    await c.settleAlerts();
    online = false;
    await c.imOk();
    await c.settleAlerts();
    later(c);
    await expectTold(id, answer: 'ok');
  });

  test(
    'a row that is not red, with its answer, reaches Movera later',
    () async {
      final c = controller()..open(event(), instant: true);
      final id = c.record!.id;
      await c.settleAlerts();
      online = false;
      final topic = row(c, red: false);
      c.choose(topic);
      c.answer(topic.questions.first, topic.questions.first.options.first);
      await c.done();
      await c.settleAlerts();
      later(c);
      await expectTold(id, answer: 'ok', withAnswers: true);
    },
  );

  test(
    'later answers after a red row that arrived reach Movera later',
    () async {
      final c = controller()..open(event(), instant: true);
      final id = c.record!.id;
      final topic = row(c, red: true);
      c.choose(topic);
      await c.settleAlerts();
      expect(c.alertSent, isTrue);
      online = false;
      c.answer(topic.questions.first, topic.questions.first.options.first);
      await c.settleAlerts();
      await c.done();
      await c.settleAlerts();
      later(c);
      await expectTold(id, answer: 'need_help', withAnswers: true);
    },
  );

  test(
    'the first report (card shown) that fails reaches Movera later',
    () async {
      online = false;
      final c = controller()..open(event(), instant: true);
      final id = c.record!.id;
      await c.settleAlerts();
      // Not answered: the screen goes.
      later(c);
      await expectTold(id);
    },
  );
}
