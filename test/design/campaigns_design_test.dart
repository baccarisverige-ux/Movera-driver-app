import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/live/live_bonuses.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/promotions/live_campaigns.dart';

import 'rides_b_harness.dart';

/// Campaigns in the new design (approved picture wcam7): the server's
/// campaigns, sections Active and Upcoming, New, Earned; opening still
/// tells the server which new ones were seen.
class _Bonuses implements LiveBonuses {
  _Bonuses(this.items);

  final List<DriverBonus> items;
  final seen = <List<String>>[];

  @override
  Future<List<DriverBonus>> list() async => items;

  @override
  Future<void> opened(Iterable<String> bonusIds) async =>
      seen.add(bonusIds.toList());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DriverBonus _bonus(
  String id,
  String name, {
  BonusMeasure measure = BonusMeasure.trips,
  BonusState state = BonusState.active,
  required String end,
  String start = '2026-12-20',
  required int kr,
  required int done,
  required int target,
  bool earned = false,
  bool isNew = false,
}) => DriverBonus(
  bonusId: id,
  names: {'en': name},
  measure: measure,
  state: state,
  startDate: DateTime.parse(start),
  endDate: DateTime.parse(end),
  amount: Money(minorUnits: kr * 100, currency: 'SEK'),
  done: done,
  target: target,
  earned: earned,
  isNew: isNew,
);

List<DriverBonus> _picture() => [
  _bonus(
    'a',
    'Weekday peak',
    end: '2026-12-31',
    kr: 80,
    done: 5,
    target: 8,
    isNew: true,
  ),
  _bonus('b', 'Evenings', end: '2026-12-28', kr: 120, done: 4, target: 10),
  _bonus(
    'c',
    'Evening hours',
    measure: BonusMeasure.onlineHours,
    end: '2026-12-24',
    kr: 60,
    done: 180,
    target: 180,
    earned: true,
  ),
  _bonus(
    'd',
    'Weekend rides',
    state: BonusState.scheduled,
    start: '2027-01-02',
    end: '2027-01-31',
    kr: 150,
    done: 0,
    target: 15,
  ),
];

void main() {
  setUpAll(loadDesignFonts);

  testWidgets('the picture (393 x 852, en)', (t) async {
    final bonuses = _Bonuses(_picture());
    final key = await pumpDesignPage(t, LiveCampaigns(bonuses: bonuses));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Campaigns'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.textContaining('for 8 trips'), findsOneWidget);
    expect(find.textContaining('for 3 h online'), findsOneWidget);
    expect(find.text('5 of 8 trips'), findsOneWidget);
    expect(find.text('Earned – added to your next payout'), findsOneWidget);
    expect(find.text('Starts 2 Jan'), findsOneWidget);
    expect(find.text('Ends 31 Dec'), findsOneWidget);
    // The same handler as before: the new one is reported as seen, once.
    expect(bonuses.seen, [
      ['a'],
    ]);
    await designShot(t, key, 'wcam7-built');
  });

  testWidgets('a paused campaign stays under Active and says Paused', (
    t,
  ) async {
    await pumpDesignPage(
      t,
      LiveCampaigns(
        bonuses: _Bonuses([
          _bonus(
            'p',
            'Nights',
            state: BonusState.paused,
            end: '2026-12-30',
            kr: 50,
            done: 1,
            target: 4,
          ),
        ]),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Upcoming'), findsNothing);
  });
}
