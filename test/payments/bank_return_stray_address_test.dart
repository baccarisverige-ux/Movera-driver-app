import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/location/driver_start_position.dart';
import 'package:movera/main.dart';
import 'package:movera/presentation/driver/home/components/island_messages.dart';
import 'package:movera/presentation/driver/home/home.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A bank can open Movera's address when no bank check waits any more (the
/// app was closed, or the driver came back by hand first). Stripe then says
/// "not mine" and iOS offers the address to Flutter, which would open the
/// first screen a second time on top (the control below).

/// FlutterAppDelegate.handleOpenURL: deep links are ON when Info.plist does
/// not say; OFF = Flutter never hears of the address.
bool _deepLinksOn(String infoPlist) =>
    RegExp(
      r'<key>FlutterDeepLinkingEnabled</key>\s*<(true|false)/>',
    ).firstMatch(infoPlist)?.group(1) !=
    'false';

String _infoPlist() => File('ios/Runner/Info.plist').readAsStringSync();

/// What the iPhone engine does with an address no plugin took.
Future<void> _arrives(
  WidgetTester tester,
  String address, {
  required bool deepLinks,
}) async {
  if (deepLinks) {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(
        MethodCall('pushRouteInformation', {'location': address}),
      ),
      (_) {},
    );
  }
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _start(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  IslandMessages.reset();
  ScheduledRideStore.reset();
  DriverStartPosition.clearMemory();
  await (await SharedPreferences.getInstance()).setString(
    DriverStartPosition.key,
    '{"lat":59.3326,"lng":18.0649}',
  );
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MoveraApp());
  await tester.pump(const Duration(milliseconds: 500));
}

Finder get _homes => find.byType(DriverHome, skipOffstage: false);

NavigatorState _navigator(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

void main() {
  for (final address in [
    'movera-driver://stripe-redirect',
    'movera-driver://safepay',
  ]) {
    testWidgets('$address with nothing waiting leaves the screen', (
      tester,
    ) async {
      await _start(tester);
      final home = tester.state(_homes);
      await _arrives(tester, address, deepLinks: _deepLinksOn(_infoPlist()));
      expect(tester.takeException(), isNull);
      expect(_navigator(tester).canPop(), isFalse);
      expect(_homes, findsOneWidget);
      expect(tester.state(_homes), same(home));
      expect(find.byType(ErrorWidget), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('control: with deep links on, a second first screen opens', (
    tester,
  ) async {
    await _start(tester);
    await _arrives(tester, 'movera-driver://stripe-redirect', deepLinks: true);
    final broken =
        tester.takeException() != null || _navigator(tester).canPop();
    expect(broken, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
