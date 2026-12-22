// Job 33 (owner, 2026-12-22): the rider's Payments page loaded part by part,
// 6 seconds on a slow net. The same measure for the driver's Payouts
// (Wallet), Earnings (Earnings & history), Documents, My fleet and Account
// (Profile): every server answer takes 0.3 s or 1 s; the test counts the
// reads, how many run one after the other (rounds), when the page is whole
// (the last frame whose words or places still change) and how many words
// that were already on the screen move (a jump).
//
// No real name, phone number or address: only example data.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/my%20wallet/wallet.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/presentation/driver/ride%20history/ride_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _step = Duration(milliseconds: 50);

Map<String, dynamic> _money(int minor) => {
  'amountMinor': minor,
  'currency': 'SEK',
};

Map<String, dynamic> _profile({bool awaitsFleet = false}) => {
  'driverId': 'drv_1',
  'accountStatus': 'active',
  'onlineStatus': 'offline',
  'firstName': 'Eva',
  'lastName': 'Exempel',
  'accountType': 'driver',
  'country': 'SE',
  'zoneIds': ['Z001'],
  'categoryIds': [],
  'vehicleId': 'veh_1',
  if (!awaitsFleet)
    'fleet': {
      'fleetId': 'flt_1',
      'name': 'Nord Taxi',
      'role': 'owner',
      'status': 'approved',
    },
  'documents': [
    {'documentId': 'doc_photo', 'type': 'profile_photo', 'status': 'approved'},
  ],
  'requiredDocuments': ['driving_license'],
  'requiredFleetDocuments': [],
  'version': 3,
};

final _car = {
  'vehicleId': 'veh_1',
  'fleetId': 'flt_1',
  'make': 'Volvo',
  'model': 'XC60',
  'year': 2022,
  'color': 'Black',
  'plate': 'ABC123',
  'status': 'approved',
  'seats': 4,
};

Map<String, dynamic> _week(String start, String end, {bool paid = false}) => {
  'payoutId': 'PY-$start',
  'driverId': 'drv_1',
  'amount': _money(41500),
  'status': paid ? 'paid' : 'pending',
  'periodStart': '${start}T00:00:00Z',
  'periodEnd': '${end}T00:00:00Z',
  'createdAt': '${end}T01:00:00Z',
  'source': 'weekly',
  'tripCount': 9,
  'lines': [],
  'summary': {'driverGets': _money(56500), 'moveraGets': _money(15000)},
  'breakdown': {
    'rides': _money(51500),
    'tips': _money(5000),
    'ridesAndTips': _money(56500),
    'cashReceived': _money(0),
    'moveraGets': _money(15000),
  },
  'adjustments': [],
  'paidAt': ?(paid ? '${end}T07:00:00Z' : null),
};

Map<String, dynamic> _trip(String id, String endedAt) => {
  'tripId': id,
  'status': 'completed',
  'categoryId': 'standard',
  'pickup': {'lat': 59.33, 'lng': 18.06, 'address': 'Exempelgatan 1'},
  'dropoff': {'lat': 59.31, 'lng': 18.07, 'address': 'Provvägen 2'},
  'paymentMethod': 'card',
  'rider': {'firstName': 'Anna'},
  'createdAt': endedAt,
  'endedAt': endedAt,
  'distanceMeters': 6800,
  'earned': _money(21000),
};

/// The answer of every read the five pages make.
Object? _answer(http.Request r, {required bool awaitsFleet}) {
  final path = r.url.path;
  final now = DateTime.now().toUtc();
  if (path.endsWith('/driver/profile')) {
    return _profile(awaitsFleet: awaitsFleet);
  }
  if (path.endsWith('/driver/fleet/invitations')) return {'items': []};
  if (path.endsWith('/driver/fleet')) {
    return {
      'fleet': {
        'fleetId': 'flt_1',
        'name': 'Nord Taxi',
        'orgNumber': '5560000000',
        'country': 'SE',
        'cityId': 'x',
        'ownerName': 'Eva Exempel',
        'status': 'approved',
        'driverCount': 1,
        'vehicleCount': 1,
        'version': 1,
      },
      'drivers': [
        {
          'driverId': 'drv_1',
          'firstName': 'Eva',
          'lastName': 'Exempel',
          'role': 'owner',
          'accountStatus': 'active',
        },
      ],
      'vehicles': [_car],
    };
  }
  if (path.endsWith('/driver/vehicles')) {
    return {
      'items': [_car],
    };
  }
  if (path.endsWith('/driver/documents')) {
    return {
      'items': [
        {
          'documentId': 'doc_1',
          'ownerId': 'drv_1',
          'type': 'driving_license',
          'status': 'approved',
          'version': 1,
        },
      ],
    };
  }
  if (path.endsWith('/file')) return null; // the photo: bytes
  if (path.endsWith('/driver/earnings')) {
    return {
      'currency': 'SEK',
      'currencies': ['SEK'],
      'net': _money(56500),
      'gross': _money(71500),
      'trips': 9,
      'periods': [],
    };
  }
  if (path.endsWith('/driver/payouts')) {
    return {
      'items': [
        _week('2026-12-14', '2026-12-21'),
        _week('2026-12-07', '2026-12-14', paid: true),
      ],
      'nextCursor': null,
      'nextPayoutLocal': '2026-12-28T08:00',
    };
  }
  if (path.endsWith('/driver/payout-account')) {
    return {'status': 'active', 'heldBalance': _money(0), 'nextPayoutAt': null};
  }
  if (path.endsWith('/driver/trips')) {
    return {
      'items': [
        _trip('t1', now.subtract(const Duration(hours: 2)).toIso8601String()),
        _trip('t2', now.subtract(const Duration(hours: 5)).toIso8601String()),
      ],
      'nextCursor': null,
    };
  }
  return {'items': []};
}

