import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/payments/payment_error_text.dart';
import 'package:movera/core/payments/stripe_sheet.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// Contract v0.18.139 `driverPayRequest.driver` (owner 2026-11-20 "ask
/// driver monthly to pay how much due to Movera, so adding notification and
/// push screen with link to pay", "Link sumup for exp"; TEMPORARY): what the
/// driver owes Movera now, a reference, and — while his country's monthly
/// pay request is on — a button that opens the admin's payment link.
///
/// Money rules: the amount is the server's (`GET /driver/pay-movera`, the
/// same number as the wallet's "You owe Movera"); the link is opened as it
/// is, the app adds no amount to it (a payment link may be generic), so the
/// screen shows the amount and the reference to enter there; the payment is
/// confirmed by Movera by hand, so nothing changes here until then.
class PayMoveraScreen extends StatefulWidget {
  const PayMoveraScreen({
    super.key,
    this.load,
    this.openLink,
    this.startCard,
    this.presentCard,
  });

  /// Reads the screen's numbers; default: the live server.
  final Future<PayMovera> Function()? load;

  /// Opens the payment link in the browser; default: url_launcher.
  final Future<bool> Function(Uri link)? openLink;

  /// DRAFT (driverPayRequest.stripe): POST /driver/pay-movera/pay; default: the live server.
  final Future<StripeDriverPayment> Function()? startCard;

  /// Shows the Stripe PaymentSheet; default: flutter_stripe. true = paid on the phone.
  final Future<bool> Function(StripeDriverPayment intent)? presentCard;

  @override
  State<PayMoveraScreen> createState() => _PayMoveraScreenState();
}

class _PayMoveraScreenState extends State<PayMoveraScreen> {
  late Future<PayMovera> _view = _load();

