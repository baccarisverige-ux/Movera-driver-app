// Row L-DRIVER-LOAD-FAILED-UNCAUGHT: the app closes a live stream (a page
// left, a resume, a zone change) and the browser then says that its last
// read failed ("Load failed" in Safari, "network error" in Chrome). On the
// web the closing itself carries that error (package:http's browser client
// reads the body in an async* function), and nobody caught it: the page
// threw. Nobody listens any more, so it is nothing to tell.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/dispatch/api_dispatch_repository.dart';
import 'package:movera/core/live/api_driver_realtime.dart';
import 'package:movera/core/live/live_driver_config.dart';

/// Streams like the browser's: one read is always waiting, and the line's
/// end fails it.
class _Browser extends http.BaseClient {
  final reads = <Completer<List<int>>>[];

  Stream<List<int>> _body() async* {
    yield ': open\n\n'.codeUnits;
    final read = Completer<List<int>>();
    reads.add(read);
    yield await read.future;
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    if (path.endsWith('/stream') || path.endsWith('/events')) {
      return http.StreamedResponse(_body(), 200);
    }
    return http.StreamedResponse(Stream.value('{}'.codeUnits), 200);
  }

  void lineGoes() {
    for (final read in reads.where((r) => !r.isCompleted).toList()) {
      read.completeError(http.ClientException('Load failed'));
    }
  }
}

/// The errors nobody caught while [work] ran.
Future<List<Object>> _uncaught(
  Future<void> Function(_Browser browser) work,
) async {
  final errors = <Object>[];
  final done = Completer<void>();
  runZonedGuarded(() async {
    try {
      await work(_Browser());
    } finally {
      done.complete();
    }
  }, (error, _) => errors.add(error));
  await done.future;
  await _turns();
  return errors;
}

Future<void> _turns() => Future<void>.delayed(const Duration(milliseconds: 20));

final _base = Uri.parse('https://api.dev.movera.invalid/api/v1');

void main() {
  test('the trip stream, closed when the ride screen goes', () async {
    expect(
      await _uncaught((browser) async {
        final realtime = ApiDriverRealtime(
          client: browser,
          apiBase: _base,
          accessToken: () async => 't',
          reconnectDelay: (_) => const Duration(hours: 1),
        );
        realtime.subscribe('trip-1').listen((_) {});
        await _turns();
        expect(browser.reads, hasLength(1));
        realtime.unsubscribe();
        browser.lineGoes();
        await _turns();
        realtime.dispose();
      }),
      isEmpty,
    );
  });

  test('the trip stream, opened again after a resume', () async {
    expect(
      await _uncaught((browser) async {
        final realtime = ApiDriverRealtime(
          client: browser,
          apiBase: _base,
          accessToken: () async => 't',
          reconnectDelay: (_) => const Duration(hours: 1),
        );
        realtime.subscribe('trip-1').listen((_) {});
        await _turns();
        await realtime.reconnectAndResync('trip-1', reopen: true);
        await _turns();
        expect(browser.reads, hasLength(2));
        browser.lineGoes();
        await _turns();
        realtime.dispose();
      }),
      isEmpty,
    );
  });

  test(
    'the offer stream: opened again, it still opens; closed, quiet',
    () async {
      expect(
        await _uncaught((browser) async {
          final offers = ApiDispatchRepository(
            client: browser,
            baseUri: _base,
            accessToken: () async => 't',
          );
          unawaited(offers.connect());
          await _turns();
          expect(browser.reads, hasLength(1));
          unawaited(offers.connect());
          await _turns();
          browser.lineGoes();
          await _turns();
          expect(browser.reads, hasLength(2), reason: 'the new stream is open');
          unawaited(offers.disconnect());
          await _turns();
          browser.lineGoes();
          await _turns();
          unawaited(offers.dispose());
        }),
        isEmpty,
      );
    },
  );

  test('the settings stream, closed', () async {
    expect(
      await _uncaught((browser) async {
        final config = LiveDriverConfig(
          client: browser,
          apiBase: _base,
          accessToken: () async => 't',
          cache: MemoryDriverConfigCache(),
        );
        config.watch();
        await _turns();
        expect(browser.reads, hasLength(1));
        config.stop();
        browser.lineGoes();
        await _turns();
        config.dispose();
      }),
      isEmpty,
    );
  });
}
