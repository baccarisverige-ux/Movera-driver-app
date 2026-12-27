import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/page_visibility.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/safety/driver_sos.dart';

/// S1 (c), owner 26 Dec ("Yes, send the real time"; contract sosPlaceTime,
/// staleFix v0.18.218): the driver's web page sends every place with the
/// time it was really measured, never with the time of sending. A held
/// place goes again as phones send it: its own time plus resentAt. The SOS
/// and the Ride Check take the same place, so the same time.
void main() {
  late List<http.Request> sent;

  ApiClient api() => ApiClient(
    client: MockClient((request) async {
      sent.add(request);
      return http.Response(
        jsonEncode({'accepted': 1}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );

  Map<String, dynamic> lastSent() {
    final posts = sent
        .where((r) => r.url.path == LiveLocationReporter.locationPath)
        .toList();
    return ((jsonDecode(posts.last.body) as Map)['fixes'] as List).last
        as Map<String, dynamic>;
  }

  setUp(() => sent = []);

  final measured = DateTime.utc(2026, 12, 27, 18, 0);
  String iso(DateTime t) => t.toUtc().toIso8601String();

  LiveLocationReporter webReporter(
    _WebGps gps,
    DateTime Function() now, {
    _Visibility? visibility,
    int? serverMinutes,
    bool riderOnBoard = false,
  }) => LiveLocationReporter(
    api: api(),
    location: gps,
    every: const Duration(hours: 1),
    now: now,
    restampHeldFix: true,
    markResent: true,
    visibility: visibility ?? _Visibility(),
    staleFixMaxMinutes: () => serverMinutes,
    riderOnBoard: () => riderOnBoard,
  );

  test('a still tab sends its held place with the time it was measured, '
      'marked as sent again', () async {
    var now = measured;
    final gps = _WebGps(() => measured);
    final reporter = webReporter(gps, () => now);
    final first = await reporter.freshFix();
    expect(first?['measuredAt'], iso(measured));
    reporter.start(first: first);
    await pumpEventQueue();
    for (final minutes in [1, 5, 12]) {
      now = measured.add(Duration(minutes: minutes));
      expect(await reporter.sendNow(), isTrue, reason: '$minutes min');
      final fix = lastSent();
      expect(fix['measuredAt'], iso(measured), reason: '$minutes min');
      expect(fix['resentAt'], iso(now), reason: '$minutes min');
    }
    reporter.stop();
    await gps.stream.close();
  });

  test('the SOS takes the held place with its real time', () async {
    var now = measured;
    final gps = _WebGps(() => measured);
    final reporter = webReporter(gps, () => now);
    reporter.start(first: await reporter.freshFix());
    await pumpEventQueue();
    now = measured.add(const Duration(minutes: 9));
    expect(await reporter.sendNow(), isTrue);
    final position = DriverSos.positionOf(reporter.lastFix);
    expect(position?['at'], iso(measured));
    expect(reporter.lastFix?.containsKey('resentAt'), isFalse);
    reporter.stop();
    await gps.stream.close();
  });

  test('going online again with only the held place: its real time', () async {
    var now = measured;
    final gps = _WebGps(() => measured);
    final reporter = webReporter(gps, () => now);
    reporter.start(first: await reporter.freshFix());
    await pumpEventQueue();
    reporter.stop();
    now = measured.add(const Duration(minutes: 3));
    final again = await reporter.freshFix();
    expect(again?['measuredAt'], iso(measured));
    expect(again?.containsKey('resentAt'), isFalse);
    await gps.stream.close();
  });

  test(
    'a browser answer with an older stamp goes with its own stamp',
    () async {
      final now = measured.add(const Duration(minutes: 1));
      final gps = _WebGps(() => measured);
      final reporter = webReporter(gps, () => now);
      final fix = await reporter.freshFix();
      expect(fix?['measuredAt'], iso(measured));
      await gps.stream.close();
    },
  );

  test('the held place stops after the country\'s minutes (moving or no '
      'rider), never 30 min of "now"', () async {
    var now = measured;
    final gps = _WebGps(() => measured);
    final reporter = webReporter(gps, () => now, serverMinutes: 20);
    reporter.start(first: await reporter.freshFix());
    await pumpEventQueue();
    now = measured.add(const Duration(minutes: 19));
    expect(await reporter.sendNow(), isTrue);
    expect(lastSent()['measuredAt'], iso(measured));
    now = measured.add(const Duration(minutes: 21));
    expect(await reporter.sendNow(), isFalse);
    reporter.stop();
    await gps.stream.close();
  });

  test('a hidden tab still sends nothing', () async {
    var now = measured;
    final gps = _WebGps(() => measured);
    final visibility = _Visibility();
    final reporter = webReporter(gps, () => now, visibility: visibility);
    reporter.start(first: await reporter.freshFix());
    await pumpEventQueue();
    visibility.set(false);
    now = measured.add(const Duration(minutes: 1));
    final before = sent.length;
    expect(await reporter.sendNow(), isFalse);
    expect(sent.length, before);
    reporter.stop();
    await gps.stream.close();
  });

  test('the web page is built with resentAt on (as the phone builds)', () {
    const flag = '--dart-define=MOVERA_MARK_RESENT_FIX=true';
    final text = File('.github/workflows/deploy-pages.yml').readAsStringSync();
    // Each `flutter build web` command, with its continued lines.
    final lines = text.split('\n');
    var builds = 0;
    for (var i = 0; i < lines.length; i++) {
      if (!lines[i].contains('flutter build web')) continue;
      builds++;
      final command = StringBuffer(lines[i]);
      while (lines[i].trimRight().endsWith('\\')) {
        command.writeln(lines[++i]);
      }
      expect(command.toString(), contains(flag), reason: 'build $builds');
    }
    expect(builds, greaterThan(0));
  });
}

/// A browser that answers the first "where am I" (with the time it gives,
/// [measuredAt]) and then nothing; its watch is quiet.
class _WebGps implements DriverLocationRepository {
  _WebGps(this.measuredAt);
  final DateTime Function() measuredAt;
  int reads = 0;
  final StreamController<DriverLocation> stream =
      StreamController<DriverLocation>.broadcast();

  @override
  Future<DriverLocation> getCurrentPosition() async {
    reads++;
    if (reads > 1) throw TimeoutException('no new position');
    return DriverLocation(
      point: const GeoPoint(59.3326, 18.0649),
      accuracyMeters: 20,
      measuredAt: measuredAt(),
    );
  }

  @override
  Stream<DriverLocation> watchPosition({int distanceFilterMeters = 8}) =>
      stream.stream;
}

class _Visibility implements PageVisibility {
  bool _visible = true;
  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  void set(bool visible) {
    _visible = visible;
    _changes.add(visible);
  }

  @override
  bool get visible => _visible;

  @override
  Stream<bool> get changes => _changes.stream;
}
