import 'package:movera/presentation/driver/my%20bank/payout_bank_hold_line.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_movera_parts.dart';
import 'package:movera/presentation/driver/my%20wallet/payout_week.dart';
import 'package:movera/presentation/driver/my%20wallet/year_statement.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:movera/widgets/large_text.dart';

Widget _solarIcon(
  String asset, {
  double size = 20,
  Color color = const Color(0xFF1F2933),
}) => SvgPicture.asset(
  asset,
  width: size,
  height: size,
  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
);

class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  static const Color _page = Color(0xFFFFFFFF);
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _tile = Color(0xFFF4F5F6);
  static const Color _text = Color(0xFF1F2933);
  static const Color _subtle = Color(0xFF5F6B72);
  static const Color _muted = Color(0xFF667178);
  static const Color _dot = Color(0xFF9AA3A8);
  static const Color _line = Color(0xFFECEEF0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _page,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(context),
            Expanded(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _balanceHero(),
                    const SizedBox(height: 14),
                    // Job A5: live, the strip and the list share one
                    // GET /driver/payouts (its nextPayoutLocal).
                    if (LiveDriverServices.active) ...[
                      const _LivePayouts(),
                    ] else ...[
                      _payoutInfoStrip(context),
                      const SizedBox(height: 28),
                      // driver-u147: no 'See all' until there is a payouts
                      // list; it opened My bank.
                      _sectionHeader(title: tr.recentPayouts),
                      const SizedBox(height: 12),
                      _recentPayouts(),
                      const SizedBox(height: 22),
                      _bankCard(tr.noPayoutAccountConnected),
                    ],
                    // v0.18.153 P29: Earnings › Year statement (DAC7).
                    if (LiveDriverServices.active) ...[
                      const SizedBox(height: 12),
                      _yearStatementTile(),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 18, 8),
      // Job 35: from text 1.6 the bar grows with the title.
      child: HeightOrMore(
        height: 54,
        child: Row(
          children: [
            Material(
              color: _white,
              shape: const CircleBorder(side: BorderSide(color: _line)),
              child: InkWell(
                key: const ValueKey<String>('wallet-back'),
                onTap: () => popOwned(context),
                customBorder: const CircleBorder(),
                // D6: named for screen readers, a 48 px target.
                child: Semantics(
                  label: tr.back,
                  button: true,
                  child: SizedBox(
                    height: 48,
                    width: 48,
                    child: Center(
                      child: _solarIcon(AppAssets.solarAltArrowLeft),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: KeepWordsText(
                tr.wallet,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _text,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.25,
                ),
              ),
            ),
            const SizedBox(width: 42),
          ],
        ),
      ),
    );
  }

  Widget _balanceHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 7,
                      height: 7,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    SizedBox(width: 7),
                    Flexible(
                      child: KeepWordsText(
                        // Audit 2026-11-01: live shows the server's week.
                        LiveDriverServices.active
                            ? tr.walletThisWeek
                            : tr.previewOnly,
                        style: TextStyle(
                          color: _text,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _tile,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: _solarIcon(AppAssets.solarWallet),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (LiveDriverServices.active)
            const _LiveWeekBalance()
          else ...[
            const Text(
              '0,00 kr',
              style: TextStyle(
                color: _text,
                fontSize: 38,
                height: 1,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr.noPayoutBalanceUntilPaymentService,
              style: TextStyle(
                color: _muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// [next] (job A5, contract v0.18.94 `nextPayoutLocal`): the next payout
  /// as the payout zone's wall clock → "Next payout: Mon 08:00" and its
  /// date; null → the old "no automatic payout" line.
  static Widget _payoutInfoStrip(BuildContext context, {DateTime? next}) {
    // Large text (release evidence b8bd860, F3): the "not set" chip moves
    // under the texts so the subtitle keeps the width of the strip, and
    // the strip's scale is capped so its longest word ("Utbetalningsdatum")
    // still fits one line instead of being split inside the word.
    final large = MediaQuery.textScalerOf(context).scale(14) > 20;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Text(
        tr.notSet,
        style: TextStyle(
          color: _subtle,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _tile,
                borderRadius: BorderRadius.circular(13),
              ),
              child: _solarIcon(AppAssets.solarRefresh),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    next == null
                        ? tr.noAutomaticPayout
                        : tr.walletNextPayout(DriverDates.weekdayTime(next)),
                    key: next == null
                        ? null
                        : const ValueKey<String>('wallet-next-payout'),
                    style: TextStyle(
                      color: _text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    next == null
                        ? tr.payoutDateIsNotAvailable
                        : DriverDates.dayMonthYear(next),
                    style: TextStyle(
                      color: _muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (large && next == null) ...[
                    const SizedBox(height: 8),
                    chip,
                  ],
                ],
              ),
            ),
            if (!large && next == null) chip,
          ],
        ),
      ),
    );
  }

  static Widget _sectionHeader({required String title}) {
    return KeepWordsText(
      title,
      style: const TextStyle(
        color: _text,
        fontSize: 19,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.3,
      ),
    );
  }

  Widget _recentPayouts() {
    return Container(
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _line),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: KeepWordsText(
          tr.noPayoutsYetLocalPreviewCannot,
          style: TextStyle(
            color: _muted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _yearStatementTile() {
    return Builder(
      builder: (context) => Material(
        color: _tile,
        borderRadius: BorderRadius.circular(22),
        child: ListTile(
          key: const ValueKey<String>('wallet-year-statement'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          leading: const Icon(Icons.receipt_long_outlined, color: _text),
          title: Text(tr.yearStatementOpen),
          trailing: const Icon(Icons.chevron_right, color: _muted),
          onTap: () => pushSingle(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const YearStatementScreen(),
            ),
          ),
        ),
      ),
    );
  }

  /// [state]: what is true of his bank; null: no line.
  static Widget _bankCard(String? state) {
    return Builder(
      builder: (context) {
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              pushSingle(
                context,
                MaterialPageRoute<void>(builder: (_) => const MyBank()),
              );
            },
            borderRadius: BorderRadius.circular(22),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              decoration: BoxDecoration(
                color: _white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: _line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _tile,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: _solarIcon(AppAssets.solarCard, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        KeepWordsText(
                          tr.payoutAccount,
                          style: TextStyle(
                            color: _text,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (state != null) ...[
                          const SizedBox(height: 3),
                          KeepWordsText(
                            state,
                            textKey: const ValueKey<String>(
                              'wallet-bank-state',
                            ),
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _solarIcon(AppAssets.solarInfoCircle, color: _subtle),
                ],
              ),
            ),
          ),
        );
      },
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

/// Audit 2026-11-01: this week's earnings from `GET /driver/earnings`, so the
/// wallet agrees with Earnings & history instead of a fixed 0 kr.
class _LiveWeekBalance extends StatefulWidget {
  const _LiveWeekBalance();

  @override
  State<_LiveWeekBalance> createState() => _LiveWeekBalanceState();
}

class _LiveWeekBalanceState extends State<_LiveWeekBalance> {
  /// Owner 2026-11-10: the wallet opens on the driver's own zone currency
  /// (Tunis → DT, Paris → €, Stockholm → kr), not the server's default.
  late Future<EarningsWeek> _week = _load(walletOpeningCurrency());
  bool _picked = false;

  Future<EarningsWeek> _load(String? currency) =>
      LiveDriverServices.instance!.earnings.week(currency: currency);

  @override
  void initState() {
    super.initState();
    Money.zoneCurrencyChanges.addListener(_zoneArrived);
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
    setState(() => _week = _load(walletOpeningCurrency()));
  }

  /// v0.18.14: another currency of the report (kr / €), asked again.
  void _pick(String currency) => setState(() {
    _picked = true;
    _week = _load(currency);
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EarningsWeek>(
      future: _week,
      builder: (context, snap) {
        final failed = snap.hasError;
        final done = snap.connectionState == ConnectionState.done;
        final report = snap.data;
        final label = !done || failed ? '—' : (report?.net?.formatted ?? '—');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (report != null && walletCurrencyTabs(report).length > 1) ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final c in walletCurrencyTabs(report))
                    ChoiceChip(
                      key: ValueKey<String>('wallet-currency-$c'),
                      label: Text(Money.symbols[c] ?? c),
                      selected: c == report.currency,
                      onSelected: (_) => _pick(c),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Text(
              label,
              key: const ValueKey<String>('wallet-live-week'),
              style: const TextStyle(
                color: WalletScreen._text,
                fontSize: 38,
                height: 1,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              failed ? tr.walletLiveUnavailable : tr.walletLiveBalanceNote,
              style: const TextStyle(
                color: WalletScreen._muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            // Bug D5 (contract v0.18.139 driverWalletBalance; owner
            // 2026-11-20): the cash he collected and what he owes Movera.
            if (done && !failed && report != null)
              _WalletCashBalance(report)
            // Job 33: while the week is read, the place of the cash line is
            // kept (empty), so the payouts below do not jump.
            else if (!done)
              Visibility(
                visible: false,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: _WalletCashBalance.box([
                  _WalletCashBalance._line(
                    'wallet-cash-pending',
                    tr.cashCollected,
                    '—',
                  ),
                ]),
              ),
            // Owner 2026-11-10: couldn't load → "—" and Retry, never a
            // made-up number.
            if (failed)
              TextButton(
                key: const ValueKey<String>('wallet-week-retry'),
                onPressed: () => setState(() {
                  _picked = false;
                  _week = _load(walletOpeningCurrency());
                }),
                child: Text(tr.retry),
              ),
          ],
        );
      },
    );
  }
}

/// Bug D5 (Rules audits/impact/driver-wallet-cash.md; contract v0.18.139
/// `driverWalletBalance`; owner 2026-11-20 "Yes, server + app (Rec.)"):
/// under the week's earnings, the cash collected in the car, then what the
/// driver owes Movera (or Movera owes him) and how it settles. Every amount
/// is the server's: nothing is added or subtracted here. A report without
/// `moveraBalance` (an older server) shows the cash line only.
class _WalletCashBalance extends StatelessWidget {
  const _WalletCashBalance(this.report);

  final EarningsWeek report;

  static const Color _owe = Color(0xFFB4232C);
  static const Color _due = Color(0xFF1E7A46);

  @override
  Widget build(BuildContext context) {
    final cash = report.cashCollected;
    final balance = report.moveraBalance;
    final credit = report.moveraCredit;
    if (cash == null && balance == null && credit == null) {
      return const SizedBox.shrink();
    }
    final Widget? owes = balance == null
        ? null
        : _line(
            'wallet-movera-balance',
            balance.driverOwes
                ? tr.cashYouOweMovera
                : balance.moveraOwes
                ? tr.cashMoveraOwesYou
                : tr.cashSettled,
            balance.driverOwes
                ? balance.owedToMovera.formatted
                : balance.moveraOwes
                ? balance.moveraOwesYou.formatted
                : null,
            color: balance.driverOwes
                ? _owe
                : balance.moveraOwes
                ? _due
                : WalletScreen._text,
            chevron: balance.driverOwes,
          );
    return box(key: const ValueKey<String>('wallet-cash-balance'), [
      if (cash != null)
        _line('wallet-cash-collected', tr.cashCollected, cash.formatted),
      // v0.18.209 (contract.json#moveraCredit.earnings, .labels):
      // the week's Movera promotions (the part of fares Movera paid
      // for riders; never a bonus), paid in the payout.
      if (credit != null) ...[
        const SizedBox(height: 8),
        _line(
          'wallet-movera-credit',
          tr.creditPromotionLine,
          credit.minorUnits > 0 ? '+${credit.formatted}' : credit.formatted,
          color: credit.minorUnits > 0 ? _due : _owe,
        ),
        if (credit.minorUnits > 0)
          Text(
            tr.creditWalletPaidOut,
            key: const ValueKey<String>('wallet-credit-paid-out'),
            style: const TextStyle(
              color: WalletScreen._muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
      if (cash != null && owes != null) const SizedBox(height: 8),
      if (owes != null && balance!.driverOwes)
        // What he owes opens Pay Movera (the amount, the reference
        // and, when his country asks monthly, the payment link).
        InkWell(
          key: const ValueKey<String>('wallet-pay-movera'),
          onTap: () => pushSingle(
            context,
            MaterialPageRoute<void>(builder: (_) => const PayMoveraScreen()),
          ),
          child: owes,
        )
      else
        ?owes,
      // Only when something is owed either way ("Settled" needs no
      // "settled in your next payout").
      if (balance != null && (balance.driverOwes || balance.moveraOwes)) ...[
        const SizedBox(height: 8),
        Text(
          tr.settledInYourNextPayout2,
          key: const ValueKey<String>('wallet-balance-settles'),
          style: const TextStyle(
            color: WalletScreen._muted,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ]);
  }

  /// The grey box under the week's earnings.
  static Widget box(List<Widget> children, {Key? key}) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: WalletScreen._tile,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    ),
  );

  /// "Label ……… amount": the label wraps, the amount never breaks.
  static Widget _line(
    String key,
    String label,
    String? amount, {
    Color color = WalletScreen._text,
    bool chevron = false,
  }) => Row(
    key: ValueKey<String>(key),
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            color: WalletScreen._text,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      if (amount != null) ...[
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              amount,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ],
      if (chevron)
        const Icon(Icons.chevron_right, size: 18, color: WalletScreen._muted),
    ],
  );
}

/// Audit 2026-11-01: the driver's own payouts from `GET /driver/payouts`;
/// job A5 (contract v0.18.94): the same read gives the "Next payout" strip.
class _LivePayouts extends StatefulWidget {
  const _LivePayouts();

  @override
  State<_LivePayouts> createState() => _LivePayoutsState();
}

class _LivePayoutsState extends State<_LivePayouts> {
  late Future<DriverPayoutPage> _payouts = _load();

  Future<DriverPayoutPage> _load() =>
      LiveDriverServices.instance!.earnings.payoutPage();

  /// One read for the bank change pause and the bank row.
  final _earnings = LiveDriverServices.instance!.earnings;
  late final Future<DriverPayoutAccount> _account = _earnings.payoutAccount();

  /// The bank row; no line while the read runs, when it failed, and for a
  /// fleet's driver, whose money goes to the fleet.
  Widget _bankRow() => FutureBuilder<DriverPayoutAccount>(
    future: _account,
    builder: (context, snap) => ValueListenableBuilder<DriverPayoutAccount?>(
      valueListenable: _earnings.lastPayoutAccount,
      builder: (context, last, _) => WalletScreen._bankCard(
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

  /// In a fleet that is not his own.
  static bool _drivesForFleet(BuildContext context) {
    final me = DriverRuntimeScope.maybeOf(context)?.account?.account;
    final fleet = me?.fleet;
    return me != null && fleet != null && !fleet.isOwner && !me.isFleetAccount;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DriverPayoutPage>(
      future: _payouts,
      builder: (context, snap) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // v0.18.226 (payoutHold.bankChange) and payoutPause: a pause says
          // why; then no "next payout" is shown under it.
          LivePayoutBankHold(
            // One read for the pause and the bank row.
            load: () => _account,
            // Never the old "not available" line while the read is on its
            // way. Job 33: its place is kept, the size of a strip with a
            // date, so the list below does not jump when the read ends.
            next: snap.connectionState != ConnectionState.done
                ? Visibility(
                    visible: false,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: WalletScreen._payoutInfoStrip(
                      context,
                      next: DateTime(2026, 1, 5, 8),
                    ),
                  )
                : WalletScreen._payoutInfoStrip(
                    context,
                    next: snap.data?.nextPayoutLocal,
                  ),
          ),
          const SizedBox(height: 28),
          // driver-u147: no 'See all' until there is a payouts list.
          WalletScreen._sectionHeader(title: tr.recentPayouts),
          const SizedBox(height: 12),
          _list(snap),
          const SizedBox(height: 22),
          _bankRow(),
        ],
      ),
    );
  }

  Widget _list(AsyncSnapshot<DriverPayoutPage> snap) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: WalletScreen._white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: WalletScreen._line),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Builder(
        builder: (context) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 24,
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            );
          }
          final items = snap.data?.items ?? const <DriverPayout>[];
          if (snap.hasError || items.isEmpty) {
            final note = Text(
              snap.hasError ? tr.walletLiveUnavailable : tr.walletLiveNoPayouts,
              style: const TextStyle(
                color: WalletScreen._muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            );
            if (!snap.hasError) return note;
            // Owner 2026-11-10: couldn't load → Retry.
            return Row(
              children: [
                Expanded(child: note),
                TextButton(
                  key: const ValueKey<String>('wallet-payouts-retry'),
                  onPressed: () => setState(() => _payouts = _load()),
                  child: Text(tr.retry),
                ),
              ],
            );
          }
          return Column(
            children: [
              for (final (index, payout) in items.indexed)
                // DRIVER-WALLET-PAYOUT-DETAILS (owner 2026-12-14): a week
                // with the server's lines is the new card (tap → week
                // detail); an older server's payout keeps the card below.
                if (payout.breakdown != null) ...[
                  if (index > 0)
                    const Divider(height: 1, color: WalletScreen._line),
                  PayoutWeekCard(
                    payout: payout,
                    onTap: () => pushSingle(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PayoutWeekScreen(weeks: items, index: index),
                      ),
                    ),
                  ),
                  // v0.18.209 (moveraCredit.payoutParts): the week's
                  // per-trip Movera parts stay listed with the breakdown.
                  if (payout.moveraParts.isNotEmpty) ...[
                    PayoutMoveraParts(parts: payout.moveraParts),
                    const SizedBox(height: 10),
                  ],
                ] else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${DriverDates.dayMonth(payout.periodStart.toLocal())} – '
                                    '${DriverDates.dayMonth(payout.periodEnd.toLocal().subtract(const Duration(seconds: 1)))}',
                                    style: const TextStyle(
                                      color: WalletScreen._text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    payout.paid
                                        ? tr.walletPayoutPaid
                                        : tr.walletPayoutPending,
                                    style: const TextStyle(
                                      color: WalletScreen._muted,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // BQ-M22 (contract.json#priceDisplay.payoutSummary):
                            // the server's two lines when sent (below, full
                            // width), else the amount.
                            if (payout.summary == null)
                              Text(
                                payout.amount.formatted,
                                style: const TextStyle(
                                  color: WalletScreen._text,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                          ],
                        ),
                        if (payout.summary != null) ...[
                          const SizedBox(height: 6),
                          _PayoutSummaryLines(summary: payout.summary!),
                        ],
                        // v0.18.209 (moveraCredit.payoutParts): each Movera
                        // part of the week, as the server sent it.
                        if (payout.moveraParts.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          PayoutMoveraParts(parts: payout.moveraParts),
                        ],
                      ],
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// The payout card's two lines (owner 2026-11-14 "U show how much driver get
/// and how much movera get thats all no details"): amounts only, never a %.
class _PayoutSummaryLines extends StatelessWidget {
  const _PayoutSummaryLines({required this.summary});

  final PayoutSummary summary;

  Widget _line(String key, String label, Money amount) => Row(
    key: ValueKey<String>(key),
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            color: WalletScreen._muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Text(
        amount.formatted,
        style: const TextStyle(
          color: WalletScreen._text,
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      _line(
        'wallet-payout-driver-gets',
        tr.walletPayoutDriverGets,
        summary.driverGets,
      ),
      const SizedBox(height: 2),
      _line(
        'wallet-payout-movera-gets',
        tr.walletPayoutMoveraGets,
        summary.moveraGets,
      ),
    ],
  );
}
