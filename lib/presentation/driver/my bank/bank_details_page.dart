import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_money_colours.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/bank_details.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/presentation/driver/my%20bank/bank_details_form.dart';
import 'package:movera/presentation/driver/my%20bank/payout_bank_hold_line.dart';
import 'package:movera/presentation/driver/my%20wallet/recent_payouts.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';

/// My bank in a zone where the driver types his bank in the app (contract
/// `driverBankDetails`; the owner approved it on 26 Dec 2026, picture
/// driver-bank-14; a refused bank: driver-bank-11): the total that waits for
/// him, his bank with its state, and every waiting week. All of it is the
/// server's: the app adds nothing up and never remembers "approved". There
/// is no way to remove the bank, and a refusal never says why.
///
/// A company's driver has the same page (owner, 26 Dec 2026); only a tap on
/// the bank says that he is connected to his fleet's bank. Who he is, is read
/// again with the bank and at that tap, so he can type his bank as soon as he
/// left or has his own company.
class BankDetailsPage extends StatefulWidget {
  const BankDetailsPage({super.key});

  /// From the edge of the screen to the words, on the page and its form.
  static const side = 26.5;

  @override
  State<BankDetailsPage> createState() => _BankDetailsPageState();
}

/// What the page says for a state. Every line of the owner that is still
/// open is one line here.
typedef _Words = ({String? button, String? pill, Color colour, String? week});

_Words _wordsOf(BankState state, DateTime? payout) {
  // The pill's ground stays coloured in both modes (white words on it).
  final grey = MoneyColours.light.bankStatusPillGrey;
  return switch (state) {
    BankState.none => (
      button: tr.bankRowAdd,
      pill: tr.swDocumentStatusNeeded,
      colour: grey,
      week: tr.bankWeekNeedsBank,
    ),
    // OPEN (owner): the word while the bank statement is missing.
    BankState.statementMissing => (
      button: tr.bankRowChange,
      pill: tr.swDocumentStatusNeeded,
      colour: grey,
      week: tr.bankWeekNeedsBank,
    ),
    BankState.inReview => (
      button: null,
      pill: tr.swDocumentStatusInReview,
      colour: grey,
      week: tr.bankWeekInReview,
    ),
    BankState.refused => (
      button: tr.bankRowChange,
      pill: tr.swDocumentStatusRejected,
      colour: MoneyColours.light.bankStatusPillRed,
      week: tr.bankWeekNeedsBank,
    ),
    BankState.approved => (
      button: tr.bankRowChange,
      pill: tr.swDocumentStatusApproved,
      colour: grey,
      week: payout == null
          ? null
          : tr.bankWeekPayoutOn(DriverDates.dayMonth(payout)),
    ),
    BankState.unknown => (button: null, pill: null, colour: grey, week: null),
  };
}

class _BankDetailsPageState extends State<BankDetailsPage> {
  DriverBankDetails? _bank;
  DriverPayoutPage? _payouts;
  bool _loading = false;
  bool _failed = false;

  /// A company's driver tapped the bank: the server is asked who he is now.
  bool _asking = false;

  /// He is still one: the sentence stands under the bank.
  bool _toFleet = false;
  final _fleetNote = GlobalKey();

  /// By the newest profile on the phone. The server decides at the save.
  bool get _drivesForFleet => payoutToFleetText(context) != null;

  /// The newest read; an older answer that comes later is dropped.
  int _read = 0;

