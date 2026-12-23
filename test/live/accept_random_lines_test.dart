// ignore_for_file: depend_on_referenced_packages
// L-ACCEPT-HANG-4S: an Accept over 600 random bad lines (fixed seed, fake
// time) against a small server that works like movera-server
// (dispatch/runtime/answers.ts, http/idempotency.ts). The driver is never
// told that a ride is gone while the server has given it to him.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';

final _start = DateTime.utc(2026, 11, 13, 12);
const _trip = {'tripId': 'trip-o1', 'status': 'driver_to_pickup'};

class _Line extends http.BaseClient {
  _Line(this.async, int seed) : random = Random(seed) {
    ends = Duration(milliseconds: 3000 + random.nextInt(22000));
    slowest = [500, 3000, 9000, 15000][random.nextInt(4)];
    lost = [0.05, 0.3, 0.6][random.nextInt(3)];
    if (random.nextInt(4) == 0) {
      takenAt = Duration(milliseconds: random.nextInt(20000));
    }
    if (random.nextInt(3) == 0) {
      pricedAt = Duration(milliseconds: random.nextInt(10000));
    }
  }

  final FakeAsync async;
  final Random random;
  late final Duration ends;
  late final int slowest;
  late final double lost;

  /// Another driver takes the ride then; its price (version) changes then.
  Duration? takenAt, pricedAt;
  bool his = false;
  final stored = <String?>{};
  final keys = <String?>[];
  final accepts = <Duration>[];
  final checks = <Duration>[];

  String get status {
    if (his) return 'claimed';
    final taken = takenAt;
    if (taken != null && async.elapsed >= taken && taken < ends) {
      return 'claimed_elsewhere';
    }
    return async.elapsed >= ends ? 'expired' : 'open';
  }

  int get version {
    final priced = pricedAt;
    return (priced != null && async.elapsed >= priced ? 2 : 1) + (his ? 1 : 0);
  }

  Map<String, dynamic> get offer => {
    'offerId': 'o1',
    'tripId': 'trip-o1',
    'kind': 'exclusive',
    'status': status,
    'version': version,
    'expiresAt': _start.add(ends).toIso8601String(),
    'fare': {'amountMinor': 8810, 'currency': 'SEK'},
    'source': 'system',
    'pickup': {'address': 'A', 'lat': 59.3335, 'lng': 18.0610},
    'dropoff': {'address': 'B', 'lat': 59.3428, 'lng': 18.0475},
    'categoryId': 'comfort',
    'paymentMethod': 'card',
    'pickupEtaSeconds': 180,
    'pickupMeters': 900,
    'tripSeconds': 720,
    'tripMeters': 5200,
  };

  Future<void> _wait() =>
      Future.delayed(Duration(milliseconds: random.nextInt(slowest)));

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    if (path.endsWith('/driver/offers')) {
      return _answer({
        'items': [offer],
        'nextCursor': null,
      });
    }
    final accept = path.endsWith('/accept');
    (accept ? accepts : checks).add(async.elapsed);
    final key = request.headers['Idempotency-Key'];
    if (accept) keys.add(key);
    final named = accept
        ? (jsonDecode((request as http.Request).body) as Map)['expectedVersion']
              as int
        : 0;
    // The way there, then what the server does and reads, then back.
    await _wait();
    if (random.nextDouble() < lost / 2) await _drop();
    final (body, code) = accept ? _accept(key, named) : (_check(), 200);
    await _wait();
    if (random.nextDouble() < lost) await _drop();
    return _answer(body, code);
  }

  /// Lost: at once, or never answered.
  Future<void> _drop() async {
    if (random.nextBool()) throw http.ClientException('dropped');
    await Completer<void>().future;
  }

  (Object, int) _accept(String? key, int named) {
    if (stored.contains(key)) return (_trip, 200);
    final stale = named != version && !(status == 'open' && named < version);
    if (stale || status != 'open') {
      return (
        {'code': stale ? 'version_mismatch' : 'conflict', 'projection': offer},
        409,
      );
    }
    his = true;
    stored.add(key);
    return (_trip, 200);
  }

  Object _check() => {'offer': offer, if (his) 'trip': _trip};

  http.StreamedResponse _answer(Object body, [int code = 200]) =>
      http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(body))), code);
}

void main() {
  test('600 random lines: never told "gone" for a ride that is his', () {
    final ends = <String, int>{};
    final wrong = <String>[];
    for (var seed = 0; seed < 600; seed++) {
      fakeAsync((async) {
        final line = _Line(async, seed);
        final clock = async.getClock(_start);
        final opened = <Object>[];
        var key = 0;
        final repo = ApiDispatchRepository(
          client: line,
          baseUri: Uri.parse('https://api.dev.movera.invalid/api/v1'),
          accessToken: () async => 'token',
          idempotencyKey: () => 'key-${++key}',
          onAccepted: opened.add,
          now: clock.now,
          stopwatch: clock.stopwatch,
        );
        repo.refreshOffers();
        async.flushMicrotasks();
        ClaimResult? result;
        repo.claimOffer('o1').then((r) => result = r);
        async.elapse(const Duration(minutes: 2));
        final told = result?.outcome;
        ends.update('$told his:${line.his}', (n) => n + 1, ifAbsent: () => 1);
        void check(bool ok, String what) {
          if (!ok) wrong.add('line $seed: $what');
        }

        check(told != null, 'never ended');
        check(
          !line.his ||
              told == ClaimOutcome.success ||
              told == ClaimOutcome.networkError,
          'told $told, the ride is his',
        );
        check(told != ClaimOutcome.success || line.his, 'opened, not his');
        check(
          opened.length == (told == ClaimOutcome.success ? 1 : 0),
          'opened ${opened.length} times',
        );
        check(line.checks.length <= 11, '${line.checks.length} checks');
        // The first Accept has 8 s; then the 20 s of the checks.
        const last = Duration(seconds: 28);
        check(
          [...line.accepts, ...line.checks].every((at) => at <= last),
          'something left after the 20 s',
        );
        repo.dispose();
        async.flushMicrotasks();
      });
    }
    // Every kind of end was walked.
    expect(ends.keys, contains('${ClaimOutcome.success} his:true'));
    expect(ends.keys, contains('${ClaimOutcome.expired} his:false'));
    expect(ends.keys, contains('${ClaimOutcome.alreadyClaimed} his:false'));
    expect(ends.keys, contains('${ClaimOutcome.networkError} his:true'));
    expect(wrong, isEmpty, reason: '${wrong.length} wrong; ends: $ends');
  });
}
