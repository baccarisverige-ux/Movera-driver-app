import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/live/trip_finish.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/live/payout_breakdown.dart';
import 'package:movera/core/payments/stripe_keys.dart';
import 'package:movera/core/payout/bank_details.dart';
import 'package:movera/core/payout/payout_account.dart';

/// `GET /driver/earnings?period=day` (contract `EarningsReport`): today's
/// earnings as the server counts them, in the zone's currency. A live
/// build shows these, not a sum of the trips this device happens to hold
/// (audit Phase 1 R3: zero on a new device, always "kr").
class LiveEarnings {
  LiveEarnings({required ApiClient api}) : _api = api;

  final ApiClient _api;

  static const path = '/api/v1/driver/earnings';

  /// Today's `net`, or null when the server could not say.
  Future<Money?> today({DateTime? now}) async {
    try {
      final report = await _api.get('$path?period=day');
      return todayOf(report, now ?? DateTime.now());
    } catch (error) {
      DriverLog.warn('earnings not read: $error', name: 'live');
      return null;
    }
  }

  /// This week's `net` (audit 2026-11-01: the wallet's balance on live);
  /// throws when the server could not answer, null when nothing is earned.
  Future<Money?> thisWeek({DateTime? now}) async => (await week(now: now)).net;

  /// Contract v0.18.14 `deepFix1.earnings`: this week's report in one
  /// [currency] (`?currency=SEK|EUR`; the server's default without it:
  /// the currency of the driver's first zone) with every currency he
  /// earned in, for a kr / € switch. Throws when the server could not
  /// answer.
  Future<EarningsWeek> week({String? currency, DateTime? now}) async {
    final query = currency == null
        ? 'period=week'
        : 'period=week&currency=${Uri.encodeQueryComponent(currency)}';
    final report = await _api.get('$path?$query');
    return EarningsWeek.of(report, now ?? DateTime.now());
  }

  /// G28 step 1: the totals of [from]..[to] (instants, sent in UTC) as
  /// the server counts them, `GET /driver/earnings?period=day&from&to`
  /// summed over its day periods, in one [currency] (null: the server's
  /// default). Throws when the server could not answer.
  ///
  /// A range that ends now leaves [to] out: the server then counts up to
  /// its own now, included (a phone clock behind the server's would cut
  /// off a trip just finished, as it counts `at < to`).
  Future<EarningsTotals> range({
    required DateTime from,
    DateTime? to,
    String? currency,
  }) async {
    final query = [
      'period=day',
      'from=${Uri.encodeQueryComponent(from.toUtc().toIso8601String())}',
      if (to != null)
        'to=${Uri.encodeQueryComponent(to.toUtc().toIso8601String())}',
      if (currency != null) 'currency=${Uri.encodeQueryComponent(currency)}',
    ].join('&');
    final report = await _api.get('$path?$query');
    return EarningsTotals.of(report);
  }

  /// `GET /driver/payouts` (newest first): the driver's own payouts.
  /// Throws when the server could not answer.
  Future<List<DriverPayout>> payouts({int limit = 10}) async =>
      (await payoutPage(limit: limit)).items;

  /// `GET /driver/payouts` with the page's next payout moment (contract
  /// v0.18.94 `DriverPayoutPage`, job A5). [cursor]: the
  /// [DriverPayoutPage.nextCursor] of the page before, for the older one.
  /// Throws when the server could not answer.
  Future<DriverPayoutPage> payoutPage({int limit = 10, String? cursor}) async {
    final older = cursor == null
        ? ''
        : '&cursor=${Uri.encodeQueryComponent(cursor)}';
    return DriverPayoutPage.of(
      await _api.get('/api/v1/driver/payouts?limit=$limit$older'),
    );
  }

