import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/presentation/driver/account/contact_change_screen.dart';
import 'package:movera/presentation/driver/account/fleet_seller_details_screen.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/account/start_company_screen.dart';
import 'package:movera/presentation/driver/profile/delete_account.dart';
import 'package:movera/presentation/driver/profile/legal_document.dart';
import 'package:movera/widgets/movera_page.dart';

import 'design_pages_harness.dart';

/// The fleet and account pages in the new design (approved pictures wfle1
/// and wall1), and that what they do is as before.
class _Server {
  _Server({this.member = false});

  final bool member;
  final sent = <String>[];

  Map<String, Object?> get _profile => {
    'driverId': 'drv_1',
    'accountStatus': 'active',
    'onlineStatus': 'offline',
    'firstName': 'Eva',
    'lastName': 'Example',
    'email': 'owner@example.test',
    'accountType': member ? 'driver' : 'fleet',
    'country': 'SE',
    'zoneIds': ['Z001'],
    'categoryIds': <Object>[],
    'vehicleId': 'veh_1',
    'fleet': {
      'fleetId': 'flt_1',
      'name': 'City Taxi',
      'role': member ? 'member' : 'owner',
      'status': 'approved',
    },
    'documents': <Object>[],
    'requiredDocuments': <Object>[],
    'version': 1,
  };

  static Map<String, Object?> _driver(String id, String last, String status) =>
      {
        'driverId': id,
        'firstName': id == 'drv_1' ? 'Eva' : 'Adam',
        'lastName': last,
        'accountStatus': status,
        'onlineStatus': 'offline',
      };

  static const _fleet = {
    'fleet': {
      'fleetId': 'flt_1',
      'name': 'City Taxi',
      'orgNumber': '5560000000',
      'country': 'SE',
      'cityId': 'stockholm_lan',
      'ownerDriverId': 'drv_1',
      'ownerName': 'Eva Example',
      'ownerEmail': 'owner@example.test',
      'address': 'Example Street 12, 111 22 Stockholm',
      'vatRegistered': true,
      'vatNumber': 'SE556000000001',
      'vatRegisteredFrom': '2024-01-01',
      'status': 'approved',
      'code': 'MV-4K7P2',
      'version': 1,
    },
    'vehicles': [
      {
        'vehicleId': 'veh_1',
        'make': 'Volvo',
        'model': 'S90',
        'year': 2022,
        'color': 'Black',
        'plate': 'ABC 123',
        'seats': 4,
        'categoryIds': ['economy', 'comfort'],
        'status': 'approved',
        'version': 1,
        'fleetId': 'flt_1',
        'driverId': 'drv_1',
        'documents': <Object>[],
        'requiredDocuments': <Object>[],
      },
    ],
    'invitations': [
      {
        'invitationId': 'inv_1',
        'fleetId': 'flt_1',
        'fleetName': 'City Taxi',
        'direction': 'owner_invite',
        'phone': '+46700000000',
        'status': 'pending',
        'version': 1,
      },
    ],
  };

