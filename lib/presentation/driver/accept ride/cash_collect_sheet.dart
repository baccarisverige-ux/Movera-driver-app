import 'dart:math' as math;

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/earnings/cash_balance.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/taximeter_split.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/presentation/driver/accept%20ride/shield_over_sheet.dart';
import 'package:movera/presentation/driver/accept%20ride/taximeter_card.dart';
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
  final ended = riderEnded || driverEnded;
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
  final navigator = Navigator.of(context);
  final words = MaterialLocalizations.of(context);
  // As showModalBottomSheet, with the shield over it: an ended ride's sheet
  // cannot be closed, and Call 112 must stay within reach.
  final route = ShieldBottomSheetRoute<bool>(
    sheetHeight: CashCollectSheet.heightFactor,
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ),
    isScrollControlled: true,
    barrierLabel: words.scrimLabel,
    barrierOnTapHint: words.scrimOnTapHint(words.bottomSheetLabel),
    backgroundColor: Colors.transparent,
    modalBarrierColor: Colors.black.withValues(alpha: 0.32),
    builder: (_) => paidByCardNow == null
        ? sheet(paidByCard)
        : ValueListenableBuilder<bool>(
            valueListenable: paidByCardNow,
            builder: (_, card, _) => sheet(card),
          ),
    isDismissible: !ended,
    enableDrag: !ended,
  );
  return await navigator.push(route) == true;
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

  bool get _ended => riderEnded || driverEnded;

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

  // Owner-approved premium design 2026-11-27: near-black ink and neutral
  // greys only (no blue, no yellow).
  static const Color _ink = Color(0xFF12201C);
  static const Color _muted = Color(0xFF6B7470);
  static const Color _line = Color(0xFFE6E8E7);
  static const Color _noteInk = Color(0xFF3E4844);
  static const Color _greyInk = Color(0xFF6B7470);
  static const Color _owe = Color(0xFFB4232C);
  static const Color _due = Color(0xFF1E7A46);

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
        // Step 1: the amount first; step 2: also without its icon.
        final amountFirst = held || step >= 1;
        final noIcon = held || step >= 2;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Material(
            key: const ValueKey<String>('cash-collect-sheet'),
            color: Colors.white,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: KeyedSubtree(
                      key: viewKey,
                      child: SingleChildScrollView(
                        key: const ValueKey<String>('cash-collect-scroll'),
                        padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 36,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDADDDB),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (amountFirst && showCase) ...[
                              KeyedSubtree(
                                key: caseKey,
                                child: _cashCase(
                                  amount,
                                  held: held,
                                  noIcon: noIcon,
                                ),
                              ),
                              const SizedBox(height: 16),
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
                              const SizedBox(height: 14),
                            ],
                            _wholeWordsText(
                              paidByCard
                                  ? collectNothingText(PaidInApp.of(tripId))
                                  : driverText(DriverTexts.tripCollectCash),
                              key: const ValueKey<String>('cash-collect-title'),
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 24,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              paidByCard
                                  ? collectNothingSubText(PaidInApp.of(tripId))
                                  : moveraCredit != null && !_ended
                                  ? tr.creditCollectLine(
                                      amount,
                                      moveraCredit!.formatted,
                                    )
                                  : riderEnded
                                  ? tr.g8RiderEndedCollect(amount)
                                  : driverEnded
                                  ? tr.driverEndedEarlyCollect
                                  : first.isEmpty
                                  ? tr.takeCashBeforeYouFinish
                                  : tr.takeCashFromFirstBeforeYou(first),
                              key: const ValueKey<String>(
                                'cash-collect-subtitle',
                              ),
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 14,
                                height: 1.45,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (earlyEndNote != null || recalculated) ...[
                              _recalculatedNotice(),
                              const SizedBox(height: 14),
                            ],
                            if (showCase && !amountFirst)
                              KeyedSubtree(
                                key: caseKey,
                                child: _cashCase(amount),
                              ),
                            if (offline) ...[
                              const SizedBox(height: 12),
                              _offlineChip(),
                            ],
                            if (moveraCredit != null && !paidByCard) ...[
                              const SizedBox(height: 14),
                              _creditCard(amount, moveraCredit!),
                            ],
                            // Live: the share and the cash always; the line
                            // with Movera only with the server's number.
                            if (showEarnings &&
                                (balance != null ||
                                    (_live ?? LiveDriverServices.active))) ...[
                              const SizedBox(height: 14),
                              _balanceCard(balance),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  // The buttons stay pinned under the scrolling content.
                  _heldAt(
                    held,
                    Container(
                      padding: const EdgeInsets.fromLTRB(22, 12, 22, 0),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: _line)),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 54),
                            child: FilledButton(
                              key: const ValueKey<String>('cash-complete-ride'),
                              onPressed: () => popOwned(context, true),
                              style: FilledButton.styleFrom(
                                elevation: 0,
                                backgroundColor: _ink,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(
                                _finishLabel,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (!_ended)
                            TextButton(
                              key: const ValueKey<String>('cash-not-yet'),
                              onPressed: () => popOwned(context, false),
                              child: Text(
                                tr.notYet,
                                style: const TextStyle(
                                  color: _ink,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
  Widget _recalculatedNotice() {
    final lines = (earlyEndNote ?? tr.cashPriceRecalculatedEarlyEnd)
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .toList();
    final repriced = lines.remove(tr.g8PricedForDriven);
    const noteStyle = TextStyle(
      color: _noteInk,
      fontSize: 13,
      height: 1.45,
      fontWeight: FontWeight.w600,
    );
    return Container(
      key: const ValueKey<String>('cash-price-recalculated'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lines.isNotEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.info_outline,
                    key: ValueKey<String>('cash-note-info-icon'),
                    size: 15,
                    color: _muted,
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
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.autorenew,
                    key: ValueKey<String>('cash-recalc-icon'),
                    size: 15,
                    color: _muted,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    tr.cashPriceRecalculated,
                    style: noteStyle.copyWith(
                      color: _muted,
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

  /// The "case": the cash to take, big and clear.
  Widget _cashCase(String amount, {bool held = false, bool noIcon = false}) {
    return _heldAt(
      held,
      Semantics(
        label: tr.collectAmountInCash(amount),
        container: true,
        excludeSemantics: true,
        // R10-3: a light grey tray pressed into the sheet: inner shadow at
        // the top/left, soft light at the bottom, no outer drop shadow.
        child: CustomPaint(
          key: const ValueKey<String>('cash-collect-case'),
          foregroundPainter: const _InsetTrayPainter(radius: 20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFECEEEF), Color(0xFFF1F2F3)],
              ),
            ),
            child: Column(
              children: [
                if (!noIcon) ...[
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: SvgPicture.asset(
                      AppAssets.solarWadOfMoney,
                      width: 24,
                      height: 24,
                      colorFilter: const ColorFilter.mode(
                        _ink,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Text(
                  tr.collect,
                  style: TextStyle(
                    color: _greyInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    key: const ValueKey<String>('cash-collect-amount'),
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 46,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.5,
                    ),
                  ),
                ),
                Text(
                  tr.inCash,
                  style: TextStyle(
                    color: _greyInk,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// v0.18.209: "Offline · amount fixed at trip start".
  Widget _offlineChip() => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      key: const ValueKey<String>('cash-collect-offline'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F2F3),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 15, color: _muted),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              tr.creditOfflineFixed,
              style: const TextStyle(
                color: _ink,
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
  Widget _creditCard(String collected, Money credit) {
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
      Color color = _ink,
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
                  color: color,
                  fontSize: 14.5,
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      key: const ValueKey<String>('cash-collect-credit'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (addsUp) ...[
          row(tr.creditReceiptFare, total.formatted, strong: true),
          const Divider(height: 1, color: _line),
        ],
        row(tr.creditPromotionLine, '−${credit.formatted}', color: _due),
        const Divider(height: 1, color: _line),
        if (addsUp && wallet != null && wallet.minorUnits > 0) ...[
          row(tr.creditWalletPart, '−${wallet.formatted}'),
          const Divider(height: 1, color: _line),
        ],
        row(tr.creditReceiptPaidToDriver, collected, strong: true),
        const Divider(height: 1, color: _line),
        row(tr.creditYouEarn, _short(fare)),
        const SizedBox(height: 4),
        Text(
          [
            if (trip != null && trip.isNotEmpty)
              '${tr.creditLedgerLine(trip)}.',
            tr.creditPaidInWeeklyPayout(credit.formatted),
          ].join(' '),
          key: const ValueKey<String>('cash-collect-credit-note'),
          style: const TextStyle(
            color: _muted,
            fontSize: 13,
            height: 1.4,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  /// The driver's earnings, the cash, and what is owed by or to Movera
  /// (R8-4).
  Widget _balanceCard(CashBalance? balance) {
    final color = balance == null
        ? _ink
        : balance.driverOwesMovera
        ? _owe
        : balance.moveraOwesDriver
        ? _due
        : _ink;
    return Container(
      key: const ValueKey<String>('cash-collect-balance'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(
        children: [
          _row(tr.g8YourShare, _short(fare), strong: true),
          for (final line in breakdown)
            if (breakdown.length > 1 || line.code != 'trip')
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 10),
                child: _row(line.label, line.amount.formatted),
              ),
          const SizedBox(height: 8),
          _row(tr.cashFromRider, _short(cash)),
          if (balance != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: _line),
            ),
            _row(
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
                style: const TextStyle(
                  color: _muted,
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

  Widget _row(String label, String value, {Color? color, bool strong = false}) {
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
                color: strong ? color ?? _ink : _muted,
                fontSize: 13.5,
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color ?? _ink,
              fontSize: strong ? 15 : 13.5,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// R10-3: Flutter has no inset BoxShadow, so the tray's inner shadow is
/// painted over its fill: blurred ink rings offset down/right (soft shadow
/// on the top/left edge) and a white ring offset up/left (highlight on the
/// bottom/right edge), all clipped to the tray; no outer shadow.
class _InsetTrayPainter extends CustomPainter {
  const _InsetTrayPainter({required this.radius});

  final double radius;

  /// The top-left inner shadow: the sheet's ink at 9 % (no blue).
  static const Color shadowColor = Color(0x1712201C);

  void _ring(Canvas canvas, RRect tray, Offset offset, Paint paint) {
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(tray.outerRect.inflate(24))
      ..addRRect(tray.shift(offset));
    canvas.drawPath(ring, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final tray = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.save();
    canvas.clipRRect(tray);
    _ring(
      canvas,
      tray,
      const Offset(3, 3),
      Paint()
        ..color = shadowColor
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    _ring(
      canvas,
      tray,
      const Offset(1, 1),
      Paint()
        ..color = const Color(0xFF12201C).withValues(alpha: 0.06)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1),
    );
    _ring(
      canvas,
      tray,
      const Offset(-3, -3),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.95)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InsetTrayPainter oldDelegate) =>
      oldDelegate.radius != radius;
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
/// the sheet is built again with the amount first (step 1), and where that
/// is still not enough, also without the box's icon (step 2).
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
    if (!mounted || _step >= 2 || widget.always) return;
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
    if (_step < 2 && !widget.always) {
      WidgetsBinding.instance.addPostFrameCallback(_measure);
    }
    return widget.builder(context, _step, _case, _view);
  }
}