  /// Every waiting week of `GET /driver/payouts`, newest first, from all its
  /// pages, and the next payout moment. Throws when one page failed: a part
  /// is never shown as the whole.
  Future<DriverPayoutPage> waitingPayouts() async {
    final read = <String>{};
    // A week can hold two payouts: a company's and his own.
    final weeks = <(DateTime, String, String?), DriverPayout>{};
    var page = await payoutPage(limit: 50);
    final next = page.nextPayoutLocal;
    while (true) {
      for (final p in page.items) {
        if (!p.paid) {
          weeks[(p.periodStart.toUtc(), p.amount.currency, p.companyId)] ??= p;
        }
      }
      final cursor = page.nextCursor;
      if (cursor == null || !read.add(cursor)) break;
      page = await payoutPage(limit: 50, cursor: cursor);
    }
    return DriverPayoutPage(items: [...weeks.values], nextPayoutLocal: next);
  }

  /// `GET /driver/payouts/week?periodStart=` (DRIVER-WALLET-PAYOUT-DETAILS):
  /// one week of his payouts with its lines. Null when the server has no
  /// payout for that week (404). Throws when the server could not answer.
  /// Contract `weekRead`: [currency] (the week's own, e.g. SEK) picks the
  /// payout when he has payouts of that week in two currencies.
  Future<DriverPayout?> payoutWeek(
    DateTime periodStart, {
    String? currency,
  }) async {
    final start = Uri.encodeQueryComponent(
      periodStart.toUtc().toIso8601String(),
    );
    final cur = currency == null || currency.isEmpty
        ? ''
        : '&currency=${Uri.encodeQueryComponent(currency)}';
    final json = await _api.get(
      '/api/v1/driver/payouts/week?periodStart=$start$cur',
    );
    return DriverPayout.tryParse(json);
  }

  /// `GET /driver/pay-movera` (contract v0.18.139 `driverPayRequest.read`):
  /// what he owes Movera now, the reference and, while his country's
  /// monthly pay request is on, the payment link. Throws when the server
  /// could not answer or the answer cannot be read.
  Future<PayMovera> payMovera() async =>
      PayMovera.of(await _api.get('/api/v1/driver/pay-movera'));

  /// DRAFT (contract driverPayRequest.stripe): a Stripe PaymentIntent for
  /// what he owes now; the app sends no amount (the server's only).
  Future<StripeDriverPayment> startStripePayment() async =>
      StripeDriverPayment.of(
        await _api.post('/api/v1/driver/pay-movera/pay', body: const {}),
      );

  /// `GET /driver/payout-account` (contract v0.18.223 `cardPayments.payout`):
  /// his bank for card rides and the money kept for him. Throws when the
  /// server could not answer or the answer cannot be read.
  Future<DriverPayoutAccount> payoutAccount() async {
    final account = DriverPayoutAccount.of(
      await _api.get('/api/v1/driver/payout-account'),
    );
    lastPayoutAccount.value = account;
    return account;
  }

  /// The last answer of [payoutAccount]: the Wallet under My bank shows the
  /// bank he has just added there, without a call of its own.
  final ValueNotifier<DriverPayoutAccount?> lastPayoutAccount = ValueNotifier(
    null,
  );

  /// `GET /driver/bank-details` (contract `driverBankDetails`): the bank he
  /// typed, masked. Only asked in a zone whose mode is `typed`.
  Future<DriverBankDetails> bankDetails() async => lastBankDetails.value =
      DriverBankDetails.of(await _api.get('/api/v1/driver/bank-details'));

  /// The last answer about his typed bank, for the Wallet under My bank;
  /// null from a save until its answer.
  final ValueNotifier<DriverBankDetails?> lastBankDetails = ValueNotifier(null);

  /// `PUT /driver/bank-details`: the first add and every change. The same
  /// [idempotencyKey] again when the answer of a save was lost. What the bank
  /// is after it says the server's answer, never this phone.
  Future<void> saveBankDetails(
    BankDetailsInput input, {
    required String idempotencyKey,
  }) async {
    lastBankDetails.value = null;
    lastBankDetails.value = DriverBankDetails.of(
      await _api.put(
        '/api/v1/driver/bank-details',
        body: input.toJson(),
        idempotencyKey: idempotencyKey,
      ),
    );
  }

