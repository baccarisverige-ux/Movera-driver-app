import 'dart:math' as math;

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/earnings/cash_balance.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/accept%20ride/cancel_sheets.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/accept%20ride/taximeter_card.dart';
import 'package:movera/widgets/even_text.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/core/payments/paid_in_app.dart';

/// Q24 / R8-4: at the drop-off of a cash trip the driver taps "Collect
/// cash"; this sheet covers about three quarters of the screen (the trip
/// stays visible on top) and shows the cash to take from the rider in a
/// "case", then "Finish {category}". True when the driver finishes.
Future<bool> showCashCollectSheet(
  BuildContext context, {
  required String fare,
  String? cash,
  required String riderName,
  String category = '',
  bool recalculated = false,
  String? earlyEndNote,
  List<EarningsLine> breakdown = const [],
  bool riderEnded = false,
  bool driverEnded = false,
  bool moveraEnded = false,
  Money? owedToMovera,
  Money? moveraCredit,
  Money? fullFare,
  Money? walletApplied,
  String? tripId,
  bool offline = false,
  TaximeterSplit? taximeter,
  Money? taximeterRekey,
  bool paidByCard = false,
  ValueListenable<bool>? paidByCardNow,
}) async {
  final ended = riderEnded || driverEnded || moveraEnded;
  // v0.18.223 (`cardPayments.switchMethod`): [paidByCardNow] follows the
  // trip while the sheet is open (pay in car → card: "Paid by card –
  // collect nothing", no cash case).
  Widget sheet(bool paidByCard) => CashCollectSheet(
    fare: fare,
    cash: cash ?? fare,
    riderName: riderName,
    category: category,
    recalculated: recalculated,
    earlyEndNote: earlyEndNote,
    breakdown: breakdown,
    riderEnded: riderEnded,
    driverEnded: driverEnded,
    moveraEnded: moveraEnded,
    owedToMovera: owedToMovera,
    moveraCredit: moveraCredit,
    fullFare: fullFare,
    walletApplied: walletApplied,
    tripId: tripId,
    offline: offline,
    taximeter: taximeter,
    taximeterRekey: taximeterRekey,
    paidByCard: paidByCard,
  );
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: cancelBarrier,
    builder: (_) => paidByCardNow == null
        ? sheet(paidByCard)
        : ValueListenableBuilder<bool>(
            valueListenable: paidByCardNow,
            builder: (_, card, _) => sheet(card),
          ),
    isDismissible: !ended,
    enableDrag: !ended,
  );
  return done == true;
}

class CashCollectSheet extends StatelessWidget {
  const CashCollectSheet({
    super.key,
    required this.fare,
    String? cash,
    required this.riderName,
    this.category = '',
    this.recalculated = false,
    this.earlyEndNote,
    this.breakdown = const [],
    this.riderEnded = false,
    this.driverEnded = false,
    this.moveraEnded = false,
    this.owedToMovera,
    this.showEarnings = false,
    Money? moveraCredit,
    this.fullFare,
    this.walletApplied,
    this.tripId,
    this.offline = false,
    this.taximeter,
    this.taximeterRekey,
    this.paidByCard = false,
    bool? live,
  }) : _moveraCredit = moveraCredit,
       cash = cash ?? fare,
       _live = live;

  /// The driver's own money for the trip, after Movera's commission
  /// (owner decision 2026-10-26); no fee is taken off it again.
  final String fare;

  /// The cash to take from the rider: their fare, which differs from
  /// [fare]; the difference is settled with Movera.
  final String cash;
  final String riderName;
  final String category;

  /// Contract v0.18.1 §26 (owner decision 28): the driver finishes farther
  /// from the drop-off than the zone's counts-as-arrived limit (v0.18.58
  /// §80), so the server priced what was driven; the sheet says so above
  /// the amount.
  final bool recalculated;

