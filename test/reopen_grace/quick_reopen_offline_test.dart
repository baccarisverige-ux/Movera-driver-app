// v0.18.198 (owner 2026-12-03 "Stay online if quick", Rules decisions/driver-g3.md decision 3 amended,
// contract.json#reopenGrace). Owner report: online, close the app, open it quickly -> offline. The app's start check
// (D11 / decision 3) sent POST /driver/availability offline on every cold start. Now the server's
// Driver.resumeOnline decides: true -> the app resumes online, no offline sent; false or missing -> offline + card.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';

void main() {
  late List<http.Request> requests;
  late LivePresence presence;
  late LiveLocationReporter reporter;

  /// The server as the first process left it: online, version 7, with or
  /// without resumeOnline (an older server sends none).
  void start({
    bool? resumeOnline,
    bool noFix = false,
    Future<Object?> Function()? locationBlock,
  }) {
    requests = [];
    final client = ApiClient(
      client: MockClient((r) async {
        requests.add(r);
        final status = r.method == 'GET'
            ? 'online'
            : jsonDecode(r.body)['onlineStatus'];
        return http.Response(
          jsonEncode({
            'onlineStatus': status,
            'version': 7,
            if (r.method == 'GET' && resumeOnline != null)
              'resumeOnline': resumeOnline,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
    );
    // A new process (the app was swiped away and reopened): new objects,
    // no memory of being online.
    reporter = LiveLocationReporter(
      api: client,
      location: _Loc(fails: noFix),
      every: const Duration(hours: 1),
    );
    presence = LivePresence(
      api: client,
      dispatch: _Dispatch(),
      reporter: reporter,
      locationBlock: locationBlock,
      resumeLooksFor: const Duration(milliseconds: 100),
    );
    DriverSetOfflineNotice.instance.clear();
  }

  List<String> posts() => requests
      .where((r) => r.method == 'POST')
      .map((r) => '${r.url.path} ${r.body}')
      .toList();

  tearDown(() => reporter.stop());

  test('quick reopen (server resumeOnline true) keeps the driver online: '
      'no offline is sent, Home is told to resume', () async {
    start(resumeOnline: true);
    final resume = await presence.settleAfterStart();
    // ignore: avoid_print
    print(
      'reopen within grace: requests=${requests.map((r) => '${r.method} ${r.url.path}').toList()} posts=${posts()} resume=$resume',
    );
    expect(posts(), isEmpty, reason: 'reopen must not set the driver offline');
    expect(resume, isTrue);
    expect(DriverSetOfflineNotice.instance.value, isFalse);
  });

  test('late reopen (resumeOnline false) is offline + the app_restart card, '
      'as decision 3', () async {
    start(resumeOnline: false);
    expect(await presence.settleAfterStart(), isFalse);
    expect(posts(), [
      '/api/v1/driver/availability {"expectedVersion":7,"onlineStatus":"offline"}',
    ]);
    expect(
      DriverSetOfflineNotice.instance.reason,
      DriverOfflineReason.appRestart,
    );
  });

  test('an older server (no resumeOnline) keeps decision 3', () async {
    start();
    expect(await presence.settleAfterStart(), isFalse);
    expect(posts(), hasLength(1));
  });

  test('a resume Home cannot do (blocked on the phone) falls back to offline '
      '+ the card', () async {
    start(resumeOnline: true);
    expect(await presence.settleAfterStart(), isTrue);
    await presence.settleOfflineNow();
    expect(posts(), [
      '/api/v1/driver/availability {"expectedVersion":7,"onlineStatus":"offline"}',
    ]);
    expect(
      DriverSetOfflineNotice.instance.reason,
      DriverOfflineReason.appRestart,
    );
  });

  // Fable NO-GO 2026-12-03: the resume's Go online refused later (async)
  // must still set the server offline (it held him online from before).
  for (final (name, noFix, block) in [
    ('no fix within the wait', true, null),
    ('location blocked on the phone', false, 'location_off'),
  ]) {
    test('resume refused ($name): POST offline, the server ends offline, '
        'the card shows', () async {
      start(
        resumeOnline: true,
        noFix: noFix,
        locationBlock: block == null ? null : () async => block,
      );
      expect(await presence.settleAfterStart(), isTrue);
      final refused = await presence.goOnline();
      await pumpEventQueue();
      // ignore: avoid_print
      print(
        'resume refused ($name): refused=${refused != null} posts=${posts()}',
      );
      expect(refused, isNotNull);
      expect(posts(), [
        '/api/v1/driver/availability {"expectedVersion":7,"onlineStatus":"offline"}',
      ]);
      expect(DriverSetOfflineNotice.instance.value, isTrue);
      expect(
        DriverSetOfflineNotice.instance.reason,
        DriverOfflineReason.appRestart,
      );
    });
  }

  test(
    'a normal Go online refused (no resume offered) sends nothing extra',
    () async {
      start(resumeOnline: false, noFix: true);
      // Owner 2026-12-25: no position yet is looked for until he stops it.
      final answer = presence.goOnline();
      await pumpEventQueue();
      expect(posts(), isEmpty);
      await presence.goOffline();
      await answer;
      await pumpEventQueue();
      expect(posts(), isEmpty);
    },
  );
}

class _Loc implements DriverLocationRepository {
  _Loc({this.fails = false});

  final bool fails;

  @override
  Future<DriverLocation> getCurrentPosition() async => fails
      ? throw StateError('no fix')
      : DriverLocation(
          point: const GeoPoint(59.33, 18.06),
          headingDegrees: 0,
          speedMetersPerSecond: 0,
          accuracyMeters: 8,
          measuredAt: DateTime.utc(2026, 12, 3),
        );
  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      const Stream<DriverLocation>.empty();
}

class _Dispatch implements ApiDispatchRepository {
  @override
  Future<void> disconnect() async {}
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