  /// `POST /driver/payout-account/onboarding-link` (v0.18.223): the Stripe
  /// Connect Express link where he adds his bank.
  Future<PayoutOnboardingLink> payoutOnboardingLink() async =>
      PayoutOnboardingLink.of(
        await _api.post(
          '/api/v1/driver/payout-account/onboarding-link',
          body: const {},
        ),
      );

  /// The period holding [now] (else the newest one) of an `EarningsReport`;
  /// null when there is none.
  static Map? periodOf(Map<String, dynamic> report, DateTime now) {
    final periods = report['periods'];
    if (periods is! List || periods.isEmpty) return null;
    for (final period in periods) {
      if (period is! Map) continue;
      final start = DateTime.tryParse('${period['periodStart']}');
      final end = DateTime.tryParse('${period['periodEnd']}');
      if (start != null &&
          end != null &&
          !now.isBefore(start) &&
          now.isBefore(end)) {
        return period;
      }
    }
    return periods.last is Map ? periods.last as Map : null;
  }

  /// The period holding [now] (else the newest one) of an
  /// `EarningsReport`; its `net`. Null when there is none.
  static Money? todayOf(Map<String, dynamic> report, DateTime now) {
    final chosen = periodOf(report, now);
    final net = chosen?['net'];
    if (net is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(net));
    } on FormatException {
      return null;
    }
  }
}

/// The page of `GET /driver/payouts` (contract v0.18.94 `DriverPayoutPage`,
/// job A5 / BQ-M13, owner decisions/driver-g10.md:6): the payouts and when
/// the next one is made.
class DriverPayoutPage {
  const DriverPayoutPage({
    required this.items,
    this.nextPayoutLocal,
    this.nextCursor,
  });

  factory DriverPayoutPage.of(Map<String, dynamic> page) {
    final items = page['items'];
    final next = page['nextCursor'];
    return DriverPayoutPage(
      items: [
        if (items is List)
          for (final item in items)
            if (item is Map)
              ?DriverPayout.tryParse(Map<String, dynamic>.from(item)),
      ],
      nextPayoutLocal: _wallClock(page['nextPayoutLocal']),
      nextCursor: next is String && next.isNotEmpty ? next : null,
    );
  }

  final List<DriverPayout> items;

  /// Where the older page starts; null when there is none.
  final String? nextCursor;

  /// The next payout as wall-clock time in the payout zone
  /// (`nextPayoutLocal`, "2026-11-16T08:00"), held as a UTC [DateTime]
  /// whose fields are that wall clock: shown as it is, never moved to the
  /// phone's time zone, and never shifted by the phone's own summer-time
  /// gap (a phone-local 02:30 on its spring-forward night would read as
  /// 03:30). Null when the server sends none (paused payouts, older server).
  final DateTime? nextPayoutLocal;

  static final _pattern = RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$');

  static DateTime? _wallClock(Object? value) =>
      value is String && _pattern.hasMatch(value)
      ? DateTime.tryParse('$value:00Z')
      : null;
}

/// One payout of `GET /driver/payouts` (contract Payout, driver view).
class DriverPayout {
  const DriverPayout({
    required this.amount,
    required this.paid,
    required this.periodStart,
    required this.periodEnd,
    required this.tripCount,
    this.summary,
    this.moveraParts = const [],
    this.breakdown,
    this.adjustments = const [],
    this.paidAt,
    this.payoutDueLocal,
    this.companyId,
  });

  final Money amount;

  /// Contract `companyPay.payee`: the company this payout is paid to; null
  /// when it is his own (also from an older server, which says nothing).
  final String? companyId;