  /// v0.18.10 (owner G8 Q2): "The price is for the distance driven." or
  /// "The booked price applies." in place of the older notice.
  final String? earlyEndNote;

  /// v0.18.10 (owner G8 Q3): the lines of [fare] ("Din andel").
  final List<EarningsLine> breakdown;

  /// Owner G8 Q1: the rider ended the trip on board; the trip is already
  /// over, so there is no "Not yet" and the button goes on to the rating.
  final bool riderEnded;

  /// Finder L8 (owner 2026-11-07): the driver ended the trip with the
  /// rider on board ("End trip early"); the server already ended it and
  /// booked the cash, so, as for [riderEnded], there is no "Not yet".
  final bool driverEnded;

  /// The trip was recorded as completed without the driver's own finish
  /// here (Movera completed it): over as well, no "Not yet".
  final bool moveraEnded;

  bool get _ended => riderEnded || driverEnded || moveraEnded;

  /// Contract v0.18.89 `TripFinish.owedToMovera` (§90): the trip's
  /// balance with Movera from the server (above 0 the driver owes Movera):
  /// the cash he holds for the trip (counted cash + a cash tip) − driverTotal (server
  /// P89S), so it need not equal the sheet's share − cash rows.
  /// The "You owe Movera" / "Movera owes you" line shows only this.
  final Money? owedToMovera;

  /// Owner 2026-11-21 14:55: the collect screen shows ONLY the final price
  /// and the collect button. The earnings card (Din andel, Kontant från
  /// resenären, what is owed to or by Movera) is not shown there (Rule 21:
  /// kept, not deleted); the driver finds the same lines on the finished
  /// trip in the ride history (history_detail.dart: Your earnings, Cash
  /// collected, the balance with Movera) and Din andel on Ride completed.
  /// The trip flow never sets this.
  final bool showEarnings;

  /// Contract v0.18.209 `moveraCredit` (Rules plan/LANE-B-JOB1-STEPS-S2.md
  /// D-4; `moveraCredit.labels`, tax research 2026-12-11): the part of the
  /// fare Movera pays for the rider on this pay-in-car trip. With it the
  /// sheet says "Collect {cash}. Movera pays {credit} of the fare for the
  /// rider." and shows the summary in the driver's name: Fare incl. VAT
  /// ([fullFare]), Movera promotion (−credit), the wallet part
  /// ([walletApplied]) and Paid to driver ([cash]). It is never called a
  /// bonus. Null or 0 (an older server, no discount, the switch OFF, the
  /// weekly cap used up): today's sheet.
  Money? get moveraCredit {
    final credit = _moveraCredit;
    return credit != null && credit.minorUnits > 0 ? credit : null;
  }

  final Money? _moveraCredit;

  /// v0.18.209: the full fare incl. VAT the driver earns on (the server's
  /// `CompletePreview.total`, offline `TripProjection.fare`).
  final Money? fullFare;

  /// v0.18.209 (owner D4, wallet first): the wallet part of the fare, the
  /// server's `TripProjection.walletApplied`; null for none.
  final Money? walletApplied;

  /// v0.18.209: the trip named in the promotion's full label
  /// (`moveraCredit.texts.ledgerLine`).
  final String? tripId;

  /// The phone has no connection: the amounts are the ones fixed at trip
  /// start (contract `moveraCredit.fixedAtStart`), marked as such.
  final bool offline;

  /// Contract v0.18.209 `moveraCredit.taximeter` (owner 2026-12-11): the
  /// fixed price in the taximeter and the split, the same three lines at
  /// the top of the sheet (the server's CompletePreview.taximeter, offline
  /// the latest final split); null = today's sheet.
  final TaximeterSplit? taximeter;

  /// A route change gave a new fixed price to key before completion.
  final Money? taximeterRekey;

  /// Contract v0.18.223 `cardPayments.driverApp` (owner 2026-12-14): the
  /// rider paid by card or Apple Pay in the app, so the sheet says "Paid by
  /// card – collect nothing" and shows no cash to take.
  final bool paidByCard;