class _Read {
  _Read(this.path, this.startMs);
  final String path;
  final int startMs;
  int? endMs;
}

/// One page, measured.
class _Measure {
  _Measure(this.page, this.answerMs);

  final String page;
  final int answerMs;
  final List<_Read> reads = [];
  int nowMs = 0;
  int wholeMs = 0;
  int jumps = 0;
  final List<String> moved = [];

  /// The reads that had to wait for another: the longest chain of reads
  /// each started after the one before it answered.
  int get rounds {
    var depth = <_Read, int>{};
    for (final r in reads) {
      var d = 1;
      for (final e in reads) {
        if (e.endMs != null && e.endMs! <= r.startMs && depth[e] != null) {
          d = d < depth[e]! + 1 ? depth[e]! + 1 : d;
        }
      }
      depth[r] = d;
    }
    return depth.values.fold(0, (a, b) => a > b ? a : b);
  }

  String get row {
    final paths = [
      for (final r in reads)
        '${r.path.replaceFirst('/api/v1', '')}@${r.startMs}',
    ].join(' ');
    return '| $page | ${answerMs / 1000} s | ${reads.length} | $rounds | '
        '${(wholeMs / 1000).toStringAsFixed(2)} s | $jumps | $paths |';
  }
}

http.Client _client(_Measure m, {bool awaitsFleet = false}) => MockClient((
  request,
) async {
  final read = _Read(request.url.path, m.nowMs);
  m.reads.add(read);
  await Future<void>.delayed(Duration(milliseconds: m.answerMs));
  read.endMs = m.nowMs;
  final body = _answer(request, awaitsFleet: awaitsFleet);
  if (body == null) {
    return http.Response.bytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC',
      ),
      200,
      headers: {'content-type': 'image/png'},
    );
  }
  return http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
});

class _NoGps implements DriverLocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The words on the screen and where they stand.
Map<String, double> _snapshot(WidgetTester t) {
  final seen = <String, int>{};
  final out = <String, double>{};
  for (final element in find.byType(RichText).evaluate()) {
    final box = element.renderObject;
    if (box is! RenderBox || !box.hasSize || !box.attached) continue;
    final text = (element.widget as RichText).text.toPlainText().trim();
    // An icon is a glyph of the private use area: not a word.
    if (text.isEmpty || text.runes.every((c) => c >= 0xE000 && c <= 0xF8FF)) {
      continue;
    }
    final top = box.localToGlobal(Offset.zero).dy;
    if (top > 844 || top + box.size.height < 0) continue;
    final n = seen[text] = (seen[text] ?? 0) + 1;
    out[n == 1 ? text : '$text#$n'] = top;
  }
  return out;
}

/// Pumps [total] in 50 ms steps, recording when the page last changed and
/// every word that moved after it was shown.
Future<void> _watch(WidgetTester t, _Measure m, {int totalMs = 8000}) async {
  var last = _snapshot(t);
  while (m.nowMs < totalMs) {
    await t.pump(_step);
    m.nowMs += _step.inMilliseconds;
    final now = _snapshot(t);
    var changed = now.length != last.length;
    for (final MapEntry(:key, :value) in now.entries) {
      final before = last[key];
      if (before == null) {
        changed = true;
      } else if ((before - value).abs() > 1) {
        // More than one point: a fade's sub-point drift is not seen.
        changed = true;
        m.jumps++;
        m.moved.add('$key ${before.round()}→${value.round()} @${m.nowMs}');
      }
    }
    if (!changed && last.keys.any((k) => !now.containsKey(k))) changed = true;
    if (changed) m.wholeMs = m.nowMs;
    last = now;
  }
}

