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
import 'package:movera/presentation/driver/home/components/important_reminders.dart';
import 'package:movera/presentation/driver/home/reminder_fix_page.dart';

/// Contract v0.18.226 P1b driver step (contract.json#sellerDetails; owner
/// 2026-12-16: the seller of a ride is the driver's company; Fable driver
/// GO): the fleet OWNER's company details — the address (only while empty;
/// once set it is locked and Movera changes it), the VAT answer and the VAT
/// number (only with Yes), the from-date read only; the server's refusal
/// words from the contract; "Start my own company" asks the VAT answer too;
/// the fleet_address_missing Home line opens the screen. Written before the
/// code.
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
  if (vatRegistered == null) 'vatUnknown': true,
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
  _Server(this.fleet, {this.owner = true, this.refuse});
  Map<String, Object?> fleet;
  final bool owner;

  /// A reason the PUT answers with (400), when set.
  final String? refuse;
  final sent = <(String, String, Map<String, dynamic>?)>[];

  DriverAccountSession session() {
    final api = ApiClient(
      client: MockClient((request) async {
        final body = request.body.isEmpty
            ? null
            : jsonDecode(request.body) as Map<String, dynamic>;
        sent.add((request.method, request.url.path, body));
        final path = request.url.path;
        if (path == DriverAccountRepository.sellerDetailsPath) {
          if (refuse != null) {
            return _json(400, {
              'code': 'invalid_request',
              'message': 'no',
              'reason': refuse,
              'requestId': 'r',
              'retryable': false,
            });
          }
          fleet = {...fleet, ...?body, 'version': (fleet['version'] as int) + 1}
            ..remove('expectedVersion');
          if ((fleet['address'] as String? ?? '').isNotEmpty) {
            fleet.remove('addressMissing');
          }
          return _json(200, fleet);
        }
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

  Iterable<Map<String, dynamic>?> puts() => sent
      .where(
        (s) =>
            s.$1 == 'PUT' && s.$2 == DriverAccountRepository.sellerDetailsPath,
      )
      .map((s) => s.$3);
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

Fleet _model(Map<String, Object?> json) =>
    Fleet.fromJson(Map<String, dynamic>.from(json));

void main() {
  test('the app words are the contract texts (sellerDetails.texts, '
      'reasons, the Home line), en / sv / fr', () {
    final c =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final sd = (c['sellerDetails'] as Map)['texts'] as Map;
    final reasons = sd['reasons'] as Map;
    final reminders =
        ((c['driverOnboarding'] as Map)['reminders'] as Map)['texts'] as Map;
    for (final lang in ['en', 'sv', 'fr']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
              as Map<String, dynamic>;
      for (final (key, arbKey) in sellerTextKeys) {
        expect(arb[arbKey], (sd[key] as Map)[lang], reason: '$lang $key');
      }
      for (final reason in sellerReasons) {
        expect(
          arb[sellerReasonKey(reason)],
          (reasons[reason] as Map)[lang],
          reason: '$lang $reason',
        );
      }
      expect(
        arb['remFleetAddressMissing'],
        (reminders['fleet_address_missing'] as Map)[lang],
      );
      // Step 2F: the VAT-answer reminder, same words as texts.vatUnknown.
      expect(
        arb['remFleetVatUnknown'],
        (reminders['fleet_vat_unknown'] as Map)[lang],
      );
    }
  });

  test('every refusal reason of the contract has its words', () {
    final c =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final reasons = ((c['sellerDetails'] as Map)['reasons'] as List)
        .cast<String>();
    expect(sellerReasons.toSet(), reasons.toSet());
  });

  test('the body: only what changed, with the version; the contract '
      'refusals before any call', () {
    final empty = _model(_fleet());
    expect(
      sellerBody(
        empty,
        const SellerForm(address: ' ', vat: VatAnswer.unknown, vatNumber: ''),
      ),
      const SellerBody.refused('fleet_address_required'),
    );
    expect(
      sellerBody(
        empty,
        const SellerForm(
          address: 'Storgatan 1,  Solna',
          vat: VatAnswer.yes,
          vatNumber: ' ',
        ),
      ),
      const SellerBody.refused('vat_number_required'),
    );
    expect(
      sellerBody(
        empty,
        const SellerForm(
          address: 'Storgatan 1,  Solna',
          vat: VatAnswer.yes,
          vatNumber: 'SE556036079301',
        ),
      ).body,
      {
        'expectedVersion': 4,
        'address': 'Storgatan 1, Solna',
        'vatRegistered': true,
        'vatNumber': 'SE556036079301',
      },
    );
    final set = _model(
      _fleet(
        address: 'Storgatan 1, Solna',
        vatRegistered: true,
        vatNumber: 'SE556036079301',
      ),
    );
    // The address is locked once set: it is never sent again.
    expect(
      sellerBody(
        set,
        const SellerForm(
          address: 'Storgatan 1, Solna',
          vat: VatAnswer.no,
          vatNumber: 'SE556036079301',
        ),
      ).body,
      {'expectedVersion': 4, 'vatRegistered': false},
    );
    expect(
      sellerBody(
        set,
        const SellerForm(
          address: 'Storgatan 1, Solna',
          vat: VatAnswer.yes,
          vatNumber: 'SE556036079301',
        ),
      ),
      const SellerBody.nothing(),
    );
  });

  test('"Start my own company": the VAT number only with Yes, through the '
      'same rules', () {
    expect(
      startCompanyVat(VatAnswer.yes, ' SE556036079301 '),
      const StartCompanyVat.number('SE556036079301'),
    );
    expect(
      startCompanyVat(VatAnswer.yes, ''),
      const StartCompanyVat.refused('vat_number_required'),
    );
    expect(startCompanyVat(VatAnswer.no, 'SE1'), const StartCompanyVat.no());
    expect(
      startCompanyVat(VatAnswer.unknown, ''),
      const StartCompanyVat.none(),
    );
  });

  test('the Home line: its words and its button open Company details', () {
    DriverLanguage.applyZone(AppLanguages.forCountry('SE'));
    final list = DriverReminderList.fromJson({
      'blocksOnline': 1,
      'items': [
        {
          'kind': 'fleet_address_missing',
          'level': 'blocks_online',
          'fix': {'target': 'fleet_seller_details'},
        },
      ],
    });
    final line = list.items.single;
    expect(line.fix?.target, ReminderFixTarget.fleetSellerDetails);
    final words = reminderWords(line, nameOf: (t) => t, owner: true);
    expect(words.title, tr.remFleetAddressMissing);
    expect(words.action, tr.sellerTitle);
    final page = reminderFixPage(_Server(_fleet()).session(), line, line.fix!);
    expect(page, isA<FleetSellerDetailsScreen>());
  });

  test('step 2F: fleet_vat_unknown reads its words, the button opens '
      'Company details; Fleet.vatUnknown is read', () {
    DriverLanguage.applyZone(AppLanguages.forCountry('SE'));
    final list = DriverReminderList.fromJson({
      'blocksOnline': 0,
      'items': [
        {
          'kind': 'fleet_vat_unknown',
          'level': 'due_soon',
          'fix': {'target': 'fleet_seller_details'},
        },
      ],
    });
    final line = list.items.single;
    final words = reminderWords(line, nameOf: (t) => t, owner: true);
    expect(words.title, tr.remFleetVatUnknown);
    expect(
      tr.remFleetVatUnknown,
      'Svara på om företaget är momsregistrerat. Utan svaret får kunderna '
      'ingen faktura.',
    );
    expect(words.action, tr.sellerTitle);
    expect(
      reminderFixPage(_Server(_fleet()).session(), line, line.fix!),
      isA<FleetSellerDetailsScreen>(),
    );
    expect(Fleet.fromJson(_fleet(address: 'Gatan 1')).vatUnknown, isTrue);
    expect(
      Fleet.fromJson(
        _fleet(address: 'Gatan 1', vatRegistered: false),
      ).vatUnknown,
      isFalse,
    );
  });

  for (final country in ['SE', 'FR']) {
    group(country, () {
      setUp(() => DriverLanguage.applyZone(AppLanguages.forCountry(country)));

      testWidgets('empty company: the address field and the missing line; '
          'the VAT number only with Yes; Yes without a number is refused in '
          'the server words, nothing is sent', (tester) async {
        final server = _Server(_fleet());
        await _host(
          tester,
          FleetSellerDetailsScreen(account: server.session()),
        );
        expect(find.text(tr.sellerTitle), findsWidgets);
        expect(
          find.byKey(const ValueKey('seller-address-missing')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('seller-address')), findsOneWidget);
        expect(find.byKey(const ValueKey('seller-vat-number')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('seller-vat-yes')));
        await _settle(tester);
        expect(find.byKey(const ValueKey('seller-vat-number')), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('seller-address')),
          'Storgatan 1, Solna',
        );
        await tester.tap(find.byKey(const ValueKey('seller-save')));
        await _settle(tester);
        expect(find.text(tr.sellerReasonVatNumberRequired), findsOneWidget);
        expect(server.puts(), isEmpty);
        await tester.enterText(
          find.byKey(const ValueKey('seller-vat-number')),
          'SE556036079301',
        );
        await tester.tap(find.byKey(const ValueKey('seller-save')));
        await _settle(tester);
        expect(server.puts().single, {
          'expectedVersion': 4,
          'address': 'Storgatan 1, Solna',
          'vatRegistered': true,
          'vatNumber': 'SE556036079301',
        });
        expect(find.text(tr.sellerSaved), findsOneWidget);
        // Saved: the address is locked now.
        expect(find.byKey(const ValueKey('seller-address')), findsNothing);
        expect(find.text(tr.sellerAskMovera), findsOneWidget);
      });

      testWidgets('a set address is locked; the from-date is read only; a '
          'server refusal shows the contract words', (tester) async {
        final server = _Server(
          _fleet(
            address: 'Storgatan 1, Solna',
            vatRegistered: true,
            vatNumber: 'SE556036079301',
            from: '2026-01-01',
          ),
          refuse: 'invalid_vat_number',
        );
        await _host(
          tester,
          FleetSellerDetailsScreen(account: server.session()),
        );
        expect(find.byKey(const ValueKey('seller-address')), findsNothing);
        expect(find.text('Storgatan 1, Solna'), findsOneWidget);
        expect(find.text(tr.sellerAskMovera), findsOneWidget);
        expect(find.byKey(const ValueKey('seller-vat-from')), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget); // only the VAT number
        await tester.enterText(
          find.byKey(const ValueKey('seller-vat-number')),
          'SE1',
        );
        await tester.tap(find.byKey(const ValueKey('seller-save')));
        await _settle(tester);
        expect(find.text(tr.sellerReasonInvalidVatNumber), findsOneWidget);
      });

      testWidgets('My fleet: the owner has a Company details row and the '
          'missing-address line; a member sees nothing new', (tester) async {
        await _host(
          tester,
          MyFleetScreen(account: _Server(_fleet()).session()),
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
          findsOneWidget,
        );
        await _host(
          tester,
          MyFleetScreen(account: _Server(_fleet(), owner: false).session()),
        );
        expect(
          find.byKey(const ValueKey('fleet-seller-details')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('fleet-address-missing')),
          findsNothing,
        );
      });

      testWidgets('step 2F My fleet: the amber VAT line while the answer is '
          'missing; address first; gone once answered', (tester) async {
        Future<void> show(Map<String, Object?> fleet) async {
          // A fresh screen each time (it reads the fleet once).
          await tester.pumpWidget(const SizedBox());
          await _host(tester, MyFleetScreen(account: _Server(fleet).session()));
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('fleet-seller-details')),
            200,
          );
        }

        await show(_fleet(address: 'Gatan 1, 111 22 Stockholm'));
        expect(find.byKey(const ValueKey('fleet-vat-unknown')), findsOneWidget);
        expect(find.text(tr.sellerVatUnknown), findsOneWidget);
        expect(
          find.byKey(const ValueKey('fleet-address-missing')),
          findsNothing,
        );
        await show(_fleet());
        expect(find.byKey(const ValueKey('fleet-vat-unknown')), findsNothing);
        expect(
          find.byKey(const ValueKey('fleet-address-missing')),
          findsOneWidget,
        );
        await show(_fleet(address: 'Gatan 1', vatRegistered: false));
        expect(find.byKey(const ValueKey('fleet-vat-unknown')), findsNothing);
      });

      testWidgets('Start my own company: VAT Yes needs the number (same '
          'words); the number goes in company.vatNumber', (tester) async {
        final server = _Server(_fleet(), owner: false);
        final session = server.session();
        await _host(tester, StartCompanyScreen(account: session));
        await tester.enterText(
          find.byKey(const ValueKey('start-company-name')),
          'Nord AB',
        );
        await tester.enterText(
          find.byKey(const ValueKey('start-company-org')),
          '556036-0793',
        );
        await tester.enterText(
          find.byKey(const ValueKey('start-company-address')),
          'Storgatan 1, Solna',
        );
        expect(
          find.byKey(const ValueKey('start-company-vat-number')),
          findsNothing,
        );
        await tester.tap(find.byKey(const ValueKey('start-company-vat-yes')));
        await _settle(tester);
        await tester.ensureVisible(
          find.byKey(const ValueKey('start-company-send')),
        );
        await tester.tap(find.byKey(const ValueKey('start-company-send')));
        await _settle(tester);
        expect(find.text(tr.sellerReasonVatNumberRequired), findsOneWidget);
        expect(
          server.sent.where(
            (s) => s.$2 == DriverAccountRepository.startCompanyPath,
          ),
          isEmpty,
        );
        await tester.enterText(
          find.byKey(const ValueKey('start-company-vat-number')),
          'SE556036079301',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('start-company-send')),
        );
        await tester.tap(find.byKey(const ValueKey('start-company-send')));
        await _settle(tester);
        // The screen's own confirm question (unchanged), then the send.
        await tester.tap(find.text(tr.startCompanySend).last);
        await _settle(tester);
        final post = server.sent
            .firstWhere((s) => s.$2 == DriverAccountRepository.startCompanyPath)
            .$3!;
        expect((post['company'] as Map)['vatNumber'], 'SE556036079301');
      });
    });
  }

  // ---------------------------------------------------------------- PNGs
  testWidgets('screenshots sv (SELLER_SHOTS)', (tester) async {
    final dir = Platform.environment['SELLER_SHOTS'];
    if (dir == null) return;
    await _loadFonts();
    DriverLanguage.applyZone(AppLanguages.forCountry('SE'));
    Future<void> shot(
      String name,
      Widget screen, {
      Future<void> Function()? before,
      double height = 844,
    }) async {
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
      if (before != null) await before();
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
      '1-company-details-empty',
      FleetSellerDetailsScreen(account: _Server(_fleet()).session()),
    );
    await shot(
      '2-company-details-filled',
      FleetSellerDetailsScreen(account: _Server(_fleet()).session()),
      before: () async {
        await tester.enterText(
          find.byKey(const ValueKey('seller-address')),
          'Storgatan 1, 171 64 Solna',
        );
        await tester.tap(find.byKey(const ValueKey('seller-vat-yes')));
        await _settle(tester);
        await tester.enterText(
          find.byKey(const ValueKey('seller-vat-number')),
          'SE556036079301',
        );
        await _settle(tester);
      },
    );
    await shot(
      '3-company-details-refused-no-number',
      FleetSellerDetailsScreen(account: _Server(_fleet()).session()),
      before: () async {
        await tester.enterText(
          find.byKey(const ValueKey('seller-address')),
          'Storgatan 1, 171 64 Solna',
        );
        await tester.tap(find.byKey(const ValueKey('seller-vat-yes')));
        await _settle(tester);
        await tester.tap(find.byKey(const ValueKey('seller-save')));
        await _settle(tester);
      },
    );
    await shot(
      '4-company-details-locked-vat-yes',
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
      '5-start-company-vat',
      StartCompanyScreen(account: _Server(_fleet(), owner: false).session()),
      height: 1000,
      before: () async {
        await tester.enterText(
          find.byKey(const ValueKey('start-company-name')),
          'Nord AB',
        );
        await tester.enterText(
          find.byKey(const ValueKey('start-company-org')),
          '556036-0793',
        );
        await tester.enterText(
          find.byKey(const ValueKey('start-company-address')),
          'Storgatan 1, 171 64 Solna',
        );
        await tester.tap(find.byKey(const ValueKey('start-company-vat-yes')));
        await _settle(tester);
        await tester.enterText(
          find.byKey(const ValueKey('start-company-vat-number')),
          'SE556036079301',
        );
        await _settle(tester);
      },
    );
    await shot(
      '6-home-reminder',
      Scaffold(
        body: ListView(
          children: [
            ImportantRemindersBox(
              store: DriverRemindersStore()
                ..replace(
                  DriverReminderList.fromJson({
                    'blocksOnline': 1,
                    'items': [
                      {
                        'kind': 'fleet_address_missing',
                        'level': 'blocks_online',
                        'fix': {'target': 'fleet_seller_details'},
                      },
                    ],
                  }),
                ),
              owner: true,
              ownerOfPendingFleet: true,
              active: false,
              onFix: (_) {},
            ),
          ],
        ),
      ),
      height: 400,
    );
    await shot(
      '7-my-fleet-row',
      MyFleetScreen(account: _Server(_fleet()).session()),
      height: 1400,
    );
    // Step 2F: an address but no VAT answer (orange line, amber My fleet line).
    await shot(
      '8-home-reminder-vat-unknown',
      Scaffold(
        body: ListView(
          children: [
            ImportantRemindersBox(
              store: DriverRemindersStore()
                ..replace(
                  DriverReminderList.fromJson({
                    'blocksOnline': 0,
                    'items': [
                      {
                        'kind': 'fleet_vat_unknown',
                        'level': 'due_soon',
                        'fix': {'target': 'fleet_seller_details'},
                      },
                    ],
                  }),
                ),
              owner: true,
              ownerOfPendingFleet: false,
              active: true,
              onFix: (_) {},
            ),
          ],
        ),
      ),
      height: 400,
    );
    await tester.pumpWidget(const SizedBox());
    await shot(
      '9-my-fleet-vat-unknown',
      MyFleetScreen(
        account: _Server(
          _fleet(address: 'Storgatan 1, 171 64 Solna'),
        ).session(),
      ),
      height: 1400,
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
