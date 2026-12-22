import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/documents/onboarding_refresh.dart';
import 'package:movera/presentation/driver/home/components/important_reminders.dart';

import '../onboarding/g2_fixtures.dart';

/// Jobs already live: a fleet owner with several cars reads which car a line
/// on Home is about. The server sends the car's id; its plate is in
/// `GET /driver/fleet`, read once, and only when a line needs it.
void main() {
  late List<String> sent;
  Completer<void>? holdFleet;
  var fleetAnswers = 200;
  var role = 'owner';

  Map<String, Object?> line(String car) => {
    'kind': 'vehicle_photos_needed',
    'level': 'blocks_online',
    'scope': 'vehicle',
    'vehicleId': car,
    'documentType': 'vehicle_photo_front',
  };

  DriverAccountSession session(List<Object?> lines) => DriverAccountSession(
    repository: DriverAccountRepository(
      ApiClient(
        client: MockClient((request) async {
          final path = request.url.path;
          if (path == '/api/v1/notifications/unread-counts') {
            return jsonResponse(200, {
              'total': 0,
              'important': 0,
              'byGroup': <String, int>{},
              'ungrouped': 0,
            });
          }
          sent.add(path);
          if (path == '/api/v1/driver/home-badges') {
            return jsonResponse(200, {
              'profile': profileJson(role: role),
              'notifications': {'items': <Object>[], 'nextCursor': null},
              'reminders': {'items': lines, 'blocksOnline': lines.length},
              'onboardingSettings': null,
            });
          }
          if (path == '/api/v1/driver/fleet') {
            await holdFleet?.future;
            return fleetAnswers == 200
                ? jsonResponse(200, {
                    'fleet': {'fleetId': 'flt_1', 'name': 'Fleet'},
                    'drivers': <Object>[],
                    'vehicles': [
                      {'vehicleId': 'veh_1', 'plate': 'ABC 123'},
                      {'vehicleId': 'veh_2', 'plate': 'DEF 456'},
                    ],
                  })
                : jsonResponse(503, {'code': 'unavailable', 'message': 'x'});
          }
          return http.Response('', 404);
        }),
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    ),
  );

  int fleetReads() => sent.where((p) => p == '/api/v1/driver/fleet').length;

  setUp(() {
    sent = [];
    holdFleet = null;
    role = 'owner';
    fleetAnswers = 200;
    homeBadgesMissing = false;
    DriverRemindersStore.instance = DriverRemindersStore();
    OnboardingSettingsStore.instance = OnboardingSettingsStore();
  });

  Future<void> settle() => pumpEventQueue(times: 50);

  test('two cars: both plates are known, read once', () async {
    final me = session([line('veh_1'), line('veh_2')]);
    await refreshHomeBadges(me);
    await settle();
    final store = DriverRemindersStore.instance;
    expect(store.plateOf('veh_1'), 'ABC 123');
    expect(store.plateOf('veh_2'), 'DEF 456');
    await refreshHomeBadges(me);
    await settle();
    expect(fleetReads(), 1);
  });

  test('no line about a car: the fleet is not read', () async {
    await refreshHomeBadges(session(const []));
    await settle();
    expect(fleetReads(), 0);
  });

  test('a member driver has no car lines: the fleet is not read', () async {
    role = 'member';
    await refreshHomeBadges(session([line('veh_1')]));
    await settle();
    expect(DriverRemindersStore.instance.items, isEmpty);
    expect(fleetReads(), 0);
  });

  test('a car the fleet does not have is asked for once', () async {
    final me = session([line('veh_9')]);
    for (var i = 0; i < 3; i++) {
      await refreshHomeBadges(me);
      await settle();
    }
    expect(DriverRemindersStore.instance.plateOf('veh_9'), isNull);
    expect(fleetReads(), 1);
  });

  test('a failed read: the lines stay, the next refresh asks again', () async {
    fleetAnswers = 503;
    final me = session([line('veh_1')]);
    await refreshHomeBadges(me);
    await settle();
    expect(DriverRemindersStore.instance.items, hasLength(1));
    expect(DriverRemindersStore.instance.plateOf('veh_1'), isNull);
    fleetAnswers = 200;
    await refreshHomeBadges(me);
    await settle();
    expect(DriverRemindersStore.instance.plateOf('veh_1'), 'ABC 123');
  });

  test('signed out while the fleet is read: nothing is kept', () async {
    holdFleet = Completer<void>();
    await refreshHomeBadges(session([line('veh_1')]));
    await settle();
    expect(fleetReads(), 1);
    DriverRemindersStore.instance.clear();
    holdFleet!.complete();
    await settle();
    expect(DriverRemindersStore.instance.plateOf('veh_1'), isNull);
  });

  testWidgets('Home names the car on each line', (t) async {
    final store = DriverRemindersStore();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ImportantRemindersBox(
              store: store,
              owner: true,
              initiallyOpen: true,
              onFix: (_) {},
            ),
          ),
        ),
      ),
    );
    store.replace(
      DriverReminderList.fromJson({
        'items': [line('veh_1'), line('veh_2')],
      }),
    );
    await t.pump();
    expect(find.textContaining('ABC 123'), findsNothing);
    await store.readPlates(
      () async => {'veh_1': 'ABC 123', 'veh_2': 'DEF 456'},
    );
    await t.pump();
    expect(find.textContaining('ABC 123'), findsOneWidget);
    expect(find.textContaining('DEF 456'), findsOneWidget);
  });
}
