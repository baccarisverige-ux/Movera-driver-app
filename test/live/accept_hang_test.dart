// ignore_for_file: depend_on_referenced_packages
// L-ACCEPT-HANG-4S: an Accept whose answer is lost is checked every
// checkEverySeconds (2) until checkForSeconds (20), also while a check
// hangs (contract.json#driverOffers.acceptCheck). Before, a hanging check
// made the next one leave after 4 s.
import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';

const _s = Duration(seconds: 1);
final _start = DateTime.utc(2026, 11, 13, 12);

Map<String, dynamic> _offer(
  String status, {
  Duration ends = const Duration(minutes: 5),
}) => {
  'offerId': 'o1',
  'tripId': 'trip-o1',
  'kind': 'exclusive',
  'status': status,
  'version': 1,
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

const _trip = {'tripId': 'trip-o1', 'status': 'driver_to_pickup'};

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

http.Response get _his => _json({'offer': _offer('claimed'), 'trip': _trip});
http.Response get _open => _json({'offer': _offer('open')});

/// Never answered.
Future<http.Response> _hang() => Completer<http.Response>().future;

Future<http.Response> _after(Duration wait, http.Response answer) =>
    Future.delayed(wait, () => answer);

/// A server that answers when the test says, and sees what the phone gave
/// up (aborted) like a real connection does.
class _Server extends http.BaseClient {
  _Server(this.async, {required this.check, required this.accept});
  final FakeAsync async;
  final Future<http.Response> Function(int n) check;
  final Future<http.Response> Function(int n) accept;

  /// When each check and each Accept left, in seconds after the first
  /// Accept was lost.
  final checks = <double>[];
  final accepts = <double>[];
  final keys = <String?>[];
  int open = 0, mostOpen = 0;
  double get _now => async.elapsed.inMilliseconds / 1000;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    if (path.endsWith('/driver/offers')) {
      return _stream(
        _json({
          'items': [_offer('open')],
          'nextCursor': null,
        }),
      );
    }
    if (path.endsWith('/accept')) {
      accepts.add(_now);
      keys.add(request.headers['Idempotency-Key']);
      if (accepts.length == 1) throw http.ClientException('dropped');
      return _stream(await accept(accepts.length - 1));
    }
    expect(path, endsWith('/driver/offers/o1'));
    checks.add(_now);
    mostOpen = ++open > mostOpen ? open : mostOpen;
    try {
      final given = request is http.Abortable ? request.abortTrigger : null;
      return _stream(
        await Future.any([
          check(checks.length - 1),
          if (given != null)
            given.then<http.Response>(
              (_) => throw http.RequestAbortedException(request.url),
            ),
        ]),
      );
    } finally {
      open--;
    }
  }

  http.StreamedResponse _stream(http.Response r) =>
      http.StreamedResponse(Stream.value(r.bodyBytes), r.statusCode);
}

class _Run {
  late final _Server server;
  ClaimResult? result;
  double? took;
  final opened = <Map<String, dynamic>>[];
}

/// One Accept, its answer lost at once, then a minute of fake time.
_Run _run({
  required Future<http.Response> Function(int n) check,
  Future<http.Response> Function(int n)? accept,
}) => fakeAsync((async) {
  final run = _Run();
  run.server = _Server(async, check: check, accept: accept ?? (_) => _hang());
  final clock = async.getClock(_start);
  final repo = ApiDispatchRepository(
    client: run.server,
    baseUri: Uri.parse('https://api.dev.movera.invalid/api/v1'),
    accessToken: () async => 'token',
    onAccepted: run.opened.add,
    now: clock.now,
    stopwatch: clock.stopwatch,
  );
  repo.refreshOffers();
  async.flushMicrotasks();
  expect(async.elapsed, Duration.zero);
  repo.claimOffer('o1').then((r) {
    run.result = r;
    run.took = async.elapsed.inMilliseconds / 1000;
  });
  async.elapse(const Duration(minutes: 1));
  repo.dispose();
  async.flushMicrotasks();
  return run;
});