  DriverAccountSession session() {
    final api = ApiClient(
      client: MockClient((request) async {
        final path = request.url.path;
        if (request.method != 'GET') sent.add('${request.method} $path');
        final Object body;
        if (path == DriverAccountRepository.profilePath) {
          body = _profile;
        } else if (path.endsWith('/driver/fleet')) {
          body = {
            ..._fleet,
            'drivers': [
              _driver('drv_1', 'Example', 'active'),
              _driver('drv_2', 'Sample', 'on_hold'),
            ],
          };
        } else {
          body = {'items': <Object>[]};
        }
        return http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
    return DriverAccountSession(repository: DriverAccountRepository(api))
      ..replace(DriverAccount.fromJson(Map<String, dynamic>.from(_profile)));
  }
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

/// The tall picture of a page that is longer than the phone.
Future<void> _tall(WidgetTester t, double height) async {
  t.view.physicalSize = Size(393, height);
  await _settle(t);
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  setUpAll(loadDesignFonts);

  /// The car picture and the make's logo need real time to load.
  Future<void> images(WidgetTester t) async {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await _settle(t);
  }

  testWidgets('My fleet, the owner (wfle1)', (t) async {
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    final server = _Server();
    final shared = <String>[];
    final key = await pumpDesignPage(
      t,
      MyFleetScreen(
        account: server.session(),
        share: (text) async => shared.add(text),
      ),
    );
    await _tall(t, 1017);
    await images(t);
    await designShot(t, key, 'wfle1-built');
    // Company, code, invitations, drivers, cars, company details.
    final order = [
      'fleet-card',
      'fleet-code',
      'invitation-inv_1',
      'fleet-invite-driver',
      'fleet-driver-drv_1',
      'fleet-driver-drv_2',
      'car-veh_1',
      'fleet-add-car',
      'fleet-seller-details',
    ].map((k) => t.getTopLeft(_key(k)).dy).toList();
    expect(order, [...order]..sort());
    expect(_key('fleet-remove-drv_1'), findsNothing, reason: 'himself');
    for (final word in ['fleet-copy', 'fleet-share', 'fleet-remove-drv_2']) {
      final size = t.getSize(_key(word));
      expect(size.shortestSide, greaterThanOrEqualTo(44), reason: word);
    }
    await t.tap(_key('fleet-copy'));
    await t.tap(_key('fleet-share'));
    await _settle(t);
    expect(copied, ['MV-4K7P2']);
    expect(shared.single, contains('MV-4K7P2'));
    // Remove asks first; No sends nothing.
    await t.tap(_key('fleet-remove-drv_2'));
    await _settle(t);
    expect(find.text(tr.fleetRemoveDriverQ('Adam Sample')), findsOneWidget);
    await t.tap(find.text(tr.cancel).last);
    await _settle(t);
    expect(server.sent, isEmpty);
    await t.tap(_key('fleet-remove-drv_2'));
    await _settle(t);
    await t.tap(_key('confirm-yes'));
    await _settle(t);
    expect(server.sent, hasLength(1));
  });

  testWidgets('Invite driver (wall1 no. 5)', (t) async {
    final key = await pumpDesignPage(
      t,
      MyFleetScreen(account: _Server().session()),
    );
    await _settle(t);
    await t.tap(_key('fleet-invite-driver'));
    await _settle(t);
    expect(find.byType(MoveraSheet), findsOneWidget);
    expect(t.widget<MoveraButton>(_key('invite-send')).onTap, isNull);
    await t.enterText(_key('invite-phone'), '070-000 00 00');
    await _settle(t);
    await designShot(t, key, 'wall1-5-built');
    expect(t.widget<MoveraButton>(_key('invite-send')).onTap, isNotNull);
    expect(
      t.widget<EditableText>(find.byType(EditableText).last).focusNode.hasFocus,
      isTrue,
      reason: 'the keyboard opens with the sheet',
    );
    // The button stays above the keyboard.
    t.view.viewInsets = const FakeViewPadding(bottom: 336);
    addTearDown(t.view.resetViewInsets);
    await _settle(t);
    expect(t.getRect(_key('invite-send')).bottom, lessThanOrEqualTo(852 - 336));
  });

  testWidgets('My fleet, a member', (t) async {
    final key = await pumpDesignPage(
      t,
      MyFleetScreen(account: _Server(member: true).session()),
    );
    await _tall(t, 1017);
    await images(t);
    await designShot(t, key, 'fleet-member-built');
    expect(_key('fleet-code'), findsNothing);
    expect(_key('fleet-add-car'), findsNothing);
    await t.tap(_key('fleet-leave'));
    await _settle(t);
    await designShot(t, key, 'fleet-leave-built');
    expect(find.text(tr.fleetLeaveQ('City Taxi')), findsOneWidget);
  });

  testWidgets('Company details (wall1 no. 4): shown, never changed', (t) async {
    final server = _Server();
    final key = await pumpDesignPage(
      t,
      FleetSellerDetailsScreen(account: server.session()),
    );
    await _settle(t);
    await designShot(t, key, 'wall1-4-built');
    expect(find.text('1 January 2024'), findsOneWidget);
    await t.tap(_key('seller-vat-answer'), warnIfMissed: false);
    await _settle(t);
    expect(t.widget<MoveraSwitch>(_key('seller-vat-answer')).value, isTrue);
    expect(server.sent, isEmpty);
  });

  testWidgets('Start my own company (wall1 no. 6)', (t) async {
    final server = _Server(member: true);
    final key = await pumpDesignPage(
      t,
      StartCompanyScreen(account: server.session()),
    );
    expect(t.widget<MoveraButton>(_key('start-company-send')).onTap, isNull);
    await t.enterText(_key('start-company-name'), 'City Taxi');
    await t.enterText(_key('start-company-org'), '556000-0000');
    await t.enterText(
      _key('start-company-address'),
      'Example Street 12, 111 22 Stockholm',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(t);
    await designShot(t, key, 'wall1-6-built');
    await t.tap(_key('start-company-send'));
    await _settle(t);
    expect(find.text(tr.startCompanyConfirmQ), findsOneWidget);
    expect(server.sent, isEmpty, reason: 'asks first');
  });

  testWidgets('Join your fleet and Change phone number', (t) async {
    var key = await pumpDesignPage(
      t,
      JoinFleetScreen(account: _Server().session()),
    );
    await designShot(t, key, 'join-built');
    expect(find.byType(MoveraField), findsNWidgets(3));
    key = await pumpDesignPage(
      t,
      ContactChangeScreen(
        account: _Server().session(),
        kind: ContactKind.phone,
      ),
    );
    await designShot(t, key, 'contact-built');
    expect(find.byType(MoveraField), findsOneWidget);
  });

  testWidgets('Delete my account (wall1 no. 2): asks, Stay sends nothing', (
    t,
  ) async {
    final server = _Server();
    var deleted = 0;
    final key = await pumpDesignPage(
      t,
      DeleteAccountScreen(
        account: server.session(),
        onDeleted: (_) async => deleted++,
      ),
    );
    await designShot(t, key, 'wall1-2-built');
    await t.tap(_key('delete-account-button'));
    await _settle(t);
    await designShot(t, key, 'delete-ask-built');
    await t.tap(_key('delete-account-cancel'));
    await _settle(t);
    expect(find.byType(MoveraSheet), findsNothing);
    expect(server.sent, isEmpty);
    expect(deleted, 0);
  });

  testWidgets('Privacy policy and Terms (wall1 no. 1)', (t) async {
    var key = await pumpDesignPage(t, LegalDocumentScreen.privacy);
    await designShot(t, key, 'wall1-1-built');
    expect(find.byType(MoveraBand), findsOneWidget);
    key = await pumpDesignPage(t, LegalDocumentScreen.terms);
    await designShot(t, key, 'terms-built');
    expect(find.byType(MoveraBand), findsNWidgets(2));
  });

  testWidgets('Log out (wall1 no. 3): only the red button is yes', (t) async {
    final answers = <bool>[];
    final key = await pumpDesignPage(
      t,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => answers.add(
              await askInSheet(
                context,
                title: ptr.logOutQ,
                body: ptr.profLogOutClears,
                yes: tr.logOut,
                no: tr.stay,
                red: true,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    Future<void> open() async {
      await t.tap(find.text('open'), warnIfMissed: false);
      await _settle(t);
    }

    await open();
    await designShot(t, key, 'wall1-3-built');
    await t.tap(find.text(tr.stay));
    await _settle(t);
    await open();
    await t.tap(find.byTooltip(tr.close));
    await _settle(t);
    await open();
    await t.tapAt(const Offset(200, 200));
    await _settle(t);
    await open();
    await t.tap(find.text(tr.logOut));
    await _settle(t);
    expect(answers, [false, false, false, true]);
  });
}
