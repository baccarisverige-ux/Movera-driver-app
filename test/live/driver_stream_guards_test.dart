// Stream guards (reviewer 2026-12-05): a stale answer to an event stream is
// closed (never drained: an event stream never ends, so a drained orphan
// stays open against the server's per-session limit); an event of a
// replaced settings stream is not handled; quick resumes during a pending
// open leave one open stream at each driver stream site.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/live/api_driver_realtime.dart';
import 'package:movera/core/live/live_driver_config.dart';

/// Answers every event-stream request only when [gate] completes; counts
/// the answers' bodies that are listened to and not cancelled.
class _GatedStreams {
  _GatedStreams(this.isStream);
  final bool Function(Uri url) isStream;
  final gate = Completer<void>();
  final bodies = <StreamController<List<int>>>[];
  int open = 0;
  int asked = 0;

  http.Client client(http.StreamedResponse Function(http.BaseRequest) other) =>
      MockClient.streaming((request, _) async {
        if (!isStream(request.url)) return other(request);
        asked++;
        await gate.future;
        final body = StreamController<List<int>>(
          onListen: () => open++,
          onCancel: () => open--,
        );
        bodies.add(body);
        return http.StreamedResponse(body.stream, 200);
      });
}

Future<void> _settle() async {
  for (var i = 0; i < 40; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

http.StreamedResponse _json(Object body) =>
    http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(body))), 200);

void main() {
  final base = Uri.parse('https://api.movera.invalid/api/v1');

  group('trip events (api_driver_realtime)', () {
    ApiDriverRealtime realtime(_GatedStreams server) => ApiDriverRealtime(
      client: server.client((_) => _json({})),
      apiBase: base,
      accessToken: () async => 'token',
      reconnectDelay: (_) => const Duration(hours: 1),
    );

    test(
      'a stale 200 answer is cancelled, not drained: one open stream',
      () async {
        final server = _GatedStreams((u) => u.path.endsWith('/events'));
        final live = realtime(server);
        addTearDown(live.dispose);
        live.subscribe('trp_1').listen((_) {});
        await _settle();
        // Superseded before the first answer arrives.
        unawaited(live.reconnectAndResync('trp_1', reopen: true));
        await _settle();
        expect(server.asked, 2);
        server.gate.complete();
        await _settle();
        expect(server.open, 1);
      },
    );

    test('five quick resumes during a pending open: one open stream', () async {
      final server = _GatedStreams((u) => u.path.endsWith('/events'));
      final live = realtime(server);
      addTearDown(live.dispose);
      live.subscribe('trp_1').listen((_) {});
      await _settle();
      for (var i = 0; i < 5; i++) {
        unawaited(live.reconnectAndResync('trp_1', reopen: true));
        await Future<void>.delayed(Duration.zero);
      }
      server.gate.complete();
      await _settle();
      expect(server.open, 1);
    });
  });

  group('settings stream (live_driver_config)', () {
    Map<String, dynamic> document(int version) => {
      'version': version,
      'zoneId': 'Z001',
      'currency': 'SEK',
      'timeZone': 'Europe/Stockholm',
    };

    test('an event of a replaced stream is not handled', () async {
      final bodies = <StreamController<List<int>>>[];
      var open = 0;
      var contents = 0;
      late final LiveDriverConfig config;
      config = LiveDriverConfig(
        client: MockClient.streaming((request, _) async {
          if (request.url.path.endsWith('/stream')) {
            final body = StreamController<List<int>>(
              onListen: () => open++,
              onCancel: () => open--,
            );
            bodies.add(body);
            return http.StreamedResponse(body.stream, 200);
          }
          return _json(document(4));
        }),
        apiBase: base,
        accessToken: () async => 'token-1',
        cache: MemoryDriverConfigCache(),
        onContentPublished: () => contents++,
        // The stream is replaced (here: a sign-out) while it opens: every
        // (re)connect reads the booked rides again (section 68).
        onReservationsChanged: () {
          if (bodies.isNotEmpty) config.stop();
        },
      );
      addTearDown(config.dispose);
      await config.start();
      unawaited(config.watch());
      await _settle();
      expect(bodies, hasLength(1));
      if (open > 0) {
        bodies.single.add(
          utf8.encode(
            'data: ${jsonEncode({'kind': 'config_published', 'doc': 'content'})}\n\n',
          ),
        );
        await _settle();
      }
      expect(contents, 0);
      expect(open, 0, reason: 'the replaced stream is closed');
    });

    for (final hook in ['onReservationsChanged', 'onAirportQueueChanged']) {
      test('stop() from $hook during a connect: 0 open streams, no event '
          'handled', () async {
        final bodies = <StreamController<List<int>>>[];
        var open = 0;
        var contents = 0;
        late final LiveDriverConfig config;
        void stopOnce() {
          if (bodies.isNotEmpty && config.onOneStream == false) config.stop();
        }

        config = LiveDriverConfig(
          client: MockClient.streaming((request, _) async {
            if (request.url.path.endsWith('/stream')) {
              final body = StreamController<List<int>>(
                onListen: () => open++,
                onCancel: () => open--,
              );
              bodies.add(body);
              return http.StreamedResponse(body.stream, 200);
            }
            return _json(document(4));
          }),
          apiBase: base,
          accessToken: () async => 'token-1',
          cache: MemoryDriverConfigCache(),
          onContentPublished: () => contents++,
          onReservationsChanged: hook == 'onReservationsChanged'
              ? stopOnce
              : null,
          onAirportQueueChanged: hook == 'onAirportQueueChanged'
              ? stopOnce
              : null,
        );
        addTearDown(config.dispose);
        await config.start();
        unawaited(config.watch());
        await _settle();
        expect(bodies, hasLength(1));
        // The server sends an event on that connection anyway.
        bodies.single.add(
          utf8.encode(
            'data: ${jsonEncode({'kind': 'config_published', 'doc': 'content'})}\n\n',
          ),
        );
        await _settle();
        expect(open, 0, reason: 'the stopped stream is closed');
        expect(contents, 0);
      });
    }

    test('five quick resumes during a pending open: one open stream', () async {
      final server = _GatedStreams((u) => u.path.endsWith('/config/stream'));
      final config = LiveDriverConfig(
        client: server.client((_) => _json(document(4))),
        apiBase: base,
        accessToken: () async => 'token-1',
        cache: MemoryDriverConfigCache(),
      );
      addTearDown(config.dispose);
      await config.start();
      unawaited(config.watch());
      await _settle();
      for (var i = 0; i < 5; i++) {
        unawaited(config.resumed());
        await Future<void>.delayed(Duration.zero);
      }
      server.gate.complete();
      await _settle();
      expect(server.open, 1);
    });
  });

  test('offer feed (api_dispatch_repository connect): five quick re-opens '
      'during a pending open leave one open stream', () async {
    final server = _GatedStreams((u) => u.path.endsWith('/offers/stream'));
    final dispatch = ApiDispatchRepository(
      client: server.client((_) => _json({'items': []})),
      baseUri: base,
      accessToken: () async => 'token-1',
      reconnectDelay: (_) => const Duration(hours: 1),
    );
    unawaited(dispatch.connect());
    await _settle();
    for (var i = 0; i < 5; i++) {
      dispatch.reopen();
      await Future<void>.delayed(Duration.zero);
    }
    server.gate.complete();
    await _settle();
    expect(server.open, 1);
    await dispatch.disconnect();
  });
}