  /// DRIVER-WALLET-PAYOUT-DETAILS (owner 2026-12-14): the week's lines
  /// (rides, tips, other, cash, debt, Movera's part), null from an older
  /// server (the card then stays as before).
  final PayoutBreakdown? breakdown;

  /// The week's "Övrigt" items (disputes, bonuses, corrections), signed.
  final List<PayoutAdjustment> adjustments;

  /// When the money was sent to his bank (a paid payout).
  final DateTime? paidAt;

  /// When a waiting payout is paid, wall clock in the payout zone
  /// ("2026-12-21T08:00", held like [DriverPayoutPage.nextPayoutLocal]).
  final DateTime? payoutDueLocal;

  /// Contract v0.18.209 `moveraCredit.payoutParts`: each Movera part of
  /// the payout (date and time of the trip end, receipt number, signed
  /// amount: a reversal is its own negative row), as the server sent them;
  /// empty when it sent none (a payout without credits, an older server).
  final List<PayoutMoveraPart> moveraParts;

  /// v0.18.92 (BQ-M22, contract.json#priceDisplay.payoutSummary): the
  /// server's two numbers for this payout, his view; null from an older
  /// server (the card then shows [amount] only). Never worked out here.
  final PayoutSummary? summary;
  final bool paid;
  final DateTime periodStart;
  final DateTime periodEnd;
  final int tripCount;

  /// What he gets from this payout ("To be paid" / "Paid out"), the same
  /// number as the admin's Payments › Payouts "Driver gets": the transfer.
  /// contract.json#driverPayoutDetails.debt: "Payout.amount is not changed
  /// by it (the transfer is Payout.amount - fromLastWeek - held shares)".
  /// So [amount] + `breakdown.debt.amount` when its state is `fromLastWeek`
  /// (negative) + every `adjustments[].amount` whose `adjustmentId` ends
  /// with `_held` (driverPayoutDetails.disputes: the lost-dispute part held
  /// out of this payout's transfer, negative). Other debt states, other
  /// adjustments (already inside [amount]) and other currencies: nothing.
  /// movera-contracts #255 ("Held, sent later"): also minus
  /// `breakdown.held.amount` while its state is `held` (still held out of
  /// the transfer), so "Paid out" matches the bank; once `sent`, nothing.
  Money get toBePaid {
    var minor = amount.minorUnits;
    final debt = breakdown?.debt;
    if (debt != null &&
        debt.state == PayoutDebtState.fromLastWeek &&
        debt.amount.currency == amount.currency) {
      minor -= debt.amount.minorUnits.abs();
    }
    for (final held in adjustments) {
      if (held.id.endsWith('_held') &&
          held.amount.currency == amount.currency) {
        minor -= held.amount.minorUnits.abs();
      }
    }
    final later = breakdown?.held;
    if (later != null &&
        later.state == PayoutHeldState.held &&
        later.amount.currency == amount.currency) {
      minor -= later.amount.minorUnits.abs();
    }
    return Money(minorUnits: minor, currency: amount.currency);
  }

  static DriverPayout? tryParse(Map<String, dynamic> json) {
    final amount = json['amount'];
    final start = DateTime.tryParse('${json['periodStart']}');
    final end = DateTime.tryParse('${json['periodEnd']}');
    if (amount is! Map || start == null || end == null) return null;
    try {
      return DriverPayout(
        amount: Money.fromJson(Map<String, dynamic>.from(amount)),
        paid: json['status'] == 'paid',
        periodStart: start,
        periodEnd: end,
        tripCount: (json['tripCount'] as num?)?.toInt() ?? 0,
        summary: PayoutSummary.tryParse(json['summary']),
        moveraParts: PayoutMoveraPart.parseList(json['moveraParts']),
        breakdown: PayoutBreakdown.tryParse(json['breakdown']),
        adjustments: PayoutAdjustment.parseList(json['adjustments']),
        paidAt: json['paidAt'] is String
            ? DateTime.tryParse(json['paidAt'] as String)
            : null,
        payoutDueLocal: DriverPayoutPage._wallClock(json['payoutDueLocal']),
        companyId: switch (json['payee']) {
          {'kind': 'company', 'fleetId': final String id} => id,
          {'kind': 'company'} => '',
          _ => null,
        },
      );
    } on FormatException {
      return null;
    }
  }
}

