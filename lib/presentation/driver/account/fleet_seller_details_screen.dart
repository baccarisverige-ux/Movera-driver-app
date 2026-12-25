import 'package:flutter/material.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/account/fleet_seller_details.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/widgets/movera_page.dart';

/// Contract v0.18.226 P1b (contract.json#sellerDetails.apps.driver; step
/// 2G, owner 2026-12-17: Movera records these from the company's
/// documents): My fleet › Company details, READ-ONLY for the owner and the
/// members — the address, the VAT answer, the VAT number and the day the
/// answer applies from, then "contact Movera to change". No field, no Save.
/// The first sentence is the reader's own: the owner's company sells the
/// rides (whyNeeded), a member's rides are sold by his fleet (fromFleet).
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

  Widget _row(String label, String value, String key) => MoveraFieldRow(
    key: ValueKey(key),
    label: label,
    value: value.trim().isEmpty ? '—' : value.trim(),
  );

  @override
  Widget build(BuildContext context) {
    final fleet = _fleet;
    if (fleet == null) {
      return MoveraPage(
        title: tr.sellerTitle,
        children: [
          if (_error == null)
            const MoveraLoadingLine()
          else
            ErrorNotice(_error!),
        ],
      );
    }
    final vat = fleet.vatRegistered;
    // The same answer as My fleet's.
    final owner = widget.account.account?.fleet?.isOwner ?? false;
    return MoveraPage(
      title: tr.sellerTitle,
      listKey: const ValueKey('seller-details'),
      children: [
        MoveraNotice(owner ? tr.sellerWhyNeeded : tr.sellerFromFleet),
        MoveraBand(
          separator: MoveraSeparator.full,
          children: [
            _row(tr.acctCompanyName, fleet.name, 'seller-name'),
            _row(
              fleet.country == 'FR' ? tr.acctOrgNumberFr : tr.acctOrgNumberSe,
              fleet.orgNumber,
              'seller-org-number',
            ),
            _row(tr.sellerAddress, fleet.address ?? '', 'seller-address'),
            // Shown, never changed here: the switch is pale. Not recorded
            // yet is "—", never "no".
            if (vat == null)
              _row(
                tr.sellerVatRegistered,
                vatAnswerText(vat),
                'seller-vat-answer',
              )
            else
              MoveraSwitchRow(
                title: tr.sellerVatRegistered,
                switchKey: const ValueKey('seller-vat-answer'),
                value: vat,
                onChanged: null,
              ),
            if (vat == true && (fleet.vatNumber ?? '').isNotEmpty)
              _row(tr.sellerVatNumber, fleet.vatNumber!, 'seller-vat-number'),
            if (fleet.vatRegisteredFrom != null)
              _row(
                tr.sellerVatRegisteredFrom,
                longDay(fleet.vatRegisteredFrom!),
                'seller-vat-from',
              ),
          ],
        ),
        MoveraNotice(
          tr.sellerAskMovera,
          textKey: const ValueKey('seller-ask-movera'),
        ),
      ],
    );
  }
}
