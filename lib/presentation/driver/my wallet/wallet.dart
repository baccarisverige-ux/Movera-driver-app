import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/bank_details.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20bank/payout_bank_hold_line.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:movera/presentation/driver/my%20wallet/recent_payouts.dart';
import 'package:movera/presentation/driver/my%20wallet/year_statement.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';

/// Wallet in the new design (P4, SPEC-BUILD 2026-12-24, approved picture
/// wwal7): this week's earnings in a white card with "See more payouts",
/// the car, the next payout; what he owes Movera; cash, the latest weeks
/// and the payout account; the year statement. Same reads, words, keys and
/// handlers as before; every amount is the server's.
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  /// The weeks the wallet lists; "See more payouts" lists them all.
  static const shownWeeks = 2;

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.wallet,
      onBack: () => popOwned(context),
      children: LiveDriverServices.active
          ? const [_LiveWallet()]
          : [
              // The preview: nothing is counted without the server.
              WalletHero(
                card: [
                  // The old pill's words: nothing here is the server's.
                  WalletHero.note(tr.previewOnly),
                  const SizedBox(height: 4),
                  WalletHero.amount('0,00 kr'),
                  WalletHero.note(tr.noPayoutBalanceUntilPaymentService),
                ],
                next: walletNextLine(null),
              ),
              MoveraNotice(tr.noPayoutsYetLocalPreviewCannot),
              MoveraBand(
                children: [walletBankRow(tr.noPayoutAccountConnected)],
              ),
            ],
    );
  }
}

/// The payout account row (opens My bank); [state] is what is true of his
/// bank, null: no second line.
Widget walletBankRow(String? state) => Builder(
  builder: (context) => MoveraRow(
    title: tr.payoutAccount,
    icon: MoveraIcon.card,
    subtitleWidget: state == null
        ? null
        : KeepWordsText(
            state,
            textKey: const ValueKey<String>('wallet-bank-state'),
            style: MoveraPageText.second.copyWith(
              color: MoveraTokens.of(context).textSecond,
            ),
          ),
    onTap: () => pushSingle(
      context,
      MaterialPageRoute<void>(builder: (_) => const MyBank()),
    ),
  ),
);

/// "Next payout: Mon 28 Dec 08:00" under the car (job A5, contract v0.18.94
/// `nextPayoutLocal`, the payout zone's wall clock); null: "No automatic
/// payout" and why.
Widget walletNextLine(DateTime? next) =>
    Builder(builder: (context) => _walletNextLine(context, next));

Widget _walletNextLine(BuildContext context, DateTime? next) {
  final c = MoveraTokens.of(context);
  final style = MoveraPageText.style(15, color: c.notice, line: 20.2);
  if (next == null) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        KeepWordsText(
          tr.noAutomaticPayout,
          textAlign: TextAlign.center,
          style: style,
        ),
        KeepWordsText(
          tr.payoutDateIsNotAvailable,
          textAlign: TextAlign.center,
          style: MoveraPageText.second.copyWith(color: c.textSecond),
        ),
      ],
    );
  }
  return KeepWordsText(
    tr.walletNextPayout(
      '${DriverDates.weekdayDayMonth(next)} ${DriverDates.time(next)}',
    ),
    textKey: const ValueKey<String>('wallet-next-payout'),
    textAlign: TextAlign.center,
    style: style,
  );
}

/// The top of the wallet (wwal7): a white card with a point under it, the
/// car, and the next-payout line. Sizes: the picture's px / 3.069.
class WalletHero extends StatelessWidget {
  const WalletHero({super.key, required this.card, required this.next});

  final List<Widget> card;
  final Widget next;

  /// T17: card to the next payout line (APPROVED-driver-wallet-no-car).
  static const double gapUnderCard = 13;