/// One row of `Payout.moveraParts` (contract v0.18.209
/// `PayoutMoveraPart`): `{ tripId, endedAt, receiptNumber?, amount }`.
class PayoutMoveraPart {
  const PayoutMoveraPart({
    required this.tripId,
    required this.endedAt,
    required this.amount,
    this.receiptNumber,
  });

  final String tripId;
  final DateTime endedAt;
  final String? receiptNumber;

  /// Signed: the credit (+) or its reversal (−).
  final Money amount;

  /// The rows as sent; a row that is not a valid part is left out.
  static List<PayoutMoveraPart> parseList(Object? raw) => [
    if (raw is List)
      for (final row in raw)
        if (row is Map) ?tryParse(Map<String, dynamic>.from(row)),
  ];

  static PayoutMoveraPart? tryParse(Map<String, dynamic> json) {
    final trip = json['tripId'];
    final ended = DateTime.tryParse('${json['endedAt']}');
    final amount = json['amount'];
    if (trip is! String || trip.isEmpty || ended == null || amount is! Map) {
      return null;
    }
    try {
      return PayoutMoveraPart(
        tripId: trip,
        endedAt: ended,
        receiptNumber: receiptNumberOf(json['receiptNumber']),
        amount: Money.fromJson(Map<String, dynamic>.from(amount)),
      );
    } on FormatException {
      return null;
    }
  }
}

/// `Payout.summary { driverGets, moveraGets }` (contract v0.18.92, owner
/// 2026-11-14 "how much driver get and how much movera get thats all no
/// details"): two amounts, shown as they come.
class PayoutSummary {
  const PayoutSummary({required this.driverGets, required this.moveraGets});

  final Money driverGets;
  final Money moveraGets;

  /// Null when absent or not two valid amounts (never a half summary).
  static PayoutSummary? tryParse(Object? json) {
    if (json is! Map) return null;
    final driver = json['driverGets'];
    final movera = json['moveraGets'];
    if (driver is! Map || movera is! Map) return null;
    try {
      return PayoutSummary(
        driverGets: Money.fromJson(Map<String, dynamic>.from(driver)),
        moveraGets: Money.fromJson(Map<String, dynamic>.from(movera)),
      );
    } on FormatException {
      return null;
    }
  }
}

/// One currency of an `EarningsReport` (contract v0.18.14): its `net` for
/// the period holding now, the report's `currency` and `currencies`.
class EarningsWeek {
  const EarningsWeek({
    this.net,
    this.currency,
    this.currencies = const [],
    this.cashCollected,
    this.moveraBalance,
    this.moveraCredit,
  });

  factory EarningsWeek.of(Map<String, dynamic> report, DateTime now) {
    final listed = report['currencies'];
    final currency = report['currency'] is String
        ? report['currency'] as String
        : null;
    return EarningsWeek(
      net: LiveEarnings.todayOf(report, now),
      cashCollected: _cashOf(report, now, currency),
      moveraCredit: _creditOf(report, now, currency),
      // Only a balance in the report's own currency is shown next to it
      // (never "kr" under the € tab).
      moveraBalance: MoveraBalance.tryParse(
        report['moveraBalance'],
        currency: currency,
      ),
      currency: currency,
      currencies: [
        if (listed is List)
          for (final c in listed)
            if (c is String && c.isNotEmpty) c,
      ],
    );
  }

  final Money? net;
  final String? currency;

  /// Contract v0.18.139 `driverWalletBalance.cash`: the server's
  /// `cashCollected` of the same period as [net]; 0 in the report's
  /// currency when the week has no entry (the server sends no period then);
  /// null when the period carries none (the field is optional) or the
  /// report cannot be read.
  final Money? cashCollected;

