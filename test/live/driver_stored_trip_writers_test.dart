// The guard of the stored trip. The trip stream drops an event that equals
// the stored trip as this phone's own echo (LiveTripNews, isOwnEcho), so a
// place that stores a trip WITHOUT showing it hides the news from the driver.
// Every place that stores one is named here with how the screen learns of it;
// a new place fails until someone names it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _step = '_serverStep: _applyKnown when done, _applyRefused when refused';

const _writers = {
  'lib/core/live/live_trip_commands.dart': {
    'observe': 'the store itself; its callers are named below',
    '_step': _step,
    '_stopStep': _step,
    'verifyPin': '_startWithPin: the start after it, or _applyRefused',
    'answerRouteChange': '_answerRouteChange: applied when done and refused',
    'previewComplete':
        'the collect sheet shows the price; its one refusal with a trip '
        '(trip_not_on_board) is at another step, whose event is news',
    'follow': '_followTickMoved applies the answer; refresh returns it',
    '_current':
        'first read (ensureKnown) before the stream; a retry reads for the '
        'step that asked, which applies it',
  },
  'lib/core/live/api_driver_realtime.dart': {
    'ingest': 'compared with the stored trip first, then handed to the screen',
  },
  'lib/core/ride/next_trip.dart': {
    'openNextTripAfter': 'the trip screen opens on this very answer',
  },
  'lib/presentation/driver/home/home_live.dart': {
    '_serverActiveTrip': 'the trip screen opens on this very answer',
  },
};

final _stores = RegExp(
  r'(?:^|[^\w.])observe\(|\b_?trips\??\.observe\(|\b_trips\[[^\]]+\] = ',
);
final _method = RegExp(
  r'^ {0,2}(?! )(?!return|await|final)[\w<>?,.({ }):]*?'
  r'\b(\w+)\(',
);

void main() {
  test('every place that stores a trip says how the screen learns of it', () {
    final found = <String, Set<String>>{};
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final path = file.path.replaceAll(r'\', '/');
      final inStore = path == 'lib/core/live/live_trip_commands.dart';
      var method = '';
      for (final line in file.readAsLinesSync()) {
        if (_method.firstMatch(line) case final m?) method = m.group(1)!;
        if (line.trimLeft().startsWith('//')) continue;
        final match = _stores.firstMatch(line);
        if (match == null) continue;
        // A bare observe( elsewhere is another class's.
        if (!inStore && !match.group(0)!.contains('rips')) continue;
        (found[path] ??= {}).add(method);
      }
    }
    expect(found, {
      for (final MapEntry(:key, :value) in _writers.entries)
        key: value.keys.toSet(),
    });
  });

  test('every step the trip screen sends goes through a place that shows '
      'its refusal', () {
    const shown = {
      'accept_ride_live.dart': {'start', 'begin', 'follow'},
      'accept_ride_route_change.dart': {'answerRouteChange', 'refresh'},
      // `follow` (job 21) only reads the ride before the longer-ride notice;
      // with no answer nothing is shown; the next ride update asks again.
      'accept_ride_trip.dart': {'previewComplete', 'follow'},
      'accept_ride_credit.dart': {'previewComplete'},
      // The booked ride after this one, not the trip on the screen.
      'next_booked_ride_card.dart': {'cancel', 'refreshQueuedAfter'},
    };
    final call = RegExp(
      r'trips\??\s*\.(arrive|start|begin|board|complete|cancel|noShow|'
      r'arriveAtStop|leaveStop|resumeWaiting|resumeStopWaiting|verifyPin|'
      r'answerRouteChange|previewComplete|follow|refresh|refreshQueuedAfter)'
      r'\(',
    );
    final direct = <String, Set<String>>{};
    for (final file in Directory(
      'lib/presentation/driver/accept ride',
    ).listSync()) {
      if (file is! File) continue;
      final source = file.readAsStringSync();
      for (final match in call.allMatches(source)) {
        final before = source.substring(0, match.start);
        final step = before.lastIndexOf('_serverStep(');
        // Inside `_serverStep((trips) => …)`: nothing ended in between.
        if (step >= 0 && !before.substring(step).contains(';')) continue;
        (direct[file.uri.pathSegments.last] ??= {}).add(match.group(1)!);
      }
    }
    expect(direct, shown);
  });
}
