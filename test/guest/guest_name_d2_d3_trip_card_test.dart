import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/realtime/driver_realtime.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/presentation/driver/accept%20ride/accept_ride.dart';
import 'package:movera/presentation/driver/accept%20ride/guest_name_block.dart';
import 'package:sliding_up_panel/sliding_up_panel.dart';

/// D2 + D3 (guest booking, contract v0.18.205): the trip screen picks up
/// the guest (`passengerName = guestName ?? riderName`): the card shows the
/// guest's name big with a grey "Guest of `holder`" under it,
/// and the pickup words name the guest. Calls, chat and the rider profile
/// stay with the account holder. An ordinary ride is unchanged.
Future<void> _open(
  WidgetTester tester,
  AcceptRide trip, {
  Size size = const Size(375, 812),
  double textScale = 1,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: trip,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 160));
  tester
      .widget<SlidingUpPanel>(find.byType(SlidingUpPanel))
      .controller!
      .animatePanelToSnapPoint();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 520));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

final _card = find.byKey(const ValueKey<String>('active-ride-rider-card'));

AcceptRide _trip(MemoryDriverRealtime bus, {String? guest}) => AcceptRide(
  tripId: 'guest-trip',
  realtime: bus,
  riderName: 'Maria Svensson',
  guestName: guest,
);

void main() {
  testWidgets('guest ride: card shows the guest big + "Guest of Maria"', (
    tester,
  ) async {
    final bus = MemoryDriverRealtime();
    addTearDown(bus.dispose);
    await _open(tester, _trip(bus, guest: 'Ali Omar'));
    expect(
      find.descendant(of: _card, matching: find.text('Contact Ali')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card, matching: find.text('Guest of Maria')),
      findsOneWidget,
    );
    // Pickup words name the guest, never the holder.
    expect(find.textContaining('Pick up Ali Omar'), findsWidgets);
    expect(find.textContaining('Pick up Maria'), findsNothing);
    expect(find.textContaining('Picking up Maria'), findsNothing);
    await _end(tester);
  });

  testWidgets('guest ride: spoken "Contact Ali, guest of Maria"', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bus = MemoryDriverRealtime();
    addTearDown(bus.dispose);
    await _open(tester, _trip(bus, guest: 'Ali Omar'));
    expect(
      find.bySemanticsLabel('Contact Ali, guest of Maria'),
      findsOneWidget,
    );
    await _end(tester);
    handle.dispose();
  });

  testWidgets('guest ride: the rider profile stays the account holder', (
    tester,
  ) async {
    final bus = MemoryDriverRealtime();
    addTearDown(bus.dispose);
    await _open(tester, _trip(bus, guest: 'Ali Omar'));
    await tester.tap(
      find.descendant(of: _card, matching: find.byType(InkWell)).first,
      warnIfMissed: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('rider-sheet-initials')), findsOneWidget);
    expect(find.text('Maria Svensson'), findsWidgets);
    await _end(tester);
  });

  testWidgets('ordinary ride: no "Guest of", the holder as before', (
    tester,
  ) async {
    final bus = MemoryDriverRealtime();
    addTearDown(bus.dispose);
    await _open(tester, _trip(bus));
    expect(find.textContaining('Guest of'), findsNothing);
    expect(find.byType(GuestNameBlock), findsNothing);
    expect(
      find.descendant(of: _card, matching: find.text('Contact Maria')),
      findsOneWidget,
    );
    expect(find.textContaining('Pick up Maria Svensson'), findsWidgets);
    await _end(tester);
  });

  testWidgets('restored guest trip shows the guest (fromPersisted)', (
    tester,
  ) async {
    final bus = MemoryDriverRealtime();
    addTearDown(bus.dispose);
    await _open(
      tester,
      AcceptRide.fromPersisted(
        const PersistedActiveRide(
          tripId: 'guest-trip',
          stage: ActiveRideStage.waitingForRider,
          riderName: 'Maria',
          guestName: 'Ali Omar',
          pickupAddress: 'Sergels torg',
          dropoffAddress: 'Medborgarplatsen',
          pickupLat: 59.33,
          pickupLng: 18.06,
          dropoffLat: 59.31,
          dropoffLng: 18.07,
        ),
        realtime: bus,
      ),
    );
    expect(find.textContaining('Waiting for Ali'), findsWidgets);
    expect(find.textContaining('Waiting for Maria'), findsNothing);
    expect(find.text('Guest of Maria'), findsOneWidget);
    await _end(tester);
  });

  testWidgets('long guest name, 320 pt, text 1.3 on the trip screen', (
    tester,
  ) async {
    final bus = MemoryDriverRealtime();
    addTearDown(bus.dispose);
    await _open(
      tester,
      _trip(bus, guest: 'Alexandrina-Maximiliana Oberhausen-Lund'),
      size: const Size(320, 640),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(GuestNameBlock), findsOneWidget);
    await _end(tester);
  });

  // At text 2.0 the trip screen's bottom bar and island overflow on a
  // 320 pt phone for every ride (an ordinary ride too, before this job);
  // the guest block itself is checked on its own in a 320 pt card row.
  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('GuestNameBlock in a 320 pt row, text $scale: no overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 400),
              textScaler: TextScaler.linear(scale),
            ),
            child: const Scaffold(
              body: Padding(
                padding: EdgeInsets.fromLTRB(20, 2, 16, 2),
                child: Row(
                  children: [
                    Flexible(
                      child: GuestNameBlock(
                        guestName: 'Alexandrina-Maximiliana Oberhausen-Lund',
                        holderName: 'Bartholomew-Christopher',
                        nameStyle: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(width: 96),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(GuestNameBlock),
          matching: find.byType(Text),
        ),
      )) {
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
      }
    });
  }

  // TALK stays the account holder (contract guestBooking.driver / calls):
  // the chat header and sender, the call, "<name> cancelled" and the live
  // location card read the holder's name, never the passenger name.
  test('talk places keep the holder name', () {
    String src(String name) =>
        File('lib/presentation/driver/accept ride/$name').readAsStringSync();
    final chat = src('accept_ride_trip_chat.dart');
    // The message card (decision 319) says the holder, who writes it.
    expect(
      src('accept_ride_new_sheet.dart'),
      contains('String get _riderFirst => _riderName'),
    );
    expect(chat, contains('chatScreen(riderDisplayName: _riderName'));
    expect(
      src('accept_ride_live_location.dart'),
      contains('riderName: _riderName'),
    );
    // "<name> cancelled" stays the holder (the cash sheet names the guest,
    // owner 2026-12-06).
    expect(
      src('accept_ride_trip_outcome.dart'),
      contains('riderName: _riderName,\n      wasOnTrip'),
    );
    expect(
      src('accept_ride_trip_options.dart'),
      isNot(contains('_passengerName')),
    );
  });
}
