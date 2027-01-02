// Go online and Go offline on a bad line: the server ends where the app is,
// without a word or a card more than the driver already got.
//
// All waiting is the test's fake time.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/presentation/driver/home/components/home_go_button.dart';

import '../s6/s6_harness.dart';

enum _Line { good, answerLost, down }

class _Server extends FakeServer {
  String status = 'offline';
  int version = 1;
  _Line line = _Line.good;
  String? refusal;
  final posts = <String>[];
  int reads = 0;

  http.StreamedResponse _json(Object body, [int status = 200]) =>
      http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(body))),
        status,
        headers: {'content-type': 'application/json'},
      );

  Map<String, Object?> get _profile => {
    'driverId': 'd1',
    'onlineStatus': status,
    'version': version,
  };

  @override
  Future<http.StreamedResponse> handle(http.BaseRequest request) async {
    final path = request.url.path;
    if (path != LivePresence.profilePath &&
        path != LivePresence.availabilityPath) {
      return super.handle(request);
    }
    if (line == _Line.down) throw http.ClientException('no connection');
    if (path == LivePresence.profilePath) {
      reads++;
      return _json(_profile);
    }
    final body = jsonDecode((request as http.Request).body) as Map;
    final want = body['onlineStatus'] as String;
    posts.add(want);
    if (refusal case final reason?) {
      return _json({'code': 'forbidden', 'reason': reason}, 403);
    }
    if (body['expectedVersion'] != version) {
      return _json({'code': 'version_mismatch', 'projection': _profile}, 409);
    }
    status = want;
    version++;
    if (line == _Line.answerLost) throw http.ClientException('answer lost');
    return _json(_profile);
  }
}

class _H extends Harness {
  _H(super.tester);
  final _Server _s = _Server();
  @override
  _Server get server => _s;

  LivePresence get presence => live.presence;

  /// Home is open, offline here and on the server.
  Future<void> offline() async {
    await openHome();
    session.setOnline(false);
    await frames(const Duration(seconds: 2));
    server
      ..status = 'offline'
      ..posts.clear();
    DriverSetOfflineNotice.instance.clear();
  }

  /// The call to its end, in fake time.
  Future<String?> wait(
    Future<String?> call, [
    Duration most = const Duration(seconds: 5),
  ]) async {
    String? said = 'not answered';
    call.then((v) => said = v).ignore();
    await frames(most);
    return said;
  }

  Future<void> lostOnline() async {
    server.line = _Line.answerLost;
    expect(
      await wait(presence.goOnline(), const Duration(seconds: 1)),
      isNotNull,
    );
    server.line = _Line.down;
    expect(server.status, 'online', reason: 'the server did it');
    expect(presence.serverOnline, isFalse, reason: 'the app says offline');
  }

  bool get card => DriverSetOfflineNotice.instance.value;
}

