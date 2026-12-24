// "Report a dirty car" on Trip details shows only when the server says the
// zone has it (canAsk) or a claim is there; never on a ride that is not
// completed, never when the read fails. Everything stays OFF by default.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/cleaning%20fee/cleaning_fee_link.dart';
import 'package:movera/presentation/driver/cleaning%20fee/cleaning_fee_page.dart';

class _Counting extends FakeCleaningClaimService {
  _Counting({super.canAsk, super.claim, this.fails = false});

  final bool fails;
  int reads = 0;

  @override
  Future<CleaningClaimStart> start(String tripId) {
    reads++;
    if (fails) throw StateError('no network');
    return super.start(tripId);
  }
}

void main() {
  final link = find.text('Report a dirty car');

  Future<void> pump(
    WidgetTester t,
    CleaningClaimService service, {
    bool completed = true,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: CleaningFeeLink(
            tripId: 'trp_1',
            completed: completed,
            rideEndedAt: DateTime(2026, 12, 23, 13, 52),
            riderFirstName: 'Anna',
            service: service,
            now: () => DateTime(2026, 12, 23, 14, 20),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('the zone has it: the link shows and opens the page', (t) async {
    await pump(t, _Counting());
    expect(link, findsOneWidget);
    await t.tap(link);
    await t.pumpAndSettle();
    expect(find.byType(CleaningFeePage), findsOneWidget);
    expect(find.text('Dirty car?'), findsOneWidget);
  });

  testWidgets('the zone is off (the default): no link', (t) async {
    final service = _Counting(canAsk: false);
    await pump(t, service);
    expect(service.reads, 1);
    expect(link, findsNothing);
  });

  testWidgets('a claim already there: the link shows (to see where it '
      'stands), also when no new claim can be made', (t) async {
    await pump(
      t,
      _Counting(
        canAsk: false,
        claim: CleaningClaim(
          id: 'cln_1',
          state: CleaningClaimState.approved,
          amountAsked: Money.units(600, currency: 'SEK'),
        ),
      ),
    );
    expect(link, findsOneWidget);
  });

  testWidgets('a ride that is not completed: nothing is read, no link', (
    t,
  ) async {
    final service = _Counting();
    await pump(t, service, completed: false);
    expect(service.reads, 0);
    expect(link, findsNothing);
  });

  testWidgets('the read fails: no link', (t) async {
    await pump(t, _Counting(fails: true));
    expect(link, findsNothing);
  });
}
