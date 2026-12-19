import 'package:flutter/material.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/account/fleet_seller_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/widgets/owned_route_exit.dart';

/// Contract v0.18.226 P1b (contract.json#sellerDetails.apps.driver; step
/// 2G, owner 2026-12-17: Movera records these from the company's
/// documents): My fleet › Company details, READ-ONLY for the owner and the
/// members — the address, the VAT answer, the VAT number and the day the
/// answer applies from, then "contact Movera to change". No field, no Save.
class FleetSellerDetailsScreen extends StatefulWidget {
  const FleetSellerDetailsScreen({super.key, required this.account});

  final DriverAccountSession account;

  @override
  State<FleetSellerDetailsScreen> createState() =>
      _FleetSellerDetailsScreenState();
}

class _FleetSellerDetailsScreenState extends State<FleetSellerDetailsScreen> {
  Fleet? _fleet;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final view = await widget.account.repository.fleet();
      if (!mounted) return;
      setState(() {
        _fleet = view?.fleet;
        _error = view == null ? tr.startCompanyFailed : null;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = accountErrorMessage(
            error,
            fallback: tr.startCompanyFailed,
          ),
        );
      }
    }
  }

  Widget _row(String label, String value, String key) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AccountStyle.label()),
        const SizedBox(height: 4),
        Text(value, key: ValueKey(key), style: AccountStyle.rowTitle()),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final fleet = _fleet;
    final address = (fleet?.address ?? '').trim();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AccountStyle.appBar(
        context,
        tr.sellerTitle,
        onBack: () => maybePopOwned(context),
      ),
      body: SafeArea(
        child: fleet == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(20),
                        child: AccountErrorLine(_error!),
                      ),
              )
            : SingleChildScrollView(
                key: const ValueKey('seller-details'),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(tr.sellerWhyNeeded, style: AccountStyle.body()),
                    const SizedBox(height: 20),
                    _row(
                      tr.sellerAddress,
                      address.isEmpty ? '—' : address,
                      'seller-address',
                    ),
                    _row(
                      tr.sellerVatRegistered,
                      vatAnswerText(fleet.vatRegistered),
                      'seller-vat-answer',
                    ),
                    if (fleet.vatRegistered == true &&
                        (fleet.vatNumber ?? '').isNotEmpty)
                      _row(
                        tr.sellerVatNumber,
                        fleet.vatNumber!,
                        'seller-vat-number',
                      ),
                    if (fleet.vatRegisteredFrom != null)
                      _row(
                        tr.sellerVatRegisteredFrom,
                        fleet.vatRegisteredFrom!,
                        'seller-vat-from',
                      ),
                    const SizedBox(height: 4),
                    Text(
                      tr.sellerAskMovera,
                      key: const ValueKey('seller-ask-movera'),
                      style: AccountStyle.hint(),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
