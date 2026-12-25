import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/account/fleet_seller_details.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/zone_settings.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/presentation/driver/account/fleet_seller_details_screen.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/account/start_company_screen.dart';
import 'package:movera/widgets/movera_page.dart';

/// Contract v0.18.226 P1b driver step (contract.json#sellerDetails; owner
/// 2026-12-16: the seller of a ride is the driver's company). Step 2G (owner
/// 2026-12-17 "Already company send document prove vat and adress"): Movera
/// records the address and the VAT answer from the company's documents, so
/// Company details is READ-ONLY for the owner and the members, "Start my own
/// company" asks no VAT, there is no owner write and no company-details
/// reminder on Home. Written before the code.
http.Response _json(int status, Object map) => http.Response(
  jsonEncode(map),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, Object?> _fleet({
  String? address,
  bool? vatRegistered,
  String? vatNumber,
  String? from,
}) => {
  'fleetId': 'flt_1',
  'name': 'Nord AB',
  'orgNumber': '556036-0793',
  'country': 'SE',
  'cityId': 'stockholm_lan',
  'ownerDriverId': 'drv_9',
  'ownerName': 'Eva Nord',
  'status': 'pending',
  'driverCount': 1,
  'vehicleCount': 1,
  'createdAt': '2026-11-24T00:00:00Z',
  'version': 4,
  'address': ?address,
  'vatRegistered': ?vatRegistered,
  'vatNumber': ?vatNumber,
  'vatRegisteredFrom': ?from,
  if (address == null || address.isEmpty) 'addressMissing': true,
};

Map<String, Object?> _me({bool owner = true}) => {
  'driverId': 'drv_9',
  'accountStatus': 'on_hold',
  'onlineStatus': 'offline',
  'firstName': 'Eva',
  'lastName': 'Nord',
  'accountType': owner ? 'fleet' : 'driver',
  'country': 'SE',
  'cityId': 'stockholm_lan',
  'zoneIds': ['Z001'],
  'categoryIds': [],
  'fleet': {
    'fleetId': 'flt_1',
    'name': 'Nord AB',
    'role': owner ? 'owner' : 'member',
    'status': 'pending',
  },
  'documents': [],
  'requiredDocuments': [],
  'version': 2,
};

class _Server {
  _Server(this.fleet, {this.owner = true});
  Map<String, Object?> fleet;
  final bool owner;
  final sent = <(String, String, Map<String, dynamic>?)>[];

  DriverAccountSession session() {
    final api = ApiClient(
      client: MockClient((request) async {
        final body = request.body.isEmpty
            ? null
            : jsonDecode(request.body) as Map<String, dynamic>;
        sent.add((request.method, request.url.path, body));
        final path = request.url.path;
        if (path == DriverAccountRepository.fleetPath) {
          return _json(200, {
            'fleet': fleet,
            'drivers': <Object>[],
            'vehicles': <Object>[],
            'invitations': <Object>[],
          });
        }
        if (path == DriverAccountRepository.startCompanyPath) {
          return _json(200, _me());
        }
        if (path == DriverAccountRepository.profilePath) {
          return _json(200, _me(owner: owner));
        }
        return _json(200, {'items': <Object>[]});
      }),
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
    return DriverAccountSession(repository: DriverAccountRepository(api))
      ..replace(
        DriverAccount.fromJson(Map<String, dynamic>.from(_me(owner: owner))),
      );
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _host(WidgetTester tester, Widget page) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: page));
  await _settle(tester);
}

void main() {
  test('the app words are the contract texts (sellerDetails.texts), '
      'en / sv / fr; no owner-input words left', () {
    final c =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final sd = (c['sellerDetails'] as Map)['texts'] as Map;
    for (final lang in ['en', 'sv', 'fr']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
              as Map<String, dynamic>;
      for (final (key, arbKey) in sellerTextKeys) {
        expect(arb[arbKey], (sd[key] as Map)[lang], reason: '$lang $key');
      }
      expect(
        arb['sellerFromFleet'],
        (sd['fromFleet'] as Map)[lang],
        reason: '$lang fromFleet',
      );
      for (final gone in [
        'sellerSave',
        'sellerSaved',
        'sellerAddressMissing',
        'remFleetAddressMissing',
        'remFleetVatUnknown',
        'sellerVatUnknown',
      ]) {
        expect(arb.containsKey(gone), isFalse, reason: '$lang $gone');
      }
      expect(
        arb.keys.where((k) => k.startsWith('sellerReason')),
        isEmpty,
        reason: lang,
      );
    }
    expect(
      sd['askMovera']['sv'],
      'Kontakta Movera för att ändra företagsuppgifterna.',
    );
  });

  test('the contract has no owner write and no company-details reminder', () {
    final c =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final reminders = (c['driverOnboarding'] as Map)['reminders'] as Map;
    expect(
      (reminders['kinds'] as Map).containsKey('fleet_address_missing'),
      isFalse,
    );
    expect(
      (reminders['kinds'] as Map).containsKey('fleet_vat_unknown'),
      isFalse,
    );
    expect(
      (reminders['fixTargets'] as List).contains('fleet_seller_details'),
      isFalse,
    );
    expect(jsonEncode(c).contains('/driver/fleet/seller-details'), isFalse);
  });

  test('the VAT answer as words: Yes / No / — (not recorded yet)', () {
    DriverLanguage.applyZone(AppLanguages.forCountry('SE'));
    expect(vatAnswerText(true), 'Ja');
    expect(vatAnswerText(false), 'Nej');
    expect(vatAnswerText(null), '—');
    final model = Fleet.fromJson(
      Map<String, dynamic>.from(
        _fleet(
          address: 'Storgatan 1',
          vatRegistered: true,
          vatNumber: 'SE556036079301',
          from: '2026-12-16',
        ),
      ),
    );
    expect(model.vatRegistered, isTrue);
    expect(model.vatNumber, 'SE556036079301');
    expect(model.vatRegisteredFrom, '2026-12-16');
  });

  for (final country in ['SE', 'FR']) {
    group(country, () {
      setUp(() => DriverLanguage.applyZone(AppLanguages.forCountry(country)));

      testWidgets('Company details is read-only: what Movera recorded and '
          '"contact Movera"; no field, no Save, no call', (tester) async {
        final server = _Server(
          _fleet(
            address: 'Storgatan 1, 171 64 Solna',
            vatRegistered: true,
            vatNumber: 'SE556036079301',
            from: '2026-12-16',
          ),
        );
        await _host(
          tester,
          FleetSellerDetailsScreen(account: server.session()),
        );
        expect(
          tester
              .widget<MoveraFieldRow>(
                find.byKey(const ValueKey('seller-address')),
              )
              .value,
          'Storgatan 1, 171 64 Solna',
        );
        expect(
          tester
              .widget<MoveraSwitch>(
                find.byKey(const ValueKey('seller-vat-answer')),
              )
              .value,
          isTrue,
        );
        expect(find.text('SE556036079301'), findsOneWidget);
        expect(find.byKey(const ValueKey('seller-vat-from')), findsOneWidget);
        // Shown, never changed by the owner.
        expect(
          tester
              .widget<MoveraSwitch>(
                find.byKey(const ValueKey('seller-vat-answer')),
              )
              .onChanged,
          isNull,
        );
        expect(find.text(tr.sellerAskMovera), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.byType(ChoiceChip), findsNothing);
        expect(server.sent.where((s) => s.$1 != 'GET'), isEmpty);
      });

      testWidgets('not recorded yet: "—", no number; a member sees the same', (
        tester,
      ) async {
        for (final owner in [true, false]) {
          await tester.pumpWidget(const SizedBox());
          await _host(
            tester,
            FleetSellerDetailsScreen(
              account: _Server(_fleet(), owner: owner).session(),
            ),
          );
          expect(
            tester
                .widget<MoveraFieldRow>(
                  find.byKey(const ValueKey('seller-address')),
                )
                .value,
            '—',
          );
          expect(
            tester
                .widget<MoveraFieldRow>(
                  find.byKey(const ValueKey('seller-vat-answer')),
                )
                .value,
            '—',
          );
          expect(find.byKey(const ValueKey('seller-vat-number')), findsNothing);
          expect(find.byType(TextField), findsNothing);
        }
      });

      // A 8: the member drives for the seller, he is not the seller.
      testWidgets('the member reads the fromFleet sentence, the owner his '
          'own', (tester) async {
        final contract =
            jsonDecode(File('contracts/contract.json').readAsStringSync())
                as Map<String, dynamic>;
        final texts = (contract['sellerDetails'] as Map)['texts'] as Map;
        final lang = country == 'SE' ? 'sv' : 'fr';
        final forMember = (texts['fromFleet'] as Map)[lang] as String;
        final forOwner = (texts['whyNeeded'] as Map)[lang] as String;
        for (final owner in [true, false]) {
          await tester.pumpWidget(const SizedBox());
          await _host(
            tester,
            FleetSellerDetailsScreen(
              account: _Server(_fleet(), owner: owner).session(),
            ),
          );
          expect(
            find.text(forOwner),
            owner ? findsOneWidget : findsNothing,
            reason: 'owner: $owner',
          );
          expect(
            find.text(forMember),
            owner ? findsNothing : findsOneWidget,
            reason: 'owner: $owner',
          );
        }
      });

      testWidgets('My fleet: the Company details row for the owner and the '
          'member; no amber company line', (tester) async {
        for (final owner in [true, false]) {
          await tester.pumpWidget(const SizedBox());
          await _host(
            tester,
            MyFleetScreen(account: _Server(_fleet(), owner: owner).session()),
          );
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('fleet-seller-details')),
            200,
          );
          expect(
            find.byKey(const ValueKey('fleet-seller-details')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('fleet-address-missing')),
            findsNothing,
          );
          expect(find.byKey(const ValueKey('fleet-vat-unknown')), findsNothing);
        }
      });

      testWidgets('Start my own company asks no VAT', (tester) async {
        await _host(
          tester,
          StartCompanyScreen(
            account: _Server(_fleet(), owner: false).session(),
          ),
        );
        expect(find.byType(ChoiceChip), findsNothing);
        expect(find.text(tr.sellerVatRegistered), findsNothing);
      });
    });
  }

  test('the Home reminders know no company-details line (the server sends '
      'none; an unknown kind stays harmless)', () {
    DriverLanguage.applyZone(AppLanguages.forCountry('SE'));
    expect(
      ReminderFixTarget.values.map((t) => t.name),
      isNot(contains('fleetSellerDetails')),
    );
  });

  testWidgets('screenshots sv (SELLER_SHOTS)', (tester) async {
    final dir = Platform.environment['SELLER_SHOTS'];
    if (dir == null) return;
    await _loadFonts();
    DriverLanguage.applyZone(AppLanguages.forCountry('SE'));
    Future<void> shot(String name, Widget screen, {double height = 844}) async {
      tester.view.physicalSize = Size(390, height);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              fontFamily: 'Urbanist',
              fontFamilyFallback: const ['DejaVu'],
            ),
            home: screen,
          ),
        ),
      );
      await _settle(tester);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('$dir/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await shot(
      '1-company-details-read-only',
      FleetSellerDetailsScreen(
        account: _Server(
          _fleet(
            address: 'Storgatan 1, 171 64 Solna',
            vatRegistered: true,
            vatNumber: 'SE556036079301',
            from: '2026-12-16',
          ),
        ).session(),
      ),
    );
    await shot(
      '2-company-details-not-recorded',
      FleetSellerDetailsScreen(account: _Server(_fleet()).session()),
    );
    await shot(
      '3-my-fleet-row',
      MyFleetScreen(account: _Server(_fleet()).session()),
      height: 1400,
    );
    await shot(
      '4-start-company-no-vat',
      StartCompanyScreen(account: _Server(_fleet(), owner: false).session()),
      height: 1000,
    );
  });
}

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File(f);
      if (file.existsSync()) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }

  await load('Urbanist', [
    for (final w in [500, 600, 800]) 'assets/fonts/urbanist/Urbanist-$w.ttf',
  ]);
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/var/tmp/fl/flutter';
  await load('MaterialIcons', [
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
  await load('DejaVu', ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf']);
  await load('Roboto', [
    '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
  ]);
}
