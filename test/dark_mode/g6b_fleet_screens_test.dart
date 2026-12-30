import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/presentation/driver/account/fleet_seller_details_screen.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/account/start_company_screen.dart';
import 'package:movera/widgets/car_picture.dart';
import 'package:movera/widgets/color_picker.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:movera/widgets/movera_auth_colours.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';

/// Dark mode G6b (plan DARK-MODE-DRIVER-PLAN-2026-12-30): My fleet (owner
/// and member), invite a driver, the company details, start my own
/// company, join a fleet and the yes/no sheet in light AND dark. Only
/// colours moved; words, actions and handlers are as before (their own
/// tests, unchanged, say so).
void main() {
  setUpAll(() async {
    await loadDesignFonts();
    final urbanist = FontLoader('Urbanist');
    for (final w in [500, 600, 800]) {
      urbanist.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/urbanist/Urbanist-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await urbanist.load();
    if (Platform.environment['DARK_SHOTS'] != null) {
      final roboto = FontLoader('Roboto');
      for (final w in ['400', '500', '600']) {
        roboto.addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await roboto.load();
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DriverAppTexts.language = 'en';
  });

  final shots = Platform.environment['DARK_SHOTS'];

  /// As G5 and part 1: dark reads (4.5:1, icons 3:1); light is today, a
  /// text reading below that TODAY is named in [lightToday] (light only; a
  /// key names the start of a long text); [bothModes] names exceptions.
  Future<void> readable(
    WidgetTester t,
    Future<_Screen> Function(WidgetTester t) make, {
    required String shot,
    Map<String, String> lightToday = const {},
    Map<String, String> bothModes = const {},
    Size size = const Size(393, 852),
  }) async {
    final issues = <ContrastIssue>[];
    for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
      final screen = await make(t);
      issues.addAll(
        await contrastIssuesIn(
          t,
          (_) => screen.page,
          mode: mode,
          light: moveraLightTheme(),
          dark: moveraDarkTheme(),
          size: size,
          settle: (t) async {
            for (var i = 0; i < 6; i++) {
              await t.pump(const Duration(milliseconds: 400));
            }
            await screen.settle?.call(t);
          },
        ),
      );
      await _shot(t, shots, '$shot-${mode.name}');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }
    final unexpected = [
      for (final i in issues)
        if (!bothModes.keys.any(i.text.startsWith) &&
            (i.mode == ThemeMode.dark ||
                !lightToday.keys.any(i.text.startsWith)))
          i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  const today = 'light as it is today; owner decides';
  // What reads below 4.5:1 in light TODAY on these screens (light only).
  final fleetToday = <String, String>{
    for (final grey in const [
      'Company address',
      'Company name',
      'Eva Example',
      'Fleet code',
      'Offline · Active',
      'Offline · Awaiting review',
      'Org. no. 5560000000',
      'Organisation number',
      'Share it with your drivers',
      'VAT number',
      'VAT registered from',
      'Waiting for answer',
      'Your company',
      'Your fleet',
      '556677-8899',
      'Street, postcode, town',
      'MV-',
      'Owner’s e-mail',
      'Owner’s full name',
    ])
      grey: '4.19:1 (777C86 on white) $today',
    'Approved': '4.05:1 (2F8F55 on white) $today',
    'Ask to join':
        '1.73:1 (white on 8ECBFF), a button that cannot be used; $today',
    'Send to Movera':
        '1.73:1 (white on 8ECBFF), a button that cannot be used; $today',
  };
  final both = <String, String>{
    // The test's own button that opens the sheet, under the sheet.
    'open': 'behind the open sheet: not seen',
  };

  testWidgets('My fleet, the owner', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        MyFleetScreen(account: _Server().session(), share: (_) async {}),
      ),
      shot: 'g6b-my-fleet',
      size: const Size(393, 1100),
      lightToday: fleetToday,
      bothModes: both,
    );
  });

  testWidgets('My fleet, a member', (t) async {
    await readable(
      t,
      (t) async =>
          _Screen(MyFleetScreen(account: _Server(member: true).session())),
      shot: 'g6b-my-fleet-member',
      lightToday: fleetToday,
      bothModes: both,
    );
  });

  testWidgets('Company details, start a company, join a fleet', (t) async {
    await readable(
      t,
      (t) async =>
          _Screen(FleetSellerDetailsScreen(account: _Server().session())),
      shot: 'g6b-company-details',
      size: const Size(393, 1000),
      lightToday: fleetToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => _Screen(StartCompanyScreen(account: _Server().session())),
      shot: 'g6b-start-company',
      lightToday: fleetToday,
      bothModes: both,
    );
    await readable(
      t,
      (t) async => _Screen(JoinFleetScreen(account: _Server().session())),
      shot: 'g6b-join-fleet',
      lightToday: fleetToday,
      bothModes: both,
    );
  });

  test('bandSentenceOf: light is bandSentence exactly', () {
    expect(AuthPalette.light.bandSentence, bandSentence.color);
    expect(AuthPalette.dark.bandSentence, const Color(0xFFF1F2F7));
  });

  testWidgets('The make logo follows the mode; a given tint is kept', (
    t,
  ) async {
    for (final (mode, ink) in const [
      (ThemeMode.light, Color(0xFF1B1C20)),
      (ThemeMode.dark, Color(0xFFF1F2F7)),
    ]) {
      await t.pumpWidget(
        MaterialApp(
          theme: moveraLightTheme(),
          darkTheme: moveraDarkTheme(),
          themeMode: mode,
          home: const Scaffold(body: BrandLogo(make: 'Volvo')),
        ),
      );
      // The theme changes with an animation.
      await t.pump(const Duration(seconds: 1));
      final svg = t.widget<SvgPicture>(find.byType(SvgPicture));
      expect(svg.colorFilter, ColorFilter.mode(ink, BlendMode.srcIn));
      await t.pumpWidget(
        MaterialApp(
          theme: moveraLightTheme(),
          darkTheme: moveraDarkTheme(),
          themeMode: mode,
          home: const Scaffold(
            body: BrandLogo(make: 'Volvo', color: Color(0xFF058CFF)),
          ),
        ),
      );
      expect(
        t.widget<SvgPicture>(find.byType(SvgPicture)).colorFilter,
        const ColorFilter.mode(Color(0xFF058CFF), BlendMode.srcIn),
      );
    }
  });

  testWidgets('The car colour picker: a ring round each dot', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => ColorPickerDialog.show(context, (_) {}),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        settle: (t) async {
          await t.tap(find.text('open'), warnIfMissed: false);
          for (var i = 0; i < 4; i++) {
            await t.pump(const Duration(milliseconds: 300));
          }
        },
      ),
      shot: 'g6b-colour-picker',
      lightToday: fleetToday,
      bothModes: both,
    );
  });

  testWidgets('The yes/no sheet (log out)', (t) async {
    await readable(
      t,
      (t) async => _Screen(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => askInSheet(
                  context,
                  title: ptr.logOutQ,
                  body: ptr.profLogOutClears,
                  yes: tr.logOut,
                  no: tr.stay,
                  red: true,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        settle: (t) async {
          await t.tap(find.text('open'), warnIfMissed: false);
          for (var i = 0; i < 4; i++) {
            await t.pump(const Duration(milliseconds: 300));
          }
        },
      ),
      shot: 'g6b-yes-no-sheet',
      lightToday: fleetToday,
      bothModes: both,
    );
  });
}

class _Screen {
  const _Screen(this.page, {this.settle});

  final Widget page;
  final Future<void> Function(WidgetTester t)? settle;
}

Future<void> _shot(WidgetTester t, String? dir, String name) async {
  if (dir == null) return;
  final render = t.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await t.runAsync(() async {
    final image = await render.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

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
