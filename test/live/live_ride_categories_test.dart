// The live app used the demo car's categories (V-418: no XL, no Electric)
// and hid every XL and Electric offer and booked ride. On live the server
// chooses by the driver's real car (movera-server dispatch/tools.ts,
// reservations/service.ts); the phone hides only what the driver switched
// off himself.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/core/scheduled/smart_gap.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/settings/server_settings_sync.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<Object?> saved;
  late Map<String, Object?> preferences;
  var open = <Map<String, Object?>>[];

  var profile = <String, Object?>{};
  late ApiClient api;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final before = SmartGap.liveBackend;
    SmartGap.liveBackend = () => true;
    DriverCategoryChoice.reset();
    ScheduledRideStore.reset();
    ScheduledRideStore.clearRides();
    saved = [];
    open = [];
    preferences = {'categoriesOff': <String>[], 'updatedAt': null};
    api = ApiClient(
      client: MockClient((request) async {
        http.Response json(Object body) => http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
        );
        if (request.url.path.endsWith('/driver/reservations')) {
          return json({
            'items': request.url.queryParameters['scope'] == 'open' ? open : [],
            'nextCursor': null,
          });
        }
        if (request.url.path.endsWith('/driver/profile')) {
          return json(profile);
        }
        if (request.method == 'PUT') {
          final off = (jsonDecode(request.body) as Map)['categoriesOff'];
          saved.add(off);
          preferences = {
            'categoriesOff': off,
            'updatedAt': '2026-12-25T12:00:00Z',
          };
        }
        return json(preferences);
      }),
      baseUri: Uri.parse('https://api.example.test'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    );
    SettingsRepository.remote = ServerSettingsSync(api: api);
    addTearDown(() {
      SmartGap.liveBackend = before;
      SettingsRepository.remote = null;
      DriverCategoryChoice.reset();
      ScheduledRideStore.reset();
    });
  });

  test('every category the server can send is taken: its ids, the old ones, '
      'the short name and one the admin adds', () {
    for (final id in [
      ...CategoryCatalog.seed,
      ...CategoryCatalog.aliases.keys,
      'XL',
      'van_8',
    ]) {
      expect(
        DriverCategoryChoice.takes(CategoryCatalog.labelOf(id)),
        isTrue,
        reason: id,
      );
    }
    for (final name in ['XL', 'Movera XL', 'Electric']) {
      expect(DriverCategoryChoice.takes(name), isTrue, reason: name);
    }
  });

  test('switched off by the driver, also XL: hidden, by its long and its '
      'short name', () async {
    preferences = {
      'categoriesOff': ['xl'],
      'updatedAt': '2026-12-25T11:00:00Z',
    };
    await DriverCategoryChoice.restore();
    expect(DriverCategoryChoice.takes('Movera XL'), isFalse);
    expect(DriverCategoryChoice.takes('XL'), isFalse);
    expect(DriverCategoryChoice.takes('Electric'), isTrue);
  });

  test('XL and Electric booked rides are in the list', () async {
    open = [
      for (final id in ['xl', 'electric', 'economy'])
        {
          'tripId': 'trp_$id',
          'version': 1,
          'scheduledAt': DateTime.now()
              .toUtc()
              .add(const Duration(hours: 3))
              .toIso8601String(),
          'categoryId': id,
          'rideType': 'normal',
          'pickup': {'address': 'Storgatan', 'lat': 59.33, 'lng': 18.06},
          'dropoff': {'address': 'Solna', 'lat': 59.36, 'lng': 18.0},
          'stops': 0,
          'distanceMeters': 9400,
          'durationSeconds': 1140,
          'earnings': {'amountMinor': 9506, 'currency': 'SEK'},
          'status': 'requested',
          'mustBeOnlineAt': DateTime.now().toUtc().toIso8601String(),
          'canStartAt': DateTime.now().toUtc().toIso8601String(),
        },
    ];
    await ScheduledRideStore.syncFromServer(LiveReservations(api: api));
    for (final id in ['xl', 'electric', 'economy']) {
      expect(ScheduledRideStore.isOpen('trp_$id'), isTrue, reason: id);
    }
  });

  group('Ride preferences', () {
    Future<void> open(
      WidgetTester tester, {
      DriverAccountSession? account,
    }) async {
      await tester.binding.setSurfaceSize(const Size(393, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        DriverRuntimeScope(
          session: DriverSessionController(),
          homeBuilder: () => const SizedBox(),
          account: account,
          child: const MaterialApp(home: Preferences()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String name) async {
      await tester.tap(find.text(name));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    testWidgets('a choice saved while XL and Electric were hidden: both are '
        'on, and never sent as switched off by him', (tester) async {
      // What the old app stored: only what he could see and touch.
      final old = List<bool>.filled(8, true)..[1] = false;
      SettingsRepository.remote = null;
      await SettingsRepository().save('categories', {'selected': old});
      SettingsRepository.remote = ServerSettingsSync(api: api);
      await open(tester);
      // The phone's own choice goes up once.
      expect(saved, [
        ['comfort'],
      ]);
      expect(find.text('Movera XL'), findsOneWidget);
      expect(find.text('Electric'), findsOneWidget);
      expect(DriverCategoryChoice.off.value, {'Comfort'});
      await tap(tester, 'Premium');
      expect(saved.last, ['comfort', 'premium']);
      await tap(tester, 'Movera XL');
      expect(saved.last, ['comfort', 'premium', 'xl']);
      await tap(tester, 'Movera XL');
      expect(saved.last, ['comfort', 'premium']);
      expect(DriverCategoryChoice.takes('XL'), isTrue);
    });

    testWidgets('only the categories of his own car, as his profile has them; '
        'an "off" he cannot see here is kept', (tester) async {
      profile = {
        'driverId': 'd1',
        'accountStatus': 'active',
        'firstName': 'Ida',
        'version': 1,
        'categoryIds': ['economy', 'xl', 'electric'],
      };
      preferences = {
        'categoriesOff': ['pet'],
        'updatedAt': '2026-12-25T11:00:00Z',
      };
      final account = DriverAccountSession(
        repository: DriverAccountRepository(api),
      );
      await account.refresh();
      await open(tester, account: account);
      for (final (name, there) in [
        ('Movera', true),
        ('Movera XL', true),
        ('Electric', true),
        ('Premium', false),
        ('Movera Pet', false),
      ]) {
        expect(
          find.text(name),
          there ? findsOneWidget : findsNothing,
          reason: name,
        );
      }
      await tap(tester, 'Electric');
      expect((saved.last! as List).toSet(), {'electric', 'pet'});
    });
  });
}
