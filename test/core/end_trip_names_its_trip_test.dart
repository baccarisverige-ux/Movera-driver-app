// L-RADAR-STUCK: a trip's late exit may only end that trip, never the one the
// driver has taken since (the boss and L on 780470ff, 2026-12-24).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/session/driver_session_controller.dart';

void main() {
  for (final (name, end) in [
    ('endTrip', (DriverSessionController s, String id) => s.endTrip(id)),
    (
      'stayOnlineAfterTrip',
      (DriverSessionController s, String id) => s.stayOnlineAfterTrip(id),
    ),
  ]) {
    test('$name of an older ride leaves the new one and its plan', () {
      final session = DriverSessionController(initialOnline: true)
        ..beginTrip('T1');
      end(session, 'T1');
      expect(session.status, DriverOnlineStatus.online);
      session
        ..beginTrip('T2')
        ..setOnline(false); // offline after this ride
      var told = 0;
      session.addListener(() => told++);
      end(session, 'T1');
      expect(session.activeTripId, 'T2');
      expect(session.status, DriverOnlineStatus.onTrip);
      expect(session.availableAfterTrip, isFalse);
      expect(told, 0);
      end(session, 'T2');
      expect(session.activeTripId, isNull);
      expect(session.status, DriverOnlineStatus.offline);
    });
  }

  test('every place in the app names the trip it ends', () {
    final unnamed = <String>[];
    var named = 0;
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final text = file.readAsStringSync();
      for (final call in RegExp(
        r'\.(endTrip|stayOnlineAfterTrip)\(\s*(\)?)',
      ).allMatches(text)) {
        call.group(2) == ')' ? unnamed.add(file.path) : named++;
      }
      // The finished page ends the trip it was opened for.
      for (final page in RegExp(
        r'[^ ] +DriverRideCompleted\(\s*(\w+):',
      ).allMatches(text)) {
        if (page.group(1) != 'tripId') unnamed.add(file.path);
      }
    }
    expect(unnamed, isEmpty);
    expect(named, 7);
  });
}
