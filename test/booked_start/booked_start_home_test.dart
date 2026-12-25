// Owner 2026-12-25 (Rules plan/pictures/driver-old-look/
// booked-ride-APPROVED.mp4, "This one is approved"): when the time to drive
// for a booked ride comes, the ride opens as before and, at the same moment,
// a sheet comes over it. On the real Home.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';

import '../widget/home_top_harness.dart';

class _Tones implements TonePlayer {
  final played = <String>[];

  @override
  Future<void> playOnce(String asset) async => played.add(asset);
  @override
  Future<void> loop(String asset) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

final _sheet = find.byKey(const ValueKey<String>('booked-start-sheet'));

void main() {
  late _Tones tones;
  setUp(() {
    tones = _Tones();
    AppTones.debugReset();
    AppTones.debugCreate = () => tones;
    ScheduledRideStore.reset();
  });
  tearDown(() {
    AppTones.debugCreate = null;
    AppTones.debugReset();
    ScheduledRideStore.reset();
  });

  Future<void> untilRide(WidgetTester tester) async {
    for (
      var i = 0;
      i < 900 && find.byType(AcceptRide).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(AcceptRide), findsOneWidget);
  }

  testWidgets('its time comes: the ride and the sheet at the same moment, the '
      'chime once, and it goes away by itself', (tester) async {
    ScheduledRideStore.answer('Gamla vägen, Stockholm', accepted: true);
    final (_, session) = await pumpTop(tester);
    session.setOnline(true);
    await untilRide(tester);
    await tester.pump();
    expect(_sheet, findsOneWidget);
    expect(find.text('Time to drive to pickup'), findsOneWidget);
    await topFrames(tester, 70);
    expect(_sheet, findsNothing);
    expect(find.byType(AcceptRide), findsOneWidget);
    expect(tones.played, ['sounds/booked_ride.mp3']);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('he started it himself: no sheet and no chime', (tester) async {
    ScheduledRideStore.answer('Gamla vägen, Stockholm', accepted: true);
    final (_, session) = await pumpTop(tester);
    session.setOnline(true);
    await topFrames(tester, 5);
    startBookedRideNow.value = ScheduledRideStore.upcoming
        .firstWhere((ride) => ride.pickupAddress == 'Gamla vägen, Stockholm')
        .id;
    await untilRide(tester);
    await topFrames(tester, 10);
    expect(_sheet, findsNothing);
    expect(tones.played, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
