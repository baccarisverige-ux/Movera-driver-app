// Ride preferences, live: a driver whose categories are all unknown to this
// app sees every row, as while they are not known yet; never an empty page.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:movera/presentation/driver/preferences/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester t, List<String> ids) async {
    await t.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final account = DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: MockClient((_) async => http.Response('{}', 503)),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      ),
    );
    addTearDown(account.dispose);
    account.replace(
      DriverAccount.fromJson({
        'driverId': 'drv_1',
        'accountStatus': 'active',
        'onlineStatus': 'offline',
        'firstName': 'Ali',
        'categoryIds': ids,
        'version': 1,
      }),
    );
    final session = DriverSessionController();
    addTearDown(session.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: DriverRuntimeScope(
          session: session,
          homeBuilder: () => const SizedBox(),
          account: account,
          child: const Preferences(),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Finder rows() => find.byWidgetPredicate(
    (w) => const {
      'Movera',
      'Comfort',
      'Premium',
      'Priority',
      'Movera XL',
      'Electric',
      'Movera Pet',
      'Booster Seat',
    }.contains(w is Text ? w.data : null),
  );

  // The rows a driver may see at all (the demo car has no XL or Electric).
  final all = DriverCategoryAccess.all
      .where(DriverCategoryAccess.current.allows)
      .length;

  testWidgets('none of his ids is known: every row, counted', (t) async {
    await open(t, ['new_kind', 'other_kind']);
    expect(rows(), findsNWidgets(all));
    expect(find.text(tr.prefActiveOfTotal(all, all)), findsOneWidget);
  });

  testWidgets('some known, some not: the known ones', (t) async {
    await open(t, ['economy', 'new_kind', 'pet']);
    expect(rows(), findsNWidgets(2));
    expect(find.text(tr.prefActiveOfTotal(2, 2)), findsOneWidget);
  });

  testWidgets('no ids: every row, as today', (t) async {
    await open(t, []);
    expect(rows(), findsNWidgets(all));
  });
}