void main() {
  test('checks that hang: one every 2 s, 0 to 20; the last one has its '
      '2 s, then the whole stops', () {
    final run = _run(check: (_) => _hang());
    expect(run.server.checks, [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20]);
    expect(run.took, 22);
    expect(run.result!.outcome, ClaimOutcome.networkError);
    expect(run.server.accepts, [0]);
  });

  test('no check is given up before the end (11 at most); none stays open '
      'after it', () {
    final run = _run(check: (_) => _hang());
    expect(run.server.mostOpen, 11);
    expect(run.server.open, 0);
  });

  test('a check that fails after 1.5 s: the next one still leaves 2 s after '
      'it started', () {
    final run = _run(
      check: (n) =>
          n < 3 ? _after(_s * 1.5, _json({}, 503)) : Future.value(_his),
    );
    expect(run.server.checks, [0, 2, 4, 6]);
    expect(run.result!.isSuccess, isTrue);
  });

  test('the late answer of the first check says "yours": it counts at once, '
      'the trip opens once', () {
    final run = _run(
      check: (n) => n == 0 ? _after(_s * 9, _his) : _after(_s * 9.5, _his),
    );
    expect(run.server.checks, [0, 2, 4, 6, 8]);
    expect(run.result!.isSuccess, isTrue);
    expect(run.took, 9);
    expect(run.opened, [_trip]);
    expect(run.server.accepts, [0]);
    expect(run.server.open, 0);
  });

  test('two overlapping checks both say "open": one Accept, not two; its '
      'answer lost, the next check decides', () {
    final run = _run(
      check: (n) => switch (n) {
        0 => _after(_s * 3, _open),
        1 => _after(_s * 1.5, _open),
        _ => Future.value(_his),
      },
    );
    // Lost at 3 + 8 s; the check then due leaves at once.
    expect(run.server.accepts, [0, 3]);
    expect(run.server.keys.toSet(), hasLength(1));
    expect(run.server.checks, [0, 2, 11]);
    expect(run.result!.isSuccess, isTrue);
    expect(run.opened, [_trip]);
  });

  test('always "open" and every Accept lost: one Accept at a time, '
      'nothing new leaves after 20 s', () {
    final run = _run(check: (_) => _after(_s * 3, _open));
    // The one before is waited for its 8 s first.
    for (var i = 2; i < run.server.accepts.length; i++) {
      expect(
        run.server.accepts[i] - run.server.accepts[i - 1],
        greaterThanOrEqualTo(8),
      );
    }
    expect(run.server.accepts.last, lessThanOrEqualTo(20));
    expect(run.server.checks.last, lessThanOrEqualTo(20));
    expect(run.server.keys.toSet(), hasLength(1));
    expect(run.result!.outcome, ClaimOutcome.networkError);
    expect(run.server.open, 0);
  });

  test('a check says "yours" while the last Accept is still waited for, past '
      'the 20 s: the trip opens', () {
    final run = _run(
      check: (n) => switch (n) {
        6 => _after(_s * 5, _his), // left at 12, answered at 17
        7 => _after(_s, _open), // left at 14, answered at 15
        _ => _hang(),
      },
    );
    expect(run.server.accepts, [0, 15]);
    expect(run.took, 23);
    expect(run.result!.isSuccess, isTrue);
    expect(run.opened, [_trip]);
  });

  test('the check that leaves at 20 s may be answered until 22 s: "yours" '
      'opens the trip', () {
    final run = _run(check: (n) => n == 10 ? _after(_s * 1.5, _his) : _hang());
    expect(run.server.checks.last, 20);
    expect(run.result!.isSuccess, isTrue);
    expect(run.took, 21.5);
    expect(run.opened, [_trip]);
  });

  test('an "open" after 20 s sends no Accept; a "yours" after it still '
      'counts', () {
    final run = _run(
      check: (n) => switch (n) {
        9 => _after(_s * 3.5, _his), // left at 18, answered at 21.5
        10 => _after(_s, _open), // left at 20, answered at 21
        _ => _hang(),
      },
    );
    expect(run.server.accepts, [0]);
    expect(run.result!.isSuccess, isTrue);
    expect(run.took, 21.5);
  });

  test('every check fails at once: over at 20 s, nothing left to wait for', () {
    final run = _run(check: (_) => Future.value(_json({}, 503)));
    expect(run.server.checks.last, 20);
    expect(run.took, 20);
  });

  // The supervisor's fault of 2026-12-23: an "open" read at the server
  // before the Accept landed never means that the offer is gone.
  test('an offer of 8 s, the Accept landed at 3 s, the first check\'s "open" '
      'comes at 9 s: never "gone", the ride is his', () {
    http.Response open8() => _json({'offer': _offer('open', ends: _s * 8)});
    final run = _run(
      check: (n) => switch (n) {
        0 => _after(_s * 9, open8()),
        5 => _after(_s, _his), // left at 10
        _ => _hang(),
      },
    );
    expect(run.result!.outcome, ClaimOutcome.success);
    expect(run.took, 11);
    expect(run.server.accepts, [0]);
    expect(run.opened, [_trip]);
  });

  test('an "open" that waited behind a second Accept that won: the ride is '
      'his, not gone', () {
    http.Response open8() => _json({'offer': _offer('open', ends: _s * 8)});
    final run = _run(
      check: (n) => switch (n) {
        0 => _after(_s * 3, open8()), // sends the second Accept, lost
        1 => _after(_s * 5, open8()), // read at 2, waits behind it
        2 => Future.value(_his), // left at 11
        _ => _hang(),
      },
    );
    expect(run.server.accepts, [0, 3]);
    expect(run.result!.outcome, ClaimOutcome.success);
    expect(run.opened, [_trip]);
  });

  test('the second Accept is told "409, claimed": claimed by HIM, so it is '
      'asked, not gone', () {
    final run = _run(
      check: (n) => n == 0 ? Future.value(_open) : Future.value(_his),
      accept: (_) async => _json({
        'code': 'conflict',
        'reason': 'offer_claimed',
        'projection': _offer('claimed'),
      }, 409),
    );
    expect(run.result!.outcome, ClaimOutcome.success);
    expect(run.opened, [_trip]);
  });

  test('"open" after the offer\'s end, then the server says expired: gone, by '
      'the server\'s word', () {
    final run = _run(
      check: (n) => n < 2
          ? _after(_s * 9, _json({'offer': _offer('open', ends: _s * 8)}))
          : n == 5
          ? Future.value(_json({'offer': _offer('expired', ends: _s * 8)}))
          : _hang(),
    );
    expect(run.result!.outcome, ClaimOutcome.expired);
    expect(run.took, 10);
  });

  test('every answer takes 13 s: the trip opens at 13 s', () {
    final run = _run(check: (_) => _after(_s * 13, _his));
    expect(run.took, 13);
    expect(run.result!.isSuccess, isTrue);
  });
}
