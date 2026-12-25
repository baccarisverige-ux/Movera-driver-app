import 'package:flutter/material.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/contracts/zone_settings.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/payments/payment_error_text.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/my%20bank/payout_bank_hold_line.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:url_launcher/url_launcher.dart';

/// Contract v0.18.223 `cardPayments.driverApp` (owner 2026-12-14 "When
/// driver add bank he get all old payment"): on My bank, "Add bank to get
/// paid" with the card-ride money kept for him, and a button that opens
/// Stripe's own page (Connect Express) in the browser. The amount is the
/// server's only (`GET /driver/payout-account`); a failed read shows an
/// error, never a made-up amount.
///
/// Fable 2 payment review (`cardPayments.driverPayoutCountries`,
/// `errorTexts`): a driver of a cash-only country (Tunisia) is never offered
/// Stripe onboarding; a refused link shows the text of the server's reason
/// in the driver's language (`payout_country_not_supported`,
/// `payout_onboarding_unavailable`), never a generic error.
class PayoutAccountCard extends StatefulWidget {
  const PayoutAccountCard({
    super.key,
    this.load,
    this.makeLink,
    this.openLink,
    this.country,
  });

  /// Reads the account; default: the live server.
  final Future<DriverPayoutAccount> Function()? load;

  /// Makes the Stripe onboarding link; default: the live server.
  final Future<PayoutOnboardingLink> Function()? makeLink;

  /// Opens the link in the browser; default: url_launcher.
  final Future<bool> Function(Uri link)? openLink;

  /// The driver's country (ISO), when known; else the country of the
  /// server's held-balance currency (TND = Tunisia).
  final String? country;

  @override
  State<PayoutAccountCard> createState() => _PayoutAccountCardState();
}

class _PayoutAccountCardState extends State<PayoutAccountCard> {
  late Future<DriverPayoutAccount> _view = _load();
  bool _busy = false;

