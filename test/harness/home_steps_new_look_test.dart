// The phone runs' own steps on Home, in the menu and on the rider's code
// (integration_test/staging/driver_steps.dart, trip_steps.dart), done here on
// the real pages: the runs themselves need a phone in Test Lab and the
// staging server, so a new look could break their finders unseen.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/safety%20toolkits/safety_toolkits.dart';

import '../../integration_test/staging/driver_steps.dart';
import '../../integration_test/staging/trip_steps.dart';
import '../widget/home_suite/_helpers.dart';

Future<void> _home(WidgetTester tester) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await pumpHome(tester, const Size(375, 812));
}

void main() {
  registerCommonSetUp();

  testWidgets('go online, take the offer, menu page over the ride and back', (
    tester,
  ) async {
    await _home(tester);
    expect(await tapGoOnline(tester), isTrue);
    expect(
      await pumpUntil(tester, () => offerControl() != null),
      isTrue,
      reason: 'the demo offer',
    );
    expect(await acceptOffer(tester, offerControl()!), isTrue);
    await advanceAnimation(tester, const Duration(milliseconds: 800));
    expect(onTripTop(), isTrue);
    expect(await menuPageAndBack(tester, tr.rideHistory), isNull);
    expect(onTripTop(), isTrue);
    expectNoException(tester);
  });

  // T18 (owner 27 Dec): sheet down the button never goes offline; the step
  // puts the sheet up, then one tap on "OFF".
  testWidgets('go offline from the sheet down: the step puts it up', (
    tester,
  ) async {
    await _home(tester);
    expect(await tapGoOnline(tester), isTrue);
    await advanceAnimation(tester, const Duration(milliseconds: 1800));
    // New Year design 19: the light goes once around, then "ON".
    await settleGoButton(tester);
    expect(find.text('Go'), findsNothing);
    expect(find.text('ON'), findsOneWidget);
    expect(await goOffline(tester), isTrue);
    expect(byKey('home-go-word'), findsOneWidget);
    expect(find.text('Go'), findsWidgets);
    expectNoException(tester);
  });

  testWidgets('go offline with the Home sheet up', (tester) async {
    await _home(tester);
    expect(await tapGoOnline(tester), isTrue);
    await advanceAnimation(tester, const Duration(milliseconds: 1200));
    await settleGoButton(tester);
    await openPanel(tester);
    expect(byKey('home-go-hand'), findsOneWidget);
    expect(await goOffline(tester), isTrue);
    expect(byKey('home-go-word'), findsOneWidget);
    expectNoException(tester);
  });

  testWidgets('safety opens from Home and Back closes it', (tester) async {
    await _home(tester);
    // As staging_device_test.dart does it.
    final button = byKey('home-safety-button');
    final ink = find.descendant(of: button, matching: find.byType(InkWell));
    if (shows(ink)) {
      tester.widget<InkWell>(ink.first).onTap?.call();
    } else {
      await tester.tap(button);
    }
    await advanceAnimation(tester, const Duration(milliseconds: 800));
    expect(find.byType(SafetyToolKits), findsOneWidget);
    await backToHome(tester);
    expect(onHomeOnly(tester), isTrue);
    expectNoException(tester);
  });

  testWidgets('every menu row and dock button the runs open is there', (
    tester,
  ) async {
    await _home(tester);
    // T18 (owner 27 Dec): the flat bar's two buttons.
    expect(find.byTooltip(tr.ridePreferences), findsWidgets);
    expect(byKey('home-bar-quick-pages'), findsOneWidget);
    final menu = find.byTooltip(tr.menu).hitTestable();
    expect(await homeMenuTappable(tester, menu), isTrue);
    await tester.tap(menu.first);
    await advanceAnimation(tester, const Duration(milliseconds: 600));
    for (final row in [
      tr.profile,
      tr.wallet,
      tr.rideHistory,
      tr.notifications,
      tr.settings,
      tr.scheduledRides,
    ]) {
      expect(await menuEntry(tester, row), findsOneWidget, reason: row);
    }
    await backToHome(tester);
    expect(onHomeOnly(tester), isTrue);
    expectNoException(tester);
  });
}