  static Widget amount(String text, {Key? key}) => Builder(
    builder: (context) => Text(
      text,
      key: key,
      textAlign: TextAlign.center,
      style: MoveraPageText.style(
        19.55,
        weight: FontWeight.w700,
        line: 24.1,
        spacing: -.46,
        color: MoveraTokens.of(context).text,
      ),
    ),
  );

  static Widget note(String text) => Builder(
    builder: (context) => KeepWordsText(
      text,
      textAlign: TextAlign.center,
      style: MoveraPageText.style(
        13.7,
        line: 18.2,
        color: MoveraTokens.of(context).text,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isLargeText(context) ? double.infinity : 224.2,
              ),
              // T17 (owner approved, APPROVED-driver-wallet-no-car.png): no
              // car under the card, so no point that shows to it either.
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16.3, 12.4, 16.3, 18.9),
                decoration: BoxDecoration(
                  color: MoveraTokens.of(context).surfaceRaised,
                  borderRadius: BorderRadius.circular(9.1),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: card,
                ),
              ),
            ),
          ),
        ),
        // T17: the car is gone; the next payout moves up under the card.
        const SizedBox(height: WalletHero.gapUnderCard),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: next,
        ),
      ],
    );
  }
}

/// Owner 2026-11-10: the currency the wallet opens on, the driver's zone
/// currency (`DriverAppConfig.currency`); null (the server's default)
/// until a zone config is known.
@visibleForTesting
String? walletOpeningCurrency() => Money.zoneKnown ? Money.zoneCurrency : null;

/// The wallet's currency tabs: the zone currency first, then every other
/// currency the driver has a balance in, and the shown one never missing.
@visibleForTesting
List<String> walletCurrencyTabs(EarningsWeek report) {
  final zone = walletOpeningCurrency();
  final tabs = <String>[?zone, ?report.currency, ...report.currencies];
  final seen = <String>{};
  return [
    for (final c in tabs)
      if (seen.add(c)) c,
  ];
}

/// The live wallet: this week's earnings (`GET /driver/earnings`, audit
/// 2026-11-01), the payouts and the next payout (`GET /driver/payouts`, job
/// A5: one read), the payout account (one read for the bank pause and the
/// bank row).
class _LiveWallet extends StatefulWidget {
  const _LiveWallet();

  @override
  State<_LiveWallet> createState() => _LiveWalletState();
}

class _LiveWalletState extends State<_LiveWallet> {
  final _earnings = LiveDriverServices.instance!.earnings;

  /// Owner 2026-11-10: the wallet opens on the driver's own zone currency
  /// (Tunis → DT, Paris → €, Stockholm → kr), not the server's default.
  late Future<EarningsWeek> _week = _loadWeek(walletOpeningCurrency());
  bool _picked = false;
  late Future<DriverPayoutPage> _payouts = _earnings.payoutPage();
  late final Future<DriverPayoutAccount> _account = _earnings.payoutAccount();

  /// Contract driverBankDetails: he types his bank in the app here.
  final bool _typed = BankDetailsMode.current == BankDetailsMode.typed;

  /// What [LiveEarnings.lastBankDetails] shows; nothing while it runs and
  /// when it failed.
  Future<void> _readTypedBank() async {
    _earnings.lastBankDetails.value = null;
    try {
      await _earnings.bankDetails();
    } catch (_) {
      _earnings.lastBankDetails.value = null;
    }
  }

  Future<EarningsWeek> _loadWeek(String? currency) =>
      _earnings.week(currency: currency);

  @override
  void initState() {
    super.initState();
    Money.zoneCurrencyChanges.addListener(_zoneArrived);
    if (_typed) unawaited(_readTypedBank());
  }

  @override
  void dispose() {
    Money.zoneCurrencyChanges.removeListener(_zoneArrived);
    super.dispose();
  }

  /// The zone config landed after the wallet opened: reopen on its tab
  /// unless the driver already picked one.
  void _zoneArrived() {
    if (_picked || !mounted) return;
    setState(() => _week = _loadWeek(walletOpeningCurrency()));
  }