  /// Contract v0.18.139 `EarningsReport.moveraBalance`: what he owes Movera
  /// now, or Movera owes him, as the server counts it; null from an older
  /// server. Never worked out here (never net − cash, never a sum of trips).
  final MoveraBalance? moveraBalance;

  /// Contract v0.18.209 `moveraCredit.earnings`: the period's
  /// `EarningsPeriod.moveraCredit` (Σ movera_credit entries, already in
  /// [net]; a reversal makes it negative), in the report's currency; null
  /// when the period has none or from an older server.
  final Money? moveraCredit;

  static Money? _creditOf(
    Map<String, dynamic> report,
    DateTime now,
    String? currency,
  ) {
    final credit = LiveEarnings.periodOf(report, now)?['moveraCredit'];
    if (credit is! Map) return null;
    try {
      final money = Money.fromJson(Map<String, dynamic>.from(credit));
      return money.minorUnits != 0 &&
              (currency == null || money.currency == currency)
          ? money
          : null;
    } on FormatException {
      return null;
    }
  }

  /// Every currency earned in during the range; two or more → the switch.
  final List<String> currencies;

  static Money? _cashOf(
    Map<String, dynamic> report,
    DateTime now,
    String? currency,
  ) {
    final periods = report['periods'];
    if (periods is! List) return null;
    final period = LiveEarnings.periodOf(report, now);
    if (period == null) {
      return periods.isEmpty && currency != null
          ? Money(minorUnits: 0, currency: currency)
          : null;
    }
    final cash = period['cashCollected'];
    if (cash is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(cash));
    } on FormatException {
      return null;
    }
  }
}

/// `EarningsReport.moveraBalance { owedToMovera, moveraOwesYou }` (contract
/// v0.18.139, owner 2026-11-20 "Yes, server + app (Rec.)"): the two sides
/// of the server's one sum, shown as they come.
class MoveraBalance {
  const MoveraBalance({
    required this.owedToMovera,
    required this.moveraOwesYou,
  });

  final Money owedToMovera;
  final Money moveraOwesYou;

  bool get driverOwes => owedToMovera.minorUnits > 0;
  bool get moveraOwes => !driverOwes && moveraOwesYou.minorUnits > 0;

  /// Null when absent or not what the contract promises: two valid amounts
  /// of one currency ([currency] when given: the report's), both 0 or
  /// above and at least one of them 0. A broken answer shows no line at
  /// all, never half a balance or a number that contradicts itself.
  static MoveraBalance? tryParse(Object? json, {String? currency}) {
    if (json is! Map) return null;
    final owed = json['owedToMovera'];
    final owes = json['moveraOwesYou'];
    if (owed is! Map || owes is! Map) return null;
    try {
      final balance = MoveraBalance(
        owedToMovera: Money.fromJson(Map<String, dynamic>.from(owed)),
        moveraOwesYou: Money.fromJson(Map<String, dynamic>.from(owes)),
      );
      final a = balance.owedToMovera, b = balance.moveraOwesYou;
      if (a.minorUnits < 0 || b.minorUnits < 0) return null;
      if (a.minorUnits > 0 && b.minorUnits > 0) return null;
      if (a.currency != b.currency) return null;
      if (currency != null && a.currency != currency) return null;
      return balance;
    } on FormatException {
      return null;
    }
  }
}

/// `DriverPayMovera` of `GET /driver/pay-movera` (contract v0.18.139
/// `driverPayRequest`, owner 2026-11-20: the TEMPORARY monthly pay request).
class PayMovera {
  const PayMovera({
    required this.enabled,
    required this.owedToMovera,
    required this.reference,
    this.payLink,
    this.stripe = false,
  });