  Future<PayMovera> _load() {
    final load = widget.load;
    if (load != null) return load();
    final live = LiveDriverServices.instance;
    if (live == null) {
      return Future<PayMovera>.error(StateError('no live server'));
    }
    return live.earnings.payMovera();
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr.payMoveraCopied)));
  }

  bool _busy = false;

  void _say(String key, String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(key: ValueKey<String>(key), content: Text(text)));
  }

  /// DRAFT (owner 2026-11-20 "Stripe ... (2) the DRIVER paying his monthly
  /// invoice"): the server's PaymentIntent, the Stripe sheet, then the
  /// screen reads the server again: paid only when the server's owed drops.
  /// After a sheet said paid: the owed amount it paid, until the server's
  /// owed drops below it (webhook lag). The button stays off meanwhile.
  int? _awaitingBelow;

  Future<void> _payByCard(PayMovera shown) async {
    if (_busy) return;
    setState(() => _busy = true);
    var sheetPaid = false;
    try {
      final live = LiveDriverServices.instance;
      final intent =
          await (widget.startCard ??
              () => live!.earnings.startStripePayment())();
      // Review SHOULD 4: the sheet only for the amount the screen shows; a
      // changed owed reloads the screen instead.
      if (intent.amount.minorUnits != shown.owedToMovera.minorUnits ||
          intent.amount.currency != shown.owedToMovera.currency) {
        setState(() {
          _view = _load();
        });
        _say('pay-movera-card-outcome', tr.payMoveraAmountChanged);
        return;
      }
      sheetPaid =
          await (widget.presentCard ??
              (i) => presentStripeSheet(
                clientSecret: i.clientSecret,
                publishableKey: i.publishableKey,
              ))(intent);
      if (!sheetPaid) return;
      _awaitingBelow = intent.amount.minorUnits;
      final next = _load();
      setState(() {
        _view = next;
      });
      final view = await next;
      final done = view.owedToMovera.minorUnits < intent.amount.minorUnits;
      if (done) _awaitingBelow = null;
      _say(
        'pay-movera-card-outcome',
        done ? tr.payMoveraCardPaid : tr.payMoveraCardChecking,
      );
    } catch (error) {
      // Review MUST 1: the sheet said paid but the reload failed: checking.
      // Fable 2 (cardPayments.errorTexts): a refusal with a known reason
      // (503 payments_unavailable) says its text in the driver's language.
      _say(
        'pay-movera-card-outcome',
        sheetPaid
            ? tr.payMoveraCardChecking
            : paymentErrorTextOf(error) ?? tr.payMoveraCardFailed,
      );
      // Nothing is owed any more: the old amount and its button go.
      if (mounted && error is ApiError && error.detail == 'nothing_owed') {
        setState(() {
          _view = _load();
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay(Uri link) async {
    // Job 34: four quick taps open the payment page once.
    final opened = await openSingle(context, () async {
      try {
        return await (widget.openLink ??
            (uri) =>
                launchUrl(uri, mode: LaunchMode.externalApplication))(link);
      } catch (_) {
        return false;
      }
    });
    // null: a tap while the page was being opened; nothing to say.
    if (opened != false || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey<String>('pay-movera-link-failed'),
          content: Text(tr.payMoveraLinkFailed),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => MoveraPage(
    title: tr.payMoveraTitle,
    onBack: () => maybePopOwned(context),
    // wall2 12 has its own room: 16 pt under the header, 12 pt between the
    // hero and the copy rows.
    body: FutureBuilder<PayMovera>(
      future: _view,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final view = snap.data;
        // Everything built (the pay button too, at large text).
        return SingleChildScrollView(
          padding: EdgeInsets.only(
            top: 16.3,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: snap.hasError || view == null ? _failed() : _body(view),
          ),
        );
      },
    ),
  );

  List<Widget> _failed() => [
    MoveraNotice(
      tr.payMoveraUnavailable,
      center: true,
      textKey: const ValueKey<String>('pay-movera-unavailable'),
    ),
    Center(
      child: MoveraTextButton(
        key: const ValueKey<String>('pay-movera-retry'),
        label: tr.retry,
        onTap: () => setState(() {
          _view = _load();
        }),
      ),
    ),
  ];

  List<Widget> _body(PayMovera view) {
    final owes = view.owedToMovera.minorUnits > 0;
    final card = view.canPayByCard;
    final link = !card && view.canPay ? view.payLink : null;
    return [
      MoveraBand(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16.3, 16.3, 16.3, 19.6),
            child: Column(
              children: [
                KeepWordsText(
                  owes ? tr.cashYouOweMovera : tr.cashSettled,
                  textKey: const ValueKey<String>('pay-movera-label'),
                  textAlign: TextAlign.center,
                  style: MoveraPageText.style(
                    15,
                    line: 19.6,
                    color: MoveraTokens.of(context).textSecond,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    view.owedToMovera.formatted,
                    key: const ValueKey<String>('pay-movera-amount'),
                    maxLines: 1,
                    style: MoveraPageText.style(
                      32.6,
                      weight: FontWeight.w700,
                      line: 40,
                      spacing: -.7,
                      color: owes
                          ? MoveraTokens.of(context).danger
                          : MoveraTokens.of(context).text,
                    ),
                  ),
                ),
                if (owes && link == null && !card)
                  KeepWordsText(
                    tr.settledInYourNextPayout2,
                    textKey: const ValueKey<String>('pay-movera-settles'),
                    textAlign: TextAlign.center,
                    style: MoveraPageText.second.copyWith(
                      color: MoveraTokens.of(context).textSecond,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      if (owes) ...[
        const SizedBox(height: 16.3),
        MoveraBand(
          separator: MoveraSeparator.full,
          children: [
            _copyRow(
              'amount',
              tr.payMoveraAmountToPay,
              view.owedToMovera.formatted,
            ),
            _copyRow('reference', tr.payMoveraReference, view.reference),
          ],
        ),
      ],
      if (card) ...[
        const SizedBox(height: 15),
        MoveraInset(
          child: MoveraButton(
            key: const ValueKey<String>('pay-movera-card-button'),
            label: tr.payMoveraPayByCard(view.owedToMovera.formatted),
            onTap:
                _busy ||
                    (_awaitingBelow != null &&
                        view.owedToMovera.minorUnits >= _awaitingBelow!)
                ? null
                : () => _payByCard(view),
          ),
        ),
      ],
      if (link != null) ...[
        const SizedBox(height: 15),
        MoveraInset(
          child: KeepWordsText(
            tr.payMoveraHowTo,
            textKey: const ValueKey<String>('pay-movera-how-to'),
            style: MoveraPageText.style(
              13.7,
              color: MoveraTokens.of(context).text,
              line: 18.2,
            ),
          ),
        ),
        const SizedBox(height: 12),
        MoveraInset(
          child: MoveraButton(
            key: const ValueKey<String>('pay-movera-button'),
            label: tr.payMoveraTitle,
            onTap: () => _pay(link),
          ),
        ),
        const SizedBox(height: 9.5),
        MoveraNotice(
          tr.payMoveraConfirmNote,
          textKey: const ValueKey<String>('pay-movera-confirm-note'),
        ),
      ],
    ];
  }

  /// "Amount to pay / 238,40 kr  Copy" (wall2 12): the value can be
  /// selected, Copy puts it on the clipboard.
  Widget _copyRow(String id, String label, String value) {
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KeepWordsText(
          label,
          style: MoveraPageText.second.copyWith(
            color: MoveraTokens.of(context).textSecond,
          ),
        ),
        SelectableText(
          value,
          key: ValueKey<String>('pay-movera-$id'),
          style: MoveraPageText.style(
            15,
            color: MoveraTokens.of(context).text,
            line: 19.6,
          ),
        ),
      ],
    );
    final copy = MoveraTextButton(
      key: ValueKey<String>('pay-movera-copy-$id'),
      label: tr.payMoveraCopy,
      onTap: () => _copy(value),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(15.64, 9.8, 4, 9.8),
      // From text 1.6 Copy stands under the value, so no word breaks.
      child: isLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [words, copy],
            )
          : Row(
              children: [
                Expanded(child: words),
                copy,
              ],
            ),
    );
  }
}
