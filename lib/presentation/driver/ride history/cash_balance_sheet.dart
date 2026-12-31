import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/core/earnings/cash_balance.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/live/live_driver_services.dart';

/// R8-4: "Other earnings" details. Each cash trip with its fare, the cash
/// collected and its +/− balance, then the total the driver owes Movera
/// (−) or is owed (+).
Future<void> showCashBalanceSheet(
  BuildContext context,
  List<TripHistoryRecord> trips,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: moveraSheetBarrier,
    elevation: 0,
    builder: (_) => CashBalanceSheet(trips: trips),
  );
}

class CashBalanceSheet extends StatelessWidget {
  const CashBalanceSheet({super.key, required this.trips, this.live});

  /// Against a live server (default: [LiveDriverServices.active]) the
  /// total is "—": no sum is worked out on the phone (price audit
  /// 2026-11-14 gap 13); each trip shows the server's own balance.
  final bool? live;

  /// Completed cash trips; others are left out.
  final List<TripHistoryRecord> trips;

  /// Owed red, due green, zero ink (MoveraTokens cashOwe / cashDue /
  /// detailInk: the same meaning in both modes, 4.5:1 in dark).
  static Color colorFor(BuildContext context, int minorUnits) {
    final k = MoveraTokens.of(context);
    return minorUnits < 0
        ? k.cashOwe
        : minorUnits > 0
        ? k.cashDue
        : k.detailInk;
  }

  // The new design (wall3 14): the shared sheet, the words under the
  // title, a band of the cash trips, the total and the payout line. Same
  // words, sums, signs, colours and keys.
  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final trip in trips)
        if (trip.cashBalance case final balance?) (trip, balance),
    ];
    final totals = CashBalance.totals(rows.map((row) => row.$2));
    final total = totals.first;
    final isLive = live ?? LiveDriverServices.active;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: MoveraSheet(
        key: const ValueKey<String>('cash-balance-sheet'),
        title: tr.otherEarnings,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MoveraInset(
              child: KeepWordsText(
                tr.cashTripsYourFareMinusCash,
                style: MoveraPageText.second.copyWith(
                  color: MoveraTokens.of(context).textSecond,
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: MoveraNotice(tr.noCashTripsInThisPeriod, center: true),
              )
            else
              MoveraBand(
                separator: MoveraSeparator.text,
                children: [
                  for (final row in rows) _tripRow(context, row.$1, row.$2),
                ],
              ),
            MoveraBand(
              children: [
                MoveraValueRow(
                  valueKey: const ValueKey<String>('cash-balance-total'),
                  label: isLive
                      ? tr.totalBalance
                      : total.minorUnits < 0
                      ? tr.totalYouOweMovera
                      : total.minorUnits > 0
                      ? tr.totalMoveraOwesYou
                      : tr.totalBalance,
                  value: isLive ? '—' : CashBalance.signedAll(totals),
                  valueColor: isLive
                      ? MoveraTokens.of(context).detailInk
                      : colorFor(context, total.minorUnits),
                ),
              ],
            ),
            const SizedBox(height: 10),
            MoveraInset(
              child: KeepWordsText(
                tr.settledInYourNextPayout2,
                textAlign: TextAlign.center,
                style: MoveraPageText.second.copyWith(
                  color: MoveraTokens.of(context).textSecond,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tripRow(
    BuildContext context,
    TripHistoryRecord trip,
    CashBalance balance,
  ) => MoveraRow(
    key: ValueKey<String>('cash-balance-trip-${trip.tripId}'),
    icon: MoveraIcon.banknote,
    title: '${trip.pickup} → ${trip.dropoff}',
    subtitle: switch (balance.serviceFee) {
      // driver-u19: Movera's fee is part of the balance.
      final fee? => tr.cashFareFeeLine(
        balance.fare.formatted,
        fee.formatted,
        balance.cashCollected.formatted,
      ),
      null => tr.fareFareFormattedCashCashCollected(
        balance.fare.formatted,
        balance.cashCollected.formatted,
      ),
    },
    trailing: Text(
      balance.signedLabel,
      style: MoveraPageText.style(
        15.6,
        weight: FontWeight.w600,
        color: colorFor(context, balance.balance.minorUnits),
      ),
    ),
    chevron: false,
  );
}
