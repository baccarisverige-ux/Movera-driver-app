// My fleet, driver new design (P3): the handlers do the same as before the
// new look. Copy puts the code on the clipboard; Invite driver opens the
// invite sheet; Remove and Cancel ask first; Add car and Company details
// open their pages.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/fleet_seller_details_screen.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'my_fleet_fixtures.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
  });

  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(393, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: MyFleetScreen(account: fleetPictureSession())),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Copy puts the fleet code on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('fleet-copy')));
    await tester.pumpAndSettle();
    expect(copied, 'MV-4K7P2');
    expect(find.text(tr.fleetCodeCopied), findsOneWidget);
  });

  testWidgets('Invite driver opens the invite sheet', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('fleet-invite-driver')));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsWidgets);
  });

  testWidgets('Remove and Cancel ask first', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('fleet-remove-drv_2')));
    await tester.pumpAndSettle();
    expect(find.text(tr.fleetRemoveDriverQ('Adam Provsson')), findsOneWidget);
    await tester.tap(find.text(tr.cancel).last);
    await tester.pumpAndSettle();
    // The owner cannot remove himself.
    expect(find.byKey(const ValueKey('fleet-remove-drv_1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('invitation-cancel-inv_1')));
    await tester.pumpAndSettle();
    expect(find.text(tr.fleetCancelInviteQ), findsOneWidget);
  });

  testWidgets('Add car and Company details open their pages', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('fleet-add-car')));
    await tester.pumpAndSettle();
    expect(find.byType(AddCarScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fleet-seller-details')));
    await tester.pumpAndSettle();
    expect(find.byType(FleetSellerDetailsScreen), findsOneWidget);
  });
}