DriverAccountSession _session(
  http.Client client, {
  bool known = true,
  bool awaitsFleet = false,
}) {
  final session = DriverAccountSession(
    repository: DriverAccountRepository(
      ApiClient(
        client: client,
        baseUri: Uri.parse('https://api.test.movera.se'),
        tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
      ),
    ),
  );
  if (known) {
    session.replace(DriverAccount.fromJson(_profile(awaitsFleet: awaitsFleet)));
  }
  return session;
}

LiveDriverServices _live(http.Client client) {
  final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
  final origin = Uri.parse('https://api.test.movera.se');
  return LiveDriverServices.instance = LiveDriverServices(
    client: client,
    origin: origin,
    tokens: tokens,
    api: ApiClient(client: client, baseUri: origin, tokens: tokens),
    location: _NoGps(),
  );
}

Future<void> _open(
  WidgetTester t,
  Widget page,
  DriverAccountSession account,
) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final controller = DriverSessionController();
  addTearDown(controller.dispose);
  await t.pumpWidget(
    DriverRuntimeScope(
      session: controller,
      homeBuilder: () => const SizedBox(),
      account: account,
      child: MaterialApp(
        home: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => page,
        ),
      ),
    ),
  );
}

/// Every page's measure, for the table.
final _table = <String>[];

void main() {
  late DriverRuntimeConfig previous;
  LiveDriverServices? live;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    previous = DriverRuntimeConfig.current;
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      authRequired: true,
    );
    Money.zoneCurrency = 'SEK';
    DriverAppTexts.language = 'en';
  });
  tearDown(() async {
    DriverRuntimeConfig.current = previous;
    DriverAppTexts.reset();
    LiveDriverServices.instance = null;
    Money.forgetZone();
    await live?.dispose();
    live = null;
  });
  tearDownAll(() {
    // ignore: avoid_print
    print(
      '| page | answer | reads | rounds | whole | jumps | reads @ start ms |\n'
      '|---|---|---|---|---|---|---|\n${_table.join('\n')}',
    );
  });

  Future<_Measure> measure(
    WidgetTester t,
    String name,
    int answerMs,
    Widget Function(DriverAccountSession account) page, {
    bool awaitsFleet = false,
    bool known = true,
  }) async {
    final m = _Measure(name, answerMs);
    final client = _client(m, awaitsFleet: awaitsFleet);
    live = _live(client);
    final account = _session(client, known: known, awaitsFleet: awaitsFleet);
    await _open(t, page(account), account);
    await _watch(t, m);
    _table.add(m.row);
    if (m.moved.isNotEmpty) {
      // ignore: avoid_print
      print('$name ${answerMs}ms moved: ${m.moved.take(8).join('; ')}');
    }
    // Close the page and let its timers end.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    return m;
  }

  /// The page is whole after ONE answer time (plus the frames of its own
  /// short animations), its reads run side by side, and no word that was
  /// already shown moves.
  void whole(_Measure m, {int rounds = 1}) {
    expect(m.rounds, rounds, reason: m.row);
    expect(
      m.wholeMs,
      lessThanOrEqualTo(rounds * m.answerMs + 400),
      reason: m.row,
    );
    expect(m.moved, isEmpty, reason: m.row);
  }

  for (final answer in [300, 1000]) {
    group('answer ${answer / 1000} s', () {
      testWidgets('Payouts (Wallet)', (t) async {
        whole(await measure(t, 'Payouts', answer, (_) => const WalletScreen()));
      });
      testWidgets('Earnings (Earnings & history)', (t) async {
        whole(
          await measure(
            t,
            'Earnings',
            answer,
            (_) => const DriverRideHistory(),
          ),
        );
      });
      testWidgets('Documents', (t) async {
        whole(
          await measure(
            t,
            'Documents',
            answer,
            (a) => LiveDocumentsScreen(account: a),
          ),
        );
      });
      testWidgets('My fleet', (t) async {
        whole(
          await measure(
            t,
            'My fleet',
            answer,
            (a) => MyFleetScreen(account: a),
          ),
        );
      });
      testWidgets('My fleet (waits for a fleet)', (t) async {
        whole(
          await measure(
            t,
            'My fleet (no fleet)',
            answer,
            (a) => MyFleetScreen(account: a),
            awaitsFleet: true,
          ),
        );
      });
      testWidgets('Account (Profile)', (t) async {
        whole(
          await measure(t, 'Account', answer, (_) => const DriverProfile()),
        );
      });
      testWidgets('Account (Profile), profile not read yet: measured only; '
          'the photo needs the profile first', (t) async {
        final m = await measure(
          t,
          'Account (cold)',
          answer,
          (_) => const DriverProfile(),
          known: false,
        );
        expect(m.rounds, 2, reason: m.row);
      });
    });
  }
}