void main() {
  testWidgets('O1 Go online reached the server, its answer was lost; Go '
      'offline tells the server', (t) async {
    final h = _H(t);
    await h.offline();
    await h.lostOnline();
    h.server.line = _Line.good;
    final said = await h.wait(
      h.presence.goOffline(),
      const Duration(seconds: 1),
    );
    final status = h.server.status;
    await h.leave();
    expect(said, isNull);
    expect(status, 'offline');
  });

  testWidgets('the answer lost, the line is back, nobody presses: the server '
      'ends offline, no card', (t) async {
    final h = _H(t);
    await h.offline();
    await h.lostOnline();
    await h.frames(const Duration(seconds: 40));
    expect(h.server.status, 'online');
    h.server.line = _Line.good;
    await h.frames(const Duration(seconds: 65));
    final (status, card) = (h.server.status, h.card);
    final reads = h.server.reads;
    await h.frames(const Duration(minutes: 3));
    final later = h.server.reads;
    await h.leave();
    expect(status, 'offline');
    expect(card, isFalse);
    expect(h.server.posts, ['online', 'offline']);
    expect(later, reads, reason: 'known: not asked again');
  });

  testWidgets('the answer lost, the app comes back to the front on a good '
      'line: the server is offline at once', (t) async {
    final h = _H(t);
    await h.offline();
    await h.lostOnline();
    await h.frames(const Duration(seconds: 62));
    h.server.line = _Line.good;
    h.presence.resumed();
    await h.frames(const Duration(seconds: 1));
    final (status, card) = (h.server.status, h.card);
    await h.leave();
    expect(status, 'offline');
    expect(card, isFalse);
  });

  testWidgets('the answer lost, then Go online again: online once, the feed '
      'and the location run, and it stays', (t) async {
    final h = _H(t);
    await h.offline();
    await h.lostOnline();
    h.server.line = _Line.good;
    expect(
      await h.wait(h.presence.goOnline(), const Duration(seconds: 1)),
      isNull,
    );
    h.session.setOnline(true);
    await h.frames(const Duration(minutes: 3));
    final status = h.server.status;
    final online = h.presence.serverOnline;
    final located = h.server.seen.any(
      (r) => r.url.path == '/api/v1/driver/location',
    );
    await h.leave();
    expect(status, 'online');
    expect(online, isTrue);
    expect(located, isTrue);
    expect(h.server.posts, ['online'], reason: 'it was online already');
  });

  testWidgets('a refusal with an answer: nothing is asked or sent after '
      'it', (t) async {
    final h = _H(t);
    await h.offline();
    h.server.refusal = 'driver_not_approved';
    expect(await h.wait(h.presence.goOnline()), isNotNull);
    final reads = h.server.reads;
    await h.wait(h.presence.goOffline());
    await h.frames(const Duration(minutes: 3));
    final later = h.server.reads;
    await h.leave();
    expect(later, reads);
    expect(h.server.posts, ['online']);
  });

  testWidgets('no line at all when he goes online: the server was never '
      'asked, nothing follows', (t) async {
    final h = _H(t);
    await h.offline();
    h.server.line = _Line.down;
    expect(await h.wait(h.presence.goOnline()), isNotNull);
    h.server.line = _Line.good;
    await h.frames(const Duration(minutes: 3));
    await h.leave();
    expect(h.server.posts, isEmpty);
  });

  testWidgets('the answer lost, then a trip: nothing is sent that touches '
      'it', (t) async {
    final h = _H(t);
    await h.offline();
    await h.lostOnline();
    h.server.line = _Line.good;
    h.session.beginTrip(tripId);
    h.server.status = 'on_trip';
    expect(h.presence.onTrip, isTrue);
    await h.frames(const Duration(minutes: 3));
    final status = h.server.status;
    final posts = [...h.server.posts];
    await h.leave();
    expect(status, 'on_trip');
    expect(posts, ['online']);
  });

  testWidgets('Go offline whose own answer is lost: told once, asked again '
      'by itself, sent once', (t) async {
    final h = _H(t);
    await h.offline();
    expect(await h.wait(h.presence.goOnline()), isNull);
    h.session.setOnline(true);
    await h.frames(const Duration(seconds: 1));
    h.server.line = _Line.answerLost;
    final said = h.wait(h.presence.goOffline());
    h.session.setOnline(false);
    expect(await said, isNotNull);
    h.server.line = _Line.good;
    await h.frames(const Duration(seconds: 65));
    final (status, online) = (h.server.status, h.presence.serverOnline);
    final card = h.card;
    await h.leave();
    expect(status, 'offline');
    expect(online, isFalse);
    expect(card, isFalse);
    expect(h.server.posts, ['online', 'offline']);
  });

  testWidgets('Go offline that never arrived: the server ends offline '
      'without a second press', (t) async {
    final h = _H(t);
    await h.offline();
    expect(await h.wait(h.presence.goOnline()), isNull);
    h.session.setOnline(true);
    await h.frames(const Duration(seconds: 1));
    h.server.line = _Line.down;
    final said = h.wait(h.presence.goOffline());
    h.session.setOnline(false);
    expect(await said, isNotNull);
    h.server.line = _Line.good;
    await h.frames(const Duration(seconds: 65));
    final status = h.server.status;
    await h.leave();
    expect(status, 'offline');
  });

  testWidgets('on Home: GO, the answer lost, the line stays down: one '
      'message, and offline on the server when the line is back', (t) async {
    final h = _H(t);
    await h.offline();
    h.server.line = _Line.answerLost;
    await t.tap(find.byType(HomeGoButton));
    await h.frames(const Duration(seconds: 1));
    expect(h.server.status, 'online');
    h.server.line = _Line.down;
    await h.frames(const Duration(seconds: 30));
    final bars = find.byType(SnackBar).evaluate().length;
    final online = h.session.isOnline;
    h.server.line = _Line.good;
    await h.frames(const Duration(seconds: 65));
    final status = h.server.status;
    await h.leave();
    expect(online, isFalse);
    expect(bars, 0, reason: 'the reason card said it already');
    expect(status, 'offline');
  });

  testWidgets('the answer lost, then signed out: the next driver is not '
      'touched', (t) async {
    final h = _H(t);
    await h.offline();
    await h.lostOnline();
    h.presence.signedOut();
    h.server.line = _Line.good;
    final reads = h.server.reads;
    await h.frames(const Duration(minutes: 3));
    final later = h.server.reads;
    await h.leave();
    expect(h.server.posts, ['online']);
    expect(later, reads);
  });
}
