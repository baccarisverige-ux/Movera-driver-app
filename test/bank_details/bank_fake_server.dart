import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/contracts/driver_config_parts.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';

/// A fake server for the driver's bank page (contract `driverBankDetails`).
/// The names and numbers are made up.
class BankServer {
  /// What `GET /driver/bank-details` answers.
  Map<String, Object?> bank = {'state': 'none', 'status': 'none'};

  /// What it answers after a good save.
  Map<String, Object?> afterSave = {
    'state': 'in_review',
    'status': 'saved',
    'kind': 'iban',
    'country': 'SE',
    'last4': '7466',
    'bankName': 'SEB',
  };

  /// The weeks of `GET /driver/payouts`, newest first, and its page size.
  List<Map<String, Object?>> weeks = [];
  int pageSize = 50;
  String? nextPayoutLocal;

  final List<http.Request> puts = [];
  final List<String> asked = [];

  /// `GET /driver/profile`: who he is on the server now (null: 503).
  Map<String, Object?>? profile;

  /// The next save is refused with this status, code and reason.
  (int, String, String)? refuse;

  /// The refusal's `details`.
  List<String> details = const [];

  /// The next save's answer is lost on its way (the server has stored it).
  bool lose = false;

  /// Every answer takes this long.
  Duration? slow;

  /// These reads fail with 503.
  final Set<String> broken = {};

  static Map<String, Object?> money(int minor) => {
    'amountMinor': minor,
    'currency': 'SEK',
  };

  /// A week that starts on Monday [start] ("2026-12-14"); [paid]: the day;
  /// [payee]: whose money it is, `driver` or `company` (null: older server).
  static Map<String, Object?> week(
    String start,
    int minor, {
    String? paid,
    String? due,
    String? payee,
  }) {
    final from = DateTime.parse('${start}T00:00:00');
    return {
      'payoutId': 'po_${start}_$payee',
      if (payee != null)
        'payee': {
          'kind': payee,
          if (payee == 'company') 'fleetId': 'f_old',
          'name': 'Test',
        },
      'status': paid == null ? 'pending' : 'paid',
      'amount': money(minor),
      'periodStart': from.toUtc().toIso8601String(),
      'periodEnd': DateTime(
        from.year,
        from.month,
        from.day + 7,
      ).toUtc().toIso8601String(),
      'tripCount': 3,
      if (paid != null)
        'paidAt': DateTime.parse('${paid}T09:00:00').toUtc().toIso8601String(),
      if (due != null) 'payoutDueLocal': '${due}T08:00',
    };
  }

  static http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response> answer(http.Request r) async {
    asked.add('${r.method} ${r.url.path}');
    final path = r.url.path;
    if (slow case final wait?) await Future<void>.delayed(wait);
    if (r.method == 'GET' && broken.any(path.endsWith)) {
      return _json({'code': 'unavailable', 'message': 'no'}, 503);
    }
    if (path.endsWith('/driver/profile')) {
      return switch (profile) {
        final profile? => _json(profile),
        null => _json({'code': 'unavailable', 'message': 'no'}, 503),
      };
    }
    if (path.endsWith('/driver/bank-details')) {
      if (r.method == 'GET') return _json(bank);
      puts.add(r);
      if (refuse case (final status, final code, final reason)) {
        return _json({
          'code': code,
          'reason': reason,
          'message': 'server words',
          'requestId': 'r1',
          'retryable': false,
          if (details.isNotEmpty) 'details': details,
        }, status);
      }
      bank = {'waitingPayouts': ?bank['waitingPayouts'], ...afterSave};
      if (lose) {
        lose = false;
        throw http.ClientException('lost');
      }
      return _json(bank);
    }
    if (path.endsWith('/driver/payout-account')) {
      return _json({
        'status': 'none',
        'heldBalance': money(0),
        'nextPayoutAt': null,
      });
    }
    if (path.endsWith('/driver/earnings')) {
      return _json({
        'currency': 'SEK',
        'currencies': ['SEK'],
        'periods': <Object>[],
      });
    }
    if (path.endsWith('/driver/payouts')) {
      final from = int.parse(r.url.queryParameters['cursor'] ?? '0');
      final to = (from + pageSize).clamp(0, weeks.length);
      return _json({
        'items': weeks.sublist(from, to),
        'nextCursor': to < weeks.length ? '$to' : null,
        'nextPayoutLocal': ?nextPayoutLocal,
      });
    }
    return _json({'items': <Object>[], 'nextCursor': null});
  }
}

/// A profile: alone (null), a company's driver ("member") or its owner.
Map<String, Object?> driverProfile(String? role) => {
  'driverId': 'drv_1',
  'version': 1,
  'accountType': role == 'owner' ? 'fleet' : 'driver',
  'payoutTo': role == 'member' ? 'fleet' : 'self',
  if (role != null)
    'fleet': {'fleetId': 'f_$role', 'name': 'Test Company', 'role': role},
};

/// The app goes to the back and comes to the front again.
Future<void> backToFront(WidgetTester t) async {
  for (final state in const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    t.binding.handleAppLifecycleStateChanged(state);
  }
  await t.pumpAndSettle();
}

class _NoGps implements DriverLocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Puts the zone's `bankDetails` in use, as a published config does.
void bankZone(Object? bankDetails) =>
    DriverConfigParts.fromJson({'bankDetails': ?bankDetails}, 'SEK').apply();

const typedZone = {'mode': 'typed'};

/// Opens [page] on a live build whose server is [server]. [profile]: the
/// driver's profile on the phone; null: none.
Future<void> openBank(
  WidgetTester t,
  BankServer server,
  Widget page, {
  Map<String, Object?>? profile,
  Size size = const Size(430, 1200),
  ThemeData? theme,
  Widget Function(Widget app)? around,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  server.profile ??= profile;
  final client = MockClient(server.answer);
  final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
  final origin = Uri.parse('https://api.test.movera.se');
  final live = LiveDriverServices(
    client: client,
    origin: origin,
    tokens: tokens,
    api: ApiClient(client: client, baseUri: origin, tokens: tokens),
    location: _NoGps(),
  );
  LiveDriverServices.instance = live;
  addTearDown(() async {
    LiveDriverServices.instance = null;
    await live.dispose();
  });
  Widget app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: page,
  );
  if (around != null) app = around(app);
  if (profile == null) {
    await t.pumpWidget(app);
  } else {
    final session = DriverSessionController();
    addTearDown(session.dispose);
    await t.pumpWidget(
      DriverRuntimeScope(
        session: session,
        homeBuilder: () => const SizedBox(),
        account: DriverAccountSession(
          repository: DriverAccountRepository(
            ApiClient(client: client, baseUri: origin, tokens: tokens),
          ),
        )..replace(DriverAccount.fromJson(profile)),
        child: app,
      ),
    );
  }
  await t.pumpAndSettle();
}

/// Every text on the screen.
List<String> shownTexts(WidgetTester t) => [
  for (final text in t.widgetList<Text>(find.byType(Text)))
    text.data ?? text.textSpan?.toPlainText() ?? '',
];