  /// Against a live server (default: [LiveDriverServices.active]) the
  /// balance line needs [owedToMovera]; the demo still works it out.
  final bool? _live;

  /// The balance card's numbers: the server's [owedToMovera]; live
  /// without it, none (price audit 2026-11-14 gaps 11 and 13: the line is
  /// hidden, never fare − cash worked out on the phone).
  CashBalance? get _balance {
    final owed = owedToMovera;
    final share = Money.parseLabel(fare, currency: owed?.currency);
    final taken = Money.parseLabel(cash, currency: owed?.currency);
    if (owed != null) {
      return share == null || taken == null
          ? null
          : CashBalance.fromServer(
              fare: share,
              cashCollected: taken,
              owedToMovera: owed,
            );
    }
    if (_live ?? LiveDriverServices.active) return null;
    return CashBalance.fromLabels(fare: fare, cashCollected: cash);
  }

  /// Share of the screen the sheet may cover at most (owner 2026-11-27:
  /// a max height, not a fixed one, so the sheet sizes to its content and
  /// small phones or large text never squeeze the buttons).
  static const double heightFactor = 0.76;

  // Owner-approved look of 2026-12-24 (wcash1.png), as the cancel pop-ups.
  static Color _ink(BuildContext context) => MoveraTokens.of(context).rideInk;
  static Color _muted(BuildContext context) =>
      MoveraTokens.of(context).rideQuiet;

  /// The label in its currency's exact form: "250,00 kr", "126,75 kr",
  /// "5.000 DT" (owner 2026-11-14: whole amounts keep their decimals);
  /// "—" and other non-amounts as they are.
  static String _short(String label) =>
      Money.parseLabel(label)?.formatted ?? label;

  /// G8 (live 2026-11-01): the button names the action, "Avsluta resan",
  /// never the category's brand name ("Avsluta Movera").
  String get _finishLabel =>
      _ended ? tr.g8Continue : driverText(DriverTexts.tripFinishRide);