  /// Throws [FormatException] when the amount or the reference is missing
  /// (never a screen with a made-up amount).
  factory PayMovera.of(Map<String, dynamic> json) {
    final owed = json['owedToMovera'];
    final reference = json['reference'];
    if (owed is! Map || reference is! String || reference.isEmpty) {
      throw FormatException('pay-movera answer', json);
    }
    final amount = Money.fromJson(Map<String, dynamic>.from(owed));
    // The contract promises 0 or above: a negative amount is a broken
    // answer (the error screen, never "Settled" over a minus number).
    if (amount.minorUnits < 0) {
      throw FormatException('pay-movera amount below 0', json);
    }
    return PayMovera(
      enabled: json['enabled'] == true,
      owedToMovera: amount,
      reference: reference,
      payLink: json['enabled'] == true ? linkOf(json['payLink']) : null,
      stripe: json['enabled'] == true && json['stripe'] == true,
    );
  }

  /// The country's monthly pay request is on.
  final bool enabled;

  /// What he owes Movera now (the server's number).
  final Money owedToMovera;

  /// What he writes on the payment so Movera finds him and the month.
  final String reference;

  /// The admin's payment link, opened as it is; null while off or when it
  /// is not a plain https link (nothing else is ever opened).
  final Uri? payLink;

  /// DRAFT (driverPayRequest.stripe): the Pay button pays by Stripe (card,
  /// Apple Pay) instead of opening the link.
  final bool stripe;

  /// The Stripe Pay button shows only when the server says so and he owes.
  bool get canPayByCard => stripe && owedToMovera.minorUnits > 0;

  /// The Pay button shows only with a link and something to pay.
  bool get canPay => payLink != null && owedToMovera.minorUnits > 0;

  /// A plain https link, as the server's own rule (movera-server
  /// src/drivers/payRequestSetting.ts): "https://" then printable ASCII
  /// only (no white space, control, invisible or look-alike character) and
  /// no backslash (a browser reads it as "/", hiding the real host), at
  /// most 500 characters, a host, and no "user:password@" part: the
  /// address he reads is where it goes.
  static Uri? linkOf(Object? value) {
    if (value is! String || value.length > 500) return null;
    if (!_linkShape.hasMatch(value)) return null;
    final uri = Uri.tryParse(value);
    return uri != null &&
            uri.scheme == 'https' &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? uri
        : null;
  }

  static final RegExp _linkShape = RegExp(r'^https://[\x21-\x5B\x5D-\x7E]+$');
}

/// G28 step 1: an `EarningsReport` summed over all its periods: `net`,
/// `tripCount`, `cashCollected` and `tips` + `fees`, in the report's one
/// currency.
class EarningsTotals {
  const EarningsTotals({
    required this.net,
    required this.tripCount,
    required this.cashCollected,
    this.tipsAndFees,
    this.bonus,
    this.rideCount,
    this.online,
    this.currencies = const [],
  });

