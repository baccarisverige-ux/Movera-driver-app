import 'package:flutter/material.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/contracts/zone_settings.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/payments/payment_error_text.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/presentation/driver/my%20bank/payout_bank_hold_line.dart';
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
  static const Color _ink = Color(0xFF252E3A);
  static const Color _muted = Color(0xFF7D898F);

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

  Widget _fleetText() => Text(
    tr.payErrPayoutGoesToFleet,
    key: const ValueKey<String>('payout-goes-to-fleet'),
    style: const TextStyle(color: _ink, fontSize: 16, height: 1.4),
  );

  Widget _title(String text, {Key? key}) => Text(
    text,
    key: key,
    style: const TextStyle(
      color: _ink,
      fontSize: 18,
      fontWeight: FontWeight.w800,
    ),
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
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final account = snap.data;
        if (snap.hasError || account == null) {
          return Text(
            tr.payoutLoadFailed,
            key: const ValueKey<String>('payout-load-failed'),
            style: const TextStyle(color: _muted, height: 1.4),
          );
        }
        // The profile already on the phone: his payouts go to his fleet.
        // Then no promise of his money and no button: the server refuses a
        // bank from him (row L-FLEET-ADD-BANK).
        final toFleet = payoutToFleetText(context);
        final pause = account.pause;
        final fleetLines = [
          if (toFleet != null) ...[
            _title(toFleet, key: const ValueKey<String>('payout-to-fleet')),
            const SizedBox(height: 8),
            _fleetText(),
          ],
          if (pause != null) ...[
            if (toFleet != null) const SizedBox(height: 12),
            PayoutPauseLine(pause: pause),
          ],
        ];
        if (!account.needsBank) {
          final next = account.nextPayoutAt;
          return Column(
            key: const ValueKey<String>('payout-active'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (fleetLines.isEmpty)
                _title(tr.payoutActiveTitle)
              else
                ...fleetLines,
              // v0.18.226 (payoutHold.bankChange): a bank change pause runs.
              if (account.bankHold != null && pause == null) ...[
                const SizedBox(height: 8),
                PayoutBankHoldLine(hold: account.bankHold!),
              ] else if (next != null && fleetLines.isEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  tr.payoutNextPayout(DriverDates.dayMonthYear(next.toLocal())),
                  style: const TextStyle(color: _muted, height: 1.4),
                ),
              ],
            ],
          );
        }
        if (_cashOnly(account)) {
          return Text(
            tr.payErrPayoutCountryNotSupported,
            key: const ValueKey<String>('payout-country-not-supported'),
            style: const TextStyle(color: _ink, fontSize: 16, height: 1.4),
          );
        }
        if (_fleetRefused) return _fleetText();
        return Column(
          key: const ValueKey<String>('payout-add-bank'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (fleetLines.isNotEmpty)
              ...fleetLines
            else ...[
              _title(tr.payoutAddBankTitle),
              if (account.heldBalance.minorUnits > 0) ...[
                const SizedBox(height: 8),
                Text(
                  tr.payoutHeldBalance(account.heldBalance.formatted),
                  key: const ValueKey<String>('payout-held'),
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                tr.payoutAddBankBody,
                style: const TextStyle(color: _muted, height: 1.4),
              ),
            ],
            if (toFleet == null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey<String>('payout-add-bank-button'),
                  onPressed: _busy ? null : _addBank,
                  child: Text(
                    account.status == PayoutAccountStatus.pending
                        ? tr.payoutFinishBankButton
                        : tr.payoutAddBankButton,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