  /// Back from Stripe's onboarding (the browser) the app resumes: the
  /// account is read again so the new status shows (pending → active).
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () {
      if (!mounted) return;
      setState(() {
        _view = _load();
      });
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// The server answered 409 `payout_country_not_supported`.
  bool _countryRefused = false;

  /// The server answered 409 `payout_goes_to_company`.
  bool _fleetRefused = false;

  Widget _fleetText() => _sentence(
    tr.payErrPayoutGoesToFleet,
    key: const ValueKey<String>('payout-goes-to-fleet'),
  );

  /// A sentence inside the band (wban1).
  static Widget _sentence(String text, {Key? key, bool grey = false}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(15.64, 11.7, 15.64, 11.7),
        child: KeepWordsText(
          text,
          textKey: key,
          style: MoveraPageText.style(
            grey ? 14.3 : 15.6,
            line: grey ? 20.5 : 20.2,
            color: grey ? MoveraPageColors.second : MoveraPageColors.ink,
          ),
        ),
      );

  /// The band's first row: its icon and the bold title (wban1).
  static Widget _titleRow(String text, Widget icon, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.fromLTRB(15.64, 15.6, 15.64, 15.6),
    child: Row(
      children: [
        SizedBox(width: 27.4, child: icon),
        const SizedBox(width: 15.6),
        Expanded(
          child: Semantics(
            header: true,
            child: KeepWordsText(
              text,
              style: MoveraPageText.style(
                16.9,
                weight: FontWeight.w600,
                line: 22.8,
                spacing: -.2,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// "Waiting for you: {amount}" as the label and the amount beside it
  /// (wban1), the same words; whole when the value is not at the end.
  static Widget _split(
    String Function(String) words,
    String value, {
    Key? key,
  }) {
    const mark = '\u{E000}';
    final whole = words(mark);
    final at = whole.indexOf(mark);
    if (at < 0 || whole.substring(at + mark.length).trim().isNotEmpty) {
      return MoveraValueRow(key: key, label: words(value));
    }
    final label = whole.substring(0, at).replaceFirst(RegExp(r'[\s:]+$'), '');
    return MoveraValueRow(key: key, label: label, value: value);
  }

  /// "Waiting for you: {amount}": the server's own sum.
  static Widget _waiting(DriverPayoutAccount account) => _split(
    tr.payoutHeldBalance,
    account.heldBalance.formatted,
    key: const ValueKey<String>('payout-held'),
  );

  bool _cashOnly(DriverPayoutAccount account) =>
      _countryRefused ||
      isCashOnlyCountry(
        widget.country ?? ZoneDefaults.countryOf(account.heldBalance.currency),
      );

  Future<DriverPayoutAccount> _load() {
    final load = widget.load;
    if (load != null) return load();
    final live = LiveDriverServices.instance;
    if (live == null) {
      return Future<DriverPayoutAccount>.error(StateError('no live server'));
    }
    return live.earnings.payoutAccount();
  }

  Future<void> _addBank() async {
    if (_busy) return;
    setState(() => _busy = true);
    var opened = false;
    String? refused;
    try {
      final make =
          widget.makeLink ??
          () {
            final live = LiveDriverServices.instance;
            if (live == null) throw StateError('no live server');
            return live.earnings.payoutOnboardingLink();
          };
      final link = await make();
      final open =
          widget.openLink ??
          (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
      opened = await open(link.url);
    } catch (error) {
      opened = false;
      refused = paymentErrorTextOf(error);
      if (error is ApiError && error.detail == 'payout_country_not_supported') {
        _countryRefused = true;
      }
      if (error is ApiError && error.detail == payoutGoesToFleet) {
        _fleetRefused = true;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      // Back from Stripe: read again (the status may have changed).
      if (opened) _view = _load();
    });
    // The fleet's text stands on the card itself.
    if (!opened && !_fleetRefused) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: ValueKey<String>(
              refused != null ? 'payout-link-refused' : 'payout-link-failed',
            ),
            content: Text(refused ?? tr.payoutLinkFailed),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DriverPayoutAccount>(
      future: _view,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final account = snap.data;
        if (snap.hasError || account == null) {
          return MoveraNotice(
            tr.payoutLoadFailed,
            textKey: const ValueKey<String>('payout-load-failed'),
          );
        }
        // The profile already on the phone: his payouts go to his fleet.
        // Then no promise of his money and no button: the server refuses a
        // bank from him (row L-FLEET-ADD-BANK).
        final toFleet = payoutToFleetText(context);
        final pause = account.pause;
        final fleetLines = <Widget>[
          if (toFleet != null) ...[
            _titleRow(
              toFleet,
              const MoveraPageIcon(MoveraIcon.card),
              key: const ValueKey<String>('payout-to-fleet'),
            ),
            _fleetText(),
          ],
          if (pause != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(15.64, 9.8, 15.64, 11.7),
              child: PayoutPauseLine(pause: pause),
            ),
        ];
        if (!account.needsBank) {
          final next = account.nextPayoutAt;
          return MoveraBand(
            key: const ValueKey<String>('payout-active'),
            separator: MoveraSeparator.text,
            children: [
              if (fleetLines.isEmpty)
                _titleRow(
                  tr.payoutActiveTitle,
                  const MoveraPageIcon(
                    MoveraIcon.checkCircle,
                    color: MoveraPageColors.green,
                  ),
                )
              else
                ...fleetLines,
              // v0.18.226 (payoutHold.bankChange): a bank change pause runs.
              if (account.bankHold != null && pause == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(15.64, 9.8, 15.64, 11.7),
                  child: PayoutBankHoldLine(hold: account.bankHold!),
                )
              else if (next != null && fleetLines.isEmpty)
                _split(
                  tr.payoutNextPayout,
                  DriverDates.dayMonthYear(next.toLocal()),
                ),
              // Owner 2026-12-25: "the driver sees the sum that waits, not
              // 0". Never beside a fleet or pause sentence: that money may
              // go to the fleet.
              if (fleetLines.isEmpty && account.heldBalance.minorUnits > 0)
                _waiting(account),
            ],
          );
        }
        if (_cashOnly(account)) {
          return MoveraBand(
            children: [
              _sentence(
                tr.payErrPayoutCountryNotSupported,
                key: const ValueKey<String>('payout-country-not-supported'),
              ),
            ],
          );
        }
        if (_fleetRefused) return MoveraBand(children: [_fleetText()]);
        return Column(
          key: const ValueKey<String>('payout-add-bank'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MoveraBand(
              separator: MoveraSeparator.text,
              children: [
                if (fleetLines.isNotEmpty)
                  ...fleetLines
                else ...[
                  _titleRow(
                    tr.payoutAddBankTitle,
                    const MoveraPageIcon(MoveraIcon.card),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (account.heldBalance.minorUnits > 0) _waiting(account),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          15.64,
                          account.heldBalance.minorUnits > 0 ? 0 : 11.7,
                          15.64,
                          17,
                        ),
                        child: KeepWordsText(
                          tr.payoutAddBankBody,
                          style: MoveraPageText.style(
                            14.3,
                            line: 20.5,
                            color: MoveraPageColors.second,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
            if (toFleet == null) ...[
              const SizedBox(height: 18.6),
              MoveraInset(
                child: MoveraButton(
                  key: const ValueKey<String>('payout-add-bank-button'),
                  label: account.status == PayoutAccountStatus.pending
                      ? tr.payoutFinishBankButton
                      : tr.payoutAddBankButton,
                  onTap: _busy ? null : _addBank,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