  /// Throws [FormatException] when the report or one of its amounts
  /// cannot be read (never a partial sum shown as the truth).
  factory EarningsTotals.of(Map<String, dynamic> report) {
    final currency = report['currency'];
    if (currency is! String) {
      throw FormatException('report currency missing', currency);
    }
    final periods = report['periods'];
    if (periods is! List) throw FormatException('periods missing', periods);
    Money sum(Money total, Object? amount) {
      if (amount == null) return total;
      if (amount is! Map) throw FormatException('amount', amount);
      return total + Money.fromJson(Map<String, dynamic>.from(amount));
    }

    var net = Money(minorUnits: 0, currency: currency);
    var cash = Money(minorUnits: 0, currency: currency);
    Money? tipsAndFees = Money(minorUnits: 0, currency: currency);
    Money? bonus;
    var trips = 0;
    // v0.18.146 `EarningsPeriod.rideCounts` (optional): every ride kind of
    // the period. Known only when every period sends it (and one does).
    int? rides = periods.isEmpty ? null : 0;
    for (final period in periods) {
      if (period is! Map) throw FormatException('period', period);
      net = sum(net, period['net']);
      // v0.18.110 `EarningsPeriod.bonus` (optional): already inside `net`,
      // summed for its own line only, never added to [net] again.
      if (period['bonus'] != null) {
        bonus = sum(
          bonus ?? Money(minorUnits: 0, currency: currency),
          period['bonus'],
        );
      }
      cash = sum(cash, period['cashCollected']);
      // `tips` is required by the contract, `fees` (v0.5.1) optional: a
      // period without `tips` → the sum is not known.
      tipsAndFees = period['tips'] == null || tipsAndFees == null
          ? null
          : sum(sum(tipsAndFees, period['tips']), period['fees']);
      trips += (period['tripCount'] as num?)?.toInt() ?? 0;
      final kinds = _rideCountOf(period['rideCounts']);
      rides = rides == null || kinds == null ? null : rides + kinds;
    }
    final listed = report['currencies'];
    return EarningsTotals(
      net: net,
      tripCount: trips,
      cashCollected: cash,
      tipsAndFees: tipsAndFees,
      bonus: bonus,
      rideCount: rides,
      online: switch (report['onlineSeconds']) {
        final int seconds when seconds >= 0 => Duration(seconds: seconds),
        _ => null,
      },
      currencies: [
        if (listed is List)
          for (final c in listed)
            if (c is String && c.isNotEmpty) c,
      ],
    );
  }

  /// One period's `rideCounts` summed (completed + cancelled + noShow);
  /// null when absent or not readable (never a guessed part).
  static int? _rideCountOf(Object? counts) {
    if (counts is! Map) return null;
    var sum = 0;
    for (final kind in const ['completed', 'cancelled', 'noShow']) {
      final n = counts[kind];
      if (n is! num || n < 0 || n != n.truncate()) return null;
      sum += n.toInt();
    }
    return sum;
  }

  final Money net;
  final int tripCount;

  /// Contract v0.18.146 `driverRideCounts` (owner 2026-11-20 "Must see all
  /// kind"): completed + cancelled + no-show rides over the range, counted
  /// by the server from trips; null from a server before v0.18.146 (the
  /// app then shows [tripCount]).
  final int? rideCount;

  /// Contract `driverOnlineTime`: how long he was online in the whole asked
  /// time, as the server counted it; null when it does not know (the time
  /// began before it counted, or an older server).
  final Duration? online;
  final Money cashCollected;

  /// The driver's tips and his shares of cancel / no-show fees over the
  /// range (both in [net]); null when the report does not give them.
  final Money? tipsAndFees;

  /// BQ-V44 (contract v0.18.110 `EarningsPeriod.bonus`): the trip bonuses
  /// and campaign bonuses over the range, a PART of [net] (the server
  /// counts them in it); null from a server that does not send it.
  final Money? bonus;

  /// Every currency earned in during the range.
  final List<String> currencies;
}

/// DRAFT (contract driverPayRequest.stripe, `StripeDriverPayment`): the
/// PaymentIntent the server made for what he owes now. The server's test or
/// live publishable key (live mode, owner 2026-11-21); any other = refused.
class StripeDriverPayment {
  const StripeDriverPayment({
    required this.amount,
    required this.clientSecret,
    required this.publishableKey,
  });

  factory StripeDriverPayment.of(Map<String, dynamic> json) {
    final amount = json['amount'];
    final secret = json['clientSecret'];
    final key = json['publishableKey'];
    if (amount is! Map ||
        secret is! String ||
        secret.isEmpty ||
        key is! String ||
        !isStripePublishableKey(key)) {
      throw FormatException('pay-movera/pay answer', json);
    }
    return StripeDriverPayment(
      amount: Money.fromJson(Map<String, dynamic>.from(amount)),
      clientSecret: secret,
      publishableKey: key,
    );
  }

  final Money amount;
  final String clientSecret;
  final String publishableKey;
}