  /// Back in the app: Movera may have looked at his bank meanwhile.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () => unawaited(_load()),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
    unawaited(_load());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// [saved]: he sent a bank, so what stood here is wrong now: the answer of
  /// the save is shown (nothing when it was lost) while all is read again.
  Future<void> _load({bool saved = false}) async {
    if (!mounted) return;
    final read = ++_read;
    final earnings = LiveDriverServices.instance?.earnings;
    setState(() {
      if (saved) {
        _bank = earnings?.lastBankDetails.value;
        // His weeks stay; a payout day belonged to the bank before.
        _payouts = DriverPayoutPage(items: _payouts?.items ?? const []);
      }
      _loading = true;
      _failed = _toFleet = false;
    });
    try {
      if (earnings == null) throw StateError('no live server');
      final (bank, payouts, _) = await (
        earnings.bankDetails(),
        earnings.waitingPayouts(),
        // With them: who he is decides which weeks are his.
        _readWhoHeIs(),
      ).wait;
      if (!mounted || read != _read) return;
      setState(() {
        _bank = bank;
        _payouts = payouts;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || read != _read) return;
      setState(() {
        _bank = _payouts = null;
        _loading = false;
        _failed = true;
      });
    }
  }

  /// Quiet: without an answer the phone keeps what it knew.
  Future<void> _readWhoHeIs() async {
    try {
      await DriverRuntimeScope.maybeOf(
        context,
      )?.account?.refresh().timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  Future<void> _tapped() async {
    if (_asking) return;
    if (_drivesForFleet) {
      setState(() => _asking = true);
      await _readWhoHeIs();
      if (!mounted) return;
      setState(() {
        _asking = false;
        _toFleet = _drivesForFleet;
      });
      if (_toFleet) {
        // With large text it may stand under the edge of the screen.
        await WidgetsBinding.instance.endOfFrame;
        if (_fleetNote.currentContext case final note? when note.mounted) {
          await Scrollable.ensureVisible(
            note,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          );
        }
        return;
      }
      // He left, or has his own company: his own bank, as the server has it.
      await _load();
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final bank = _bank;
      if (bank == null || _wordsOf(bank.state, null).button == null) return;
    }
    await _edit();
  }

  Future<void> _edit() async {
    var sent = false;
    await pushSingle(
      context,
      RightToLeftTransition(
        BankDetailsForm(
          save: (input, key) {
            final live = LiveDriverServices.instance;
            if (live == null) throw StateError('no live server');
            sent = true;
            return live.earnings.saveBankDetails(input, idempotencyKey: key);
          },
        ),
      ),
    );
    if (sent) await _load(saved: true);
  }

  @override
  Widget build(BuildContext context) {
    final bank = _bank;
    final payouts = _payouts;
    return MoveraPage(
      title: tr.myBank,
      white: true,
      flat: true,
      onBack: () => maybePopOwned(context),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_asking || (_loading && bank == null))
              const MoveraLoadingLine(),
            Padding(
              padding: EdgeInsets.fromLTRB(
                BankDetailsPage.side,
                25,
                BankDetailsPage.side,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_failed) ..._error(),
                  if (bank != null && payouts != null)
                    ..._content(bank, payouts),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _error() => [
    KeepWordsText(
      tr.payoutLoadFailed,
      textKey: const ValueKey<String>('payout-load-failed'),
      style: MoveraPageText.style(
        15,
        line: 21,
        color: MoveraTokens.of(context).text,
      ),
    ),
    Align(
      alignment: AlignmentDirectional.centerStart,
      child: MoveraTextButton(
        key: const ValueKey<String>('bank-retry'),
        label: tr.retry,
        onTap: () => unawaited(_load()),
      ),
    ),
  ];

  /// The waiting weeks his number counts (contract `waitingPayouts`, whose
  /// weeks): all of them inside a company; else not those a company is paid.
  List<DriverPayout> _weeksOf(DriverPayoutPage payouts) => [
    for (final week in payouts.items)
      if (_drivesForFleet || week.companyId == null) week,
  ];

  List<Widget> _content(DriverBankDetails bank, DriverPayoutPage payouts) {
    final weeks = _weeksOf(payouts);
    final total = bank.waitingTotal;
    final hold = bank.holdUntil;
    return [
      if (total != null) ...[
        _Total(
          total: total,
          approved: bank.state == BankState.approved,
          next: payouts.nextPayoutLocal,
        ),
        const SizedBox(height: 22),
      ],
      const _Line(),
      _BankRow(
        bank: bank,
        onTap: _drivesForFleet || _wordsOf(bank.state, null).button != null
            ? () => unawaited(_tapped())
            : null,
      ),
      const _Line(),
      if (_toFleet)
        Padding(
          key: _fleetNote,
          padding: const EdgeInsets.only(top: 16),
          child: BankNote(tr.bankFleetConnected),
        ),
      if (hold != null && hold.isAfter(DateTime.now()))
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: PayoutBankHoldLine(
            hold: PayoutBankHold(until: hold, newLast4: bank.last4 ?? ''),
          ),
        ),
      if (weeks.isNotEmpty) ...[
        const SizedBox(height: 17),
        Semantics(
          header: true,
          child: KeepWordsText(
            tr.bankPayouts,
            style: MoveraPageText.style(
              16.9,
              weight: FontWeight.w700,
              line: 22,
              color: MoveraTokens.of(context).text,
            ),
          ),
        ),
        for (final week in weeks) ...[
          BankWeekRow(
            week: week,
            line: _wordsOf(
              bank.state,
              week.payoutDueLocal ?? payouts.nextPayoutLocal,
            ).week,
          ),
          const _Line(),
        ],
      ],
    ];
  }
}

/// Why he cannot give this bank: the red words of the page and of its form.
class BankNote extends StatelessWidget {
  const BankNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: KeepWordsText(
      text,
      textKey: const ValueKey<String>('bank-note'),
      style: MoveraPageText.style(
        14.5,
        line: 21,
        color: MoveraTokens.of(context).danger,
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 1,
    child: ColoredBox(color: MoveraTokens.of(context).thinLine),
  );
}

/// The one large number, as the server sent it.
class _Total extends StatelessWidget {
  const _Total({required this.total, required this.approved, this.next});

  final Money total;
  final bool approved;
  final DateTime? next;

  @override
  Widget build(BuildContext context) {
    final next = this.next;
    final text = total.formatted;
    final unit = Money.symbols[total.currency] ?? total.currency;
    final number = text.endsWith(unit)
        ? text.substring(0, text.length - unit.length).trimRight()
        : text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KeepWordsText(
          approved && next != null
              ? tr.payoutNextPayout(DriverDates.dayMonth(next))
              : tr.bankWaitingForYou,
          textKey: const ValueKey<String>('bank-total-label'),
          style: MoveraPageText.style(
            14.8,
            line: 20,
            color: MoneyColours.of(context).bankGreyText,
          ),
        ),
        const SizedBox(height: 7),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              text: number,
              children: [
                if (number != text) ...[
                  // The picture's room before the unit.
                  TextSpan(text: ' ', style: MoveraPageText.style(34)),
                  TextSpan(
                    text: unit,
                    style: MoveraPageText.style(
                      19,
                      color: MoneyColours.of(context).bankGreyText,
                    ),
                  ),
                ],
              ],
            ),
            key: const ValueKey<String>('bank-total'),
            maxLines: 1,
            style: MoveraPageText.style(
              52,
              line: 62,
              spacing: -2.6,
              color: MoveraTokens.of(context).text,
            ),
          ),
        ),
        const SizedBox(height: 19),
        KeepWordsText(
          approved ? tr.bankAllWeeksIncluded : tr.bankTotalWhenApproved,
          textKey: const ValueKey<String>('bank-total-sentence'),
          style: MoveraPageText.style(
            14.5,
            line: 21,
            color: MoneyColours.of(context).bankGreyText,
          ),
        ),
      ],
    );
  }
}

