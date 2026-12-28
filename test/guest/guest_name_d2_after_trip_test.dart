import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/presentation/driver/accept%20ride/next_booked_ride_card.dart';
import 'package:movera/presentation/driver/ride%20completed/ride_completed.dart';

import '_guest_fixtures.dart';

/// D2 (guest booking, v0.18.205): after accept the pickup person is the
/// guest on the next-trip popup and on Ride completed; the rating and the
/// call stay with the account holder.
void main() {
  setUp(() => DriverAppTexts.language = 'en');

  Map<String, dynamic> queued({String? guest}) => {
    'tripId': 'trp_next',
    'rider': {'firstName': 'Maria'},
    'guestName': ?guest,
    'pickup': {'address': 'Odenplan'},
  };

  testWidgets('next-trip popup names the guest', (tester) async {
    await tester.pumpWidget(
      guestApp(
        NextTripPopupHost(
          next: NextTrip.fromQueued(queued(guest: 'Ali Omar'))!,
          child: const Scaffold(body: Text('next trip screen')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Ali Omar is waiting'), findsOneWidget);
    expect(find.text('Odenplan. Drive there now.'), findsOneWidget);
    expect(find.textContaining('Maria'), findsNothing);
  });

  testWidgets('next-trip popup, ordinary ride: the holder as before', (
    tester,
  ) async {
    await tester.pumpWidget(
      guestApp(
        NextTripPopupHost(
          next: NextTrip.fromQueued(queued())!,
          child: const Scaffold(body: Text('next trip screen')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Maria is waiting'), findsOneWidget);
    expect(find.text('Odenplan. Drive there now.'), findsOneWidget);
  });

  Future<void> completed(WidgetTester tester, WaybillRecord record) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = InMemoryWaybillRepository.instance
      ..reset()
      ..beginCurrent(record)
      ..completeCurrent();
    await tester.pumpWidget(
      guestApp(DriverRideCompleted(waybillRepository: repo)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('Ride completed: guest name + "Guest of Maria"', (tester) async {
    await completed(tester, guestWaybill());
    final subtitle = tester.widget<Text>(
      find.byKey(const ValueKey<String>('ride-completed-subtitle')),
    );
    expect(subtitle.data, startsWith('Ali Omar · '));
    expect(find.text('Guest of Maria'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Ride completed, ordinary ride: unchanged', (tester) async {
    await completed(tester, guestWaybill(guest: null));
    final subtitle = tester.widget<Text>(
      find.byKey(const ValueKey<String>('ride-completed-subtitle')),
    );
    expect(subtitle.data, startsWith('Maria · '));
    expect(find.textContaining('Guest of'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