  @override
  Widget build(BuildContext context) {
    final amount = _short(cash);
    final balance = _balance;
    final first = riderName.trim().split(' ').first;
    final maxHeight = MediaQuery.sizeOf(context).height * heightFactor;
    // L-CASH-AMOUNT-LARGE-TEXT (job 3 choice A, job 7 "fit"): where the
    // whole amount is not on the first screen, the amount box comes first;
    // where it is, nothing changes. Above text 2.0 the amount box and the
    // buttons are also held at text 2.0 (job 3).
    final held = MediaQuery.textScalerOf(context).scale(1) > _largeText;
    final showCase = !paidByCard;
    return _AmountFirstWhereHidden(
      always: held || !showCase,
      builder: (context, step, caseKey, viewKey) {
        // Step 1: the amount over the taximeter and the notes; step 2: over
        // the title too; step 3: also without its icon.
        final at = held ? 3 : step;
        final beforeTitle = showCase && at >= 2;
        Widget cashCase() => KeyedSubtree(
          key: caseKey,
          child: _cashCase(context, amount, held: held, noIcon: at >= 3),
        );
        const gap = SizedBox(height: 14);
        return RideQuestionSheet(
          sheetKey: const ValueKey<String>('cash-collect-sheet'),
          scrollKey: const ValueKey<String>('cash-collect-scroll'),
          viewKey: viewKey,
          maxHeight: maxHeight,
          corner: 16,
          head: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, beforeTitle ? 12 : 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RideQuestionGrip(54, 4, MoveraTokens.of(context).finishGrip),
                if (!beforeTitle) ...[
                  const SizedBox(height: 28),
                  _title(context),
                ],
              ],
            ),
          ),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (beforeTitle) ...[
                  cashCase(),
                  const SizedBox(height: 22),
                  _title(context),
                  gap,
                ] else if (showCase && at == 1) ...[
                  cashCase(),
                  gap,
                ],
                // cardPayments.methodLocked: a card / Apple Pay /
                // Google Pay ride is never paid in the car, so no
                // taximeter split ("collect from the rider") on it.
                if (taximeter != null && !paidByCard) ...[
                  TaximeterCard(
                    split: taximeter!,
                    rekeyTo: taximeterRekey,
                    compact: true,
                    tripId: tripId,
                  ),
                  gap,
                ],
                if (earlyEndNote != null || recalculated) ...[
                  _recalculatedNotice(context),
                  gap,
                ],
                if (showCase && at == 0) cashCase(),
                if (showCase && !beforeTitle)
                  SizedBox(height: at == 0 ? 22 : 8),
                EvenText(
                  _sentence(amount, first),
                  textKey: const ValueKey<String>('cash-collect-subtitle'),
                  even: true,
                  align: TextAlign.center,
                  style: TextStyle(
                    color: MoveraTokens.of(context).noteInk,
                    fontSize: 15.5,
                    height: 21 / 15.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (offline) ...[gap, _offlineChip(context)],
                if (moveraCredit != null && !paidByCard) ...[
                  const SizedBox(height: 18),
                  _creditCard(context, amount, moveraCredit!),
                ],
                // Live: the share and the cash always; the line
                // with Movera only with the server's number.
                if (showEarnings &&
                    (balance != null ||
                        (_live ?? LiveDriverServices.active))) ...[
                  gap,
                  _balanceCard(context, balance),
                ],
              ],
            ),
          ),
          // The buttons stay pinned under the scrolling content.
          buttons: _heldAt(held, _buttons(context)),
        );
      },
    );
  }

  Widget _title(BuildContext context) => _wholeWordsText(
    paidByCard
        ? collectNothingText(PaidInApp.of(tripId))
        : driverText(DriverTexts.tripCollectCash),
    key: const ValueKey<String>('cash-collect-title'),
    textAlign: TextAlign.center,
    style: TextStyle(
      color: _ink(context),
      fontSize: 25,
      height: 30 / 25,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.4,
    ),
  );

  String _sentence(String amount, String first) => paidByCard
      ? collectNothingSubText(PaidInApp.of(tripId))
      : moveraCredit != null && !_ended
      ? tr.creditCollectLine(amount, moveraCredit!.formatted)
      : riderEnded
      ? tr.g8RiderEndedCollect(amount)
      : driverEnded
      ? tr.driverEndedEarlyCollect
      : moveraEnded
      ? tr.moveraRecordedThisTripAsCompleted
      : first.isEmpty
      ? tr.takeCashBeforeYouFinish
      : tr.takeCashFromFirstBeforeYou(first);

  Widget _buttons(BuildContext context) {
    final finish = RideQuestionPill(
      key: const ValueKey<String>('cash-complete-ride'),
      label: _finishLabel,
      color: RideSheet.blue,
      fontSize: 16.5,
      onTap: () => popOwned(context, true),
    );
    if (_ended) return finish;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: RideQuestionPill(
              key: const ValueKey<String>('cash-not-yet'),
              label: tr.notYet,
              color: MoveraTokens.of(context).greyButton,
              ink: _ink(context),
              fontSize: 16.5,
              onTap: () => popOwned(context, false),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: finish),
        ],
      ),
    );
  }

  /// Largest text at which the sheet is laid out as before.
  static const double _largeText = 2.0;

  /// Above [_largeText]: [child] is held at text 2.0; otherwise as it is.
  static Widget _heldAt(bool large, Widget child) => large
      ? MediaQuery.withClampedTextScaling(
          maxScaleFactor: _largeText,
          child: child,
        )
      : child;

  /// The early-end note: a hairline-bordered note with a small info icon
  /// (owner 2026-11-27: no yellow box). The server's "priced for the
  /// distance driven" line shows as a recalculation icon with "Price
  /// recalculated" (Rule 21: the old text key is kept, only not shown
  /// here).
  Widget _recalculatedNotice(BuildContext context) {
    final lines = (earlyEndNote ?? tr.cashPriceRecalculatedEarlyEnd)
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .toList();
    final repriced = lines.remove(tr.g8PricedForDriven);
    final noteStyle = TextStyle(
      color: MoveraTokens.of(context).noteInk,
      fontSize: 13,
      height: 1.45,
      fontWeight: FontWeight.w600,
    );
    return Container(
      key: const ValueKey<String>('cash-price-recalculated'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: _card(context, line: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lines.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.info_outline,
                    key: ValueKey<String>('cash-note-info-icon'),
                    size: 15,
                    color: _muted(context),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(child: Text(lines.join('\n'), style: noteStyle)),
              ],
            ),
          if (repriced) ...[
            if (lines.isNotEmpty) const SizedBox(height: 6),
            Row(
              key: const ValueKey<String>('cash-price-recalculated-line'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.autorenew,
                    key: ValueKey<String>('cash-recalc-icon'),
                    size: 15,
                    color: _muted(context),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    tr.cashPriceRecalculated,
                    style: noteStyle.copyWith(
                      color: _muted(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// A white card of the grey middle.
  static BoxDecoration _card(
    BuildContext context, {
    bool line = false,
  }) => BoxDecoration(
    color: MoveraTokens.of(context).surfaceRaised,
    borderRadius: BorderRadius.circular(16),
    border: line ? Border.all(color: MoveraTokens.of(context).cashLine) : null,
    boxShadow: const [
      BoxShadow(color: Color(0x0D141E32), blurRadius: 8, offset: Offset(0, 2)),
    ],
  );

  /// The cash to take, big and clear: beside its icon, with large text
  /// under it.
  Widget _cashCase(
    BuildContext context,
    String amount, {
    bool held = false,
    bool noIcon = false,
  }) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final under = isLargeText(context);
    final circle = narrow || under ? 52.0 : 70.0;
    final icon = Container(
      key: const ValueKey<String>('cash-collect-icon'),
      width: circle,
      height: circle,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).greyButton,
        shape: BoxShape.circle,
      ),
      child: Image.asset(
        RideSheet.cash,
        width: circle * 44 / 70,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
    );
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${tr.collect} ${tr.inCash}',
          style: TextStyle(
            color: MoveraTokens.of(context).cashGrey,
            fontSize: 16,
            height: 19.5 / 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            amount,
            key: const ValueKey<String>('cash-collect-amount'),
            style: TextStyle(
              color: _ink(context),
              fontSize: 40,
              height: 47 / 40,
              fontWeight: FontWeight.w700,
              letterSpacing: -.8,
            ),
          ),
        ),
      ],
    );
    return _heldAt(
      held,
      Semantics(
        label: tr.collectAmountInCash(amount),
        container: true,
        excludeSemantics: true,
        child: Container(
          key: const ValueKey<String>('cash-collect-case'),
          constraints: BoxConstraints(minHeight: noIcon ? 0 : 122),
          alignment: AlignmentDirectional.centerStart,
          padding: EdgeInsets.symmetric(
            horizontal: narrow ? 14 : 18,
            vertical: under || noIcon ? 14 : 26,
          ),
          decoration: _card(context),
          child: noIcon
              ? words
              : under
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [icon, const SizedBox(height: 8), words],
                )
              : Row(
                  children: [
                    icon,
                    SizedBox(width: narrow ? 12 : 18),
                    Expanded(child: words),
                  ],
                ),
        ),
      ),
    );
  }

  /// v0.18.209: "Offline · amount fixed at trip start".
  Widget _offlineChip(BuildContext context) => Align(
    alignment: Alignment.center,
    child: Container(
      key: const ValueKey<String>('cash-collect-offline'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, size: 15, color: _muted(context)),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              tr.creditOfflineFixed,
              style: TextStyle(
                color: _ink(context),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// v0.18.209 (`moveraCredit.labels`): the summary in the driver's name.
  /// Fare incl. VAT (the full fare), Movera promotion (−credit), the
  /// wallet part on its own row, Paid to driver (the cash); then You earn
  /// (the server's driverTotal, on the full fare). Every amount is the
  /// server's; nothing is worked out here. The fare and wallet rows show
  /// only when the server's numbers add up as shown
  /// ([moveraCreditAddsUp]).
  Widget _creditCard(BuildContext context, String collected, Money credit) {
    final total = fullFare;
    final wallet = walletApplied;
    final paid = Money.parseLabel(cash, currency: credit.currency);
    final addsUp =
        total != null &&
        paid != null &&
        moveraCreditAddsUp(
          total: total,
          credit: credit,
          wallet: wallet,
          cash: paid,
        );
    final trip = tripId;
    Widget row(
      String label,
      String value, {
      Color? color,
      bool strong = false,
    }) => Semantics(
      container: true,
      label: '$label $value',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: color ?? _ink(context),
                  fontSize: 14.5,
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              value,
              style: TextStyle(
                color: color ?? _ink(context),
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
    final lines = Column(
      key: const ValueKey<String>('cash-collect-credit'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (addsUp) ...[
          row(tr.creditReceiptFare, total.formatted, strong: true),
          Divider(height: 1, color: MoveraTokens.of(context).cashLine),
        ],
        row(
          tr.creditPromotionLine,
          '−${credit.formatted}',
          color: MoveraTokens.of(context).cashDue,
        ),
        Divider(height: 1, color: MoveraTokens.of(context).cashLine),
        if (addsUp && wallet != null && wallet.minorUnits > 0) ...[
          row(tr.creditWalletPart, '−${wallet.formatted}'),
          Divider(height: 1, color: MoveraTokens.of(context).cashLine),
        ],
        row(tr.creditReceiptPaidToDriver, collected, strong: true),
        Divider(height: 1, color: MoveraTokens.of(context).cashLine),
        row(tr.creditYouEarn, _short(fare)),
        const SizedBox(height: 4),
        Text(
          [
            if (trip != null && trip.isNotEmpty)
              '${tr.creditLedgerLine(trip)}.',
            tr.creditPaidInWeeklyPayout(credit.formatted),
          ].join(' '),
          key: const ValueKey<String>('cash-collect-credit-note'),
          style: TextStyle(
            color: _muted(context),
            fontSize: 13,
            height: 1.4,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
    return DecoratedBox(
      decoration: _card(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 7, 18, 16),
        child: lines,
      ),
    );
  }

  /// The driver's earnings, the cash, and what is owed by or to Movera
  /// (R8-4).
  Widget _balanceCard(BuildContext context, CashBalance? balance) {
    final color = balance == null
        ? _ink(context)
        : balance.driverOwesMovera
        ? MoveraTokens.of(context).cashOwe
        : balance.moveraOwesDriver
        ? MoveraTokens.of(context).cashDue
        : _ink(context);
    return Container(
      key: const ValueKey<String>('cash-collect-balance'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: _card(context),
      child: Column(
        children: [
          _row(context, tr.g8YourShare, _short(fare), strong: true),
          for (final line in breakdown)
            if (breakdown.length > 1 || line.code != 'trip')
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 10),
                child: _row(context, line.label, line.amount.formatted),
              ),
          const SizedBox(height: 8),
          _row(context, tr.cashFromRider, _short(cash)),
          if (balance != null) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(
                height: 1,
                color: MoveraTokens.of(context).cashLine,
              ),
            ),
            _row(
              context,
              balance.directionLabel,
              balance.signedLabel,
              color: color,
              strong: true,
            ),
          ],
          if (balance != null && balance.balance.minorUnits != 0) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                tr.settledInYourNextPayout,
                style: TextStyle(
                  color: _muted(context),
                  fontSize: 12,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    Color? color,
    bool strong = false,
  }) {
    // Live G8 a11y: one line "label value" for a screen reader.
    return Semantics(
      container: true,
      label: '$label $value',
      excludeSemantics: true,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: strong ? color ?? _ink(context) : _muted(context),
                fontSize: 13.5,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color ?? _ink(context),
              fontSize: strong ? 15 : 13.5,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Contract v0.18.209 `moveraCredit.cashDue`: true when the server's own
/// numbers say cashDue + moveraCredit + wallet part = total exactly, in one
/// currency. A check of what is shown, never a way to make an amount.
bool moveraCreditAddsUp({
  required Money total,
  required Money credit,
  required Money? wallet,
  required Money cash,
}) {
  if (credit.currency != total.currency || cash.currency != total.currency) {
    return false;
  }
  if (wallet != null && wallet.currency != total.currency) return false;
  return cash.minorUnits + credit.minorUnits + (wallet?.minorUnits ?? 0) ==
      total.minorUnits;
}

/// L-CASH-AMOUNT-LARGE-TEXT (job 7): a title that never breaks inside a
/// word. Where every word fits the width (normal text) it is the same
/// Text; where the longest word would not fit, the text size is held just
/// so far that it does.
Widget _wholeWordsText(
  String text, {
  Key? key,
  required TextStyle style,
  TextAlign? textAlign,
}) => LayoutBuilder(
  builder: (context, box) {
    Widget plain() => Text(text, key: key, style: style, textAlign: textAlign);
    if (!box.hasBoundedWidth) return plain();
    final scaler = MediaQuery.textScalerOf(context);
    final full = DefaultTextStyle.of(context).style.merge(style);
    final direction = Directionality.of(context);
    var widest = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(text: word, style: full),
        textScaler: scaler,
        textDirection: direction,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    if (widest <= box.maxWidth) return plain();
    final held = scaler.scale(1) * box.maxWidth / widest * 0.98;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: math.max(1.0, held),
      child: plain(),
    );
  },
);

/// Job 7 "fit": lays the sheet out as before and measures whether the whole
/// amount box is inside the scroll's visible part. Only where it is not,
/// the sheet is built again with the amount higher (steps 1 and 2), and where
/// that is still not enough, also without the box's icon (step 3).
class _AmountFirstWhereHidden extends StatefulWidget {
  const _AmountFirstWhereHidden({required this.always, required this.builder});

  /// The amount comes first anyway (held text), or there is no amount box.
  final bool always;
  final Widget Function(
    BuildContext context,
    int step,
    GlobalKey caseKey,
    GlobalKey viewKey,
  )
  builder;

  @override
  State<_AmountFirstWhereHidden> createState() =>
      _AmountFirstWhereHiddenState();
}

class _AmountFirstWhereHiddenState extends State<_AmountFirstWhereHidden> {
  final GlobalKey _case = GlobalKey();
  final GlobalKey _view = GlobalKey();
  int _step = 0;

  void _measure(Duration _) {
    if (!mounted || _step >= 3 || widget.always) return;
    final box = _case.currentContext?.findRenderObject();
    final view = _view.currentContext?.findRenderObject();
    if (box is! RenderBox || view is! RenderBox) return;
    if (!box.attached || !view.attached || !box.hasSize || !view.hasSize) {
      return;
    }
    final top = box.localToGlobal(Offset.zero).dy;
    final viewTop = view.localToGlobal(Offset.zero).dy;
    final inView =
        top >= viewTop - 0.5 &&
        top + box.size.height <= viewTop + view.size.height + 0.5;
    if (!inView) setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    if (_step < 3 && !widget.always) {
      WidgetsBinding.instance.addPostFrameCallback(_measure);
    }
    return widget.builder(context, _step, _case, _view);
  }
}