/// "Bank account": the bank and its last 4, "Add" or "Change", and the pill.
/// The whole row is one button.
class _BankRow extends StatelessWidget {
  const _BankRow({required this.bank, required this.onTap});

  final DriverBankDetails bank;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final words = _wordsOf(bank.state, null);
    final large = isLargeText(context);
    final name = bank.bankName;
    final last4 = bank.last4;
    final account = [?name, if (last4 != null) '•••• $last4'].join('  ');
    final end = [
      if (words.button case final button?)
        KeepWordsText(
          button,
          style: MoveraPageText.style(
            16.4,
            weight: FontWeight.w500,
            line: 20,
            color: MoneyColours.of(context).bankButtonText,
          ),
        ),
      if (words.pill case final pill?)
        Container(
          key: const ValueKey<String>('bank-pill'),
          constraints: const BoxConstraints(minHeight: 18),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(
            color: words.colour,
            borderRadius: BorderRadius.circular(99),
          ),
          child: KeepWordsText(
            pill,
            style: MoveraPageText.style(
              11.5,
              weight: FontWeight.w500,
              line: 16,
              color: MoneyColours.of(context).onPill,
            ),
          ),
        ),
    ];
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            MoveraPageIcon.thin(
              MoveraIcon.bank,
              size: 24,
              color: MoneyColours.of(context).bankIcon,
            ),
            const SizedBox(width: 17),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(
                    tr.bankAccount,
                    style: MoveraPageText.style(
                      16.9,
                      weight: FontWeight.w500,
                      line: 22,
                      color: MoveraTokens.of(context).text,
                    ),
                  ),
                  if (account.isNotEmpty && bank.state != BankState.none)
                    KeepWordsText(
                      account,
                      style: MoveraPageText.style(
                        14.3,
                        line: 20,
                        color: MoneyColours.of(context).bankGreyText,
                      ),
                    ),
                  if (large && end.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: end,
                      ),
                    ),
                ],
              ),
            ),
            if (!large && end.isNotEmpty) ...[
              const SizedBox(width: 12),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4,
                children: end,
              ),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return MergeSemantics(child: row);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          key: const ValueKey<String>('bank-edit'),
          onTap: onTap,
          child: row,
        ),
      ),
    );
  }
}

/// One week on My bank and, once paid, on Recent payouts: its dates, a grey
/// [line] under them and the amount.
class BankWeekRow extends StatelessWidget {
  const BankWeekRow({super.key, required this.week, this.line});

  final DriverPayout week;
  final String? line;

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final line = this.line;
    final amount = Text(
      payoutRowAmount(week) ?? week.amount.formatted,
      maxLines: 1,
      softWrap: false,
      style: MoveraPageText.style(
        16.4,
        weight: FontWeight.w500,
        line: 21,
        color: MoveraTokens.of(context).text,
      ),
    );
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 63),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11.5),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KeepWordsText(
                      payoutRowRange(week),
                      style: MoveraPageText.style(
                        16.3,
                        line: 21,
                        color: MoveraTokens.of(context).text,
                      ),
                    ),
                    if (line != null)
                      KeepWordsText(
                        line,
                        textKey: const ValueKey<String>('bank-week-line'),
                        style: MoveraPageText.style(
                          13,
                          line: 19,
                          color: MoneyColours.of(context).bankGreyText,
                        ),
                      ),
                    if (large) FittedBox(fit: BoxFit.scaleDown, child: amount),
                  ],
                ),
              ),
              if (!large) ...[const SizedBox(width: 12), amount],
            ],
          ),
        ),
      ),
    );
  }
}