  /// v0.18.14: another currency of the report (kr / €), asked again.
  void _pick(String currency) => setState(() {
    _picked = true;
    _week = _loadWeek(currency);
  });

  /// In a fleet that is not his own: his money goes to the fleet.
  static bool _drivesForFleet(BuildContext context) {
    final me = DriverRuntimeScope.maybeOf(context)?.account?.account;
    final fleet = me?.fleet;
    return me != null && fleet != null && !fleet.isOwner && !me.isFleetAccount;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EarningsWeek>(
      future: _week,
      builder: (context, week) => FutureBuilder<DriverPayoutPage>(
        future: _payouts,
        builder: (context, payouts) => FutureBuilder<DriverPayoutAccount>(
          future: _account,
          builder: (context, account) => _page(week, payouts, account),
        ),
      ),
    );
  }

  Widget _page(
    AsyncSnapshot<EarningsWeek> week,
    AsyncSnapshot<DriverPayoutPage> payouts,
    AsyncSnapshot<DriverPayoutAccount> account,
  ) {
    final settled =
        _settled(week, payouts) &&
        account.connectionState == ConnectionState.done;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hero(week, payouts),
        ..._balance(week),
        const SizedBox(height: 33.9),
        MoveraBand(
          children: [
            ..._cash(week),
            ..._weeks(payouts),
            // The rows under the weeks wait for both reads, so no
            // word that is shown moves (test/perf/slow_pages_test).
            if (settled) _bankRow(account),
          ],
        ),
        // v0.18.153 P29: Earnings › Year statement (DAC7).
        if (settled) const SizedBox(height: 33.9),
        if (settled)
          MoveraBand(
            children: [
              MoveraRow(
                key: const ValueKey<String>('wallet-year-statement'),
                title: tr.yearStatementOpen,
                icon: MoveraIcon.documentText,
                onTap: () => pushSingle(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const YearStatementScreen(),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _hero(
    AsyncSnapshot<EarningsWeek> week,
    AsyncSnapshot<DriverPayoutPage> payouts,
  ) {
    final failed = week.hasError;
    final done = week.connectionState == ConnectionState.done;
    final report = week.data;
    final tabs = report == null ? const <String>[] : walletCurrencyTabs(report);
    final payoutsDone = payouts.connectionState == ConnectionState.done;
    return WalletHero(
      card: [
        if (report != null && tabs.length > 1) ...[
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final c in tabs)
                KeyedSubtree(
                  key: ValueKey<String>('wallet-currency-$c'),
                  child: MoveraChoiceChip(
                    label: Money.symbols[c] ?? c,
                    selected: c == report.currency,
                    onTap: () => _pick(c),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        // Owner 2026-11-10: couldn't load → "—" and Retry, never a
        // made-up number.
        WalletHero.amount(
          !done || failed ? '—' : (report?.net?.formatted ?? '—'),
          key: const ValueKey<String>('wallet-live-week'),
        ),
        WalletHero.note(
          failed ? tr.walletLiveUnavailable : tr.walletLiveBalanceNote,
        ),
        if (failed)
          MoveraTextButton(
            key: const ValueKey<String>('wallet-week-retry'),
            label: tr.retry,
            onTap: () => setState(() {
              _picked = false;
              _week = _loadWeek(walletOpeningCurrency());
            }),
          ),
        const SizedBox(height: 13.7),
        MoveraButton(
          key: const ValueKey<String>('wallet-see-more-payouts'),
          label: tr.walletSeeMorePayouts,
          height: 37.1,
          onTap: payoutsDone && !payouts.hasError
              ? () => pushSingle(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => RecentPayoutsScreen(
                      items: payouts.data?.items ?? const [],
                      nextCursor: payouts.data?.nextCursor,
                      paidOnly:
                          _typed &&
                          _earnings.lastBankDetails.value?.state ==
                              BankState.approved,
                    ),
                  ),
                )
              : null,
        ),
      ],
      // v0.18.226 (payoutHold.bankChange) and payoutPause: a pause says why;
      // then no "next payout" is shown under it. Never the old "not
      // available" line while the read is on its way: its place is kept.
      next: LivePayoutBankHold(
        load: () => _account,
        next: payoutsDone
            ? walletNextLine(payouts.data?.nextPayoutLocal)
            : Visibility(
                visible: false,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: walletNextLine(DateTime(2026, 1, 5, 8)),
              ),
      ),
    );
  }

  /// Bug D5 (contract v0.18.139 `driverWalletBalance`, owner 2026-11-20):
  /// what he owes Movera (or Movera owes him), and how it settles; a band
  /// of its own (wwal7). A report without `moveraBalance` shows none.
  List<Widget> _balance(AsyncSnapshot<EarningsWeek> week) {
    final report = week.data;
    if (week.connectionState != ConnectionState.done ||
        week.hasError ||
        report == null) {
      return const [];
    }
    final balance = report.moveraBalance;
    if (balance == null) return const [];
    final owes = balance.driverOwes;
    final due = balance.moveraOwes;
    final row = MoveraMoneyRow(
      key: const ValueKey<String>('wallet-movera-balance'),
      title: owes
          ? tr.cashYouOweMovera
          : due
          ? tr.cashMoveraOwesYou
          : tr.cashSettled,
      // Only when something is owed either way.
      subtitle: owes || due ? tr.settledInYourNextPayout2 : null,
      subtitleKey: const ValueKey<String>('wallet-balance-settles'),
      amount: owes
          ? balance.owedToMovera.formatted
          : due
          ? balance.moveraOwesYou.formatted
          : null,
      amountColor: owes
          ? MoveraTokens.of(context).moneyMinus
          : MoveraTokens.of(context).moneyPlus,
      // What he owes opens Pay Movera (the amount, the reference and, when
      // his country asks monthly, the payment link).
      onTap: owes
          ? () => pushSingle(
              context,
              MaterialPageRoute<void>(builder: (_) => const PayMoveraScreen()),
            )
          : null,
    );
    return [
      const SizedBox(height: 7.2),
      MoveraBand(
        separator: MoveraSeparator.text,
        children: [
          owes
              ? KeyedSubtree(
                  key: const ValueKey<String>('wallet-pay-movera'),
                  child: row,
                )
              : row,
        ],
      ),
    ];
  }

  /// The cash he collected in the car, and the week's Movera promotions
  /// (v0.18.209, contract.json#moveraCredit: the part of fares Movera paid
  /// for riders, never a bonus, paid in the payout). Nothing is added here.
  List<Widget> _cash(AsyncSnapshot<EarningsWeek> week) {
    final report = week.data;
    if (week.connectionState != ConnectionState.done ||
        week.hasError ||
        report == null) {
      return const [];
    }
    final cash = report.cashCollected;
    final credit = report.moveraCredit;
    return [
      if (cash != null)
        MoveraMoneyRow(
          key: const ValueKey<String>('wallet-cash-collected'),
          title: tr.cashCollected,
          icon: MoveraIcon.banknote,
          amount: cash.formatted,
        ),
      if (credit != null)
        MoveraMoneyRow(
          key: const ValueKey<String>('wallet-movera-credit'),
          title: tr.creditPromotionLine,
          icon: MoveraIcon.billList,
          subtitle: credit.minorUnits > 0 ? tr.creditWalletPaidOut : null,
          subtitleKey: const ValueKey<String>('wallet-credit-paid-out'),
          amount: credit.minorUnits > 0
              ? '+${credit.formatted}'
              : credit.formatted,
          amountColor: credit.minorUnits > 0
              ? MoveraTokens.of(context).moneyPlus
              : MoveraTokens.of(context).moneyMinus,
        ),
    ];
  }

  /// The latest weeks (DRIVER-WALLET-PAYOUT-DETAILS, owner 2026-12-14): a
  /// week with the server's lines opens its payout page; "See more
  /// payouts" lists them all.
  List<Widget> _weeks(AsyncSnapshot<DriverPayoutPage> snap) {
    if (snap.connectionState != ConnectionState.done) {
      return const [
        SizedBox(
          height: 58.65,
          child: Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      ];
    }
    final items = snap.data?.items ?? const <DriverPayout>[];
    if (snap.hasError) {
      // Owner 2026-11-10: couldn't load → Retry.
      return [
        MoveraRow(
          title: tr.walletLiveUnavailable,
          icon: MoveraIcon.dangerCircle,
          trailing: MoveraTextButton(
            key: const ValueKey<String>('wallet-payouts-retry'),
            label: tr.retry,
            onTap: () => setState(() => _payouts = _earnings.payoutPage()),
          ),
        ),
      ];
    }
    if (items.isEmpty) {
      return [
        MoveraRow(title: tr.walletLiveNoPayouts, icon: MoveraIcon.checkCircle),
      ];
    }
    return [
      for (final (index, payout) in items.take(WalletScreen.shownWeeks).indexed)
        MoveraMoneyRow(
          key: ValueKey<String>(
            'wallet-week-row-${payout.periodStart.toUtc().toIso8601String()}',
          ),
          title: payoutRowRange(payout),
          icon: payout.paid ? MoveraIcon.checkCircle : MoveraIcon.clockCircle,
          subtitle: payoutRowStatus(payout, MoveraTokens.of(context)).$1,
          subtitleKey: const ValueKey<String>('wallet-week-status'),
          subtitleColor: payoutRowStatus(payout, MoveraTokens.of(context)).$2,
          amount: payoutRowAmount(payout),
          amountKey: const ValueKey<String>('wallet-week-payout'),
          below: payout.breakdown == null && payout.summary != null
              ? PayoutSummaryLines(summary: payout.summary!)
              : null,
          onTap: payout.breakdown == null
              ? null
              : () => pushSingle(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PayoutWeekScreen(weeks: items, index: index),
                  ),
                ),
        ),
    ];
  }

  static bool _settled(
    AsyncSnapshot<Object> week,
    AsyncSnapshot<Object> payouts,
  ) =>
      week.connectionState == ConnectionState.done &&
      payouts.connectionState == ConnectionState.done;

  /// No line while the read runs, when it failed, and for a fleet's driver.
  Widget _bankRow(AsyncSnapshot<DriverPayoutAccount> snap) => Builder(
    builder: (context) => _typed
        ? _typedBankRow(context)
        : ValueListenableBuilder<DriverPayoutAccount?>(
            valueListenable: _earnings.lastPayoutAccount,
            builder: (context, last, _) => walletBankRow(
              !snap.hasData || _drivesForFleet(context)
                  ? null
                  : switch ((last ?? snap.data!).status) {
                      PayoutAccountStatus.active => tr.payoutBankAdded,
                      PayoutAccountStatus.pending => tr.payoutFinishBankButton,
                      PayoutAccountStatus.none => tr.noPayoutAccountConnected,
                    },
            ),
          ),
  );

  /// The last answer: a bank he just saved on My bank shows here at once.
  Widget _typedBankRow(BuildContext context) =>
      ValueListenableBuilder<DriverBankDetails?>(
        valueListenable: _earnings.lastBankDetails,
        builder: (context, bank, _) => walletBankRow(
          _drivesForFleet(context)
              ? null
              : switch (bank?.state) {
                  null || BankState.unknown => null,
                  BankState.none => tr.noPayoutAccountConnected,
                  BankState.refused => tr.swDocumentStatusRejected,
                  _ => tr.payoutBankAdded,
                },
        ),
      );
}
