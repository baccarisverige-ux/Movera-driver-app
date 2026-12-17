import 'package:flutter/material.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/account/fleet_seller_details.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';
import 'package:movera/widgets/owned_route_exit.dart';

/// Contract v0.18.226 P1b (contract.json#sellerDetails.ownerWrite; owner
/// 2026-12-16: the company is the seller of its rides, its details go on
/// the rider's invoice): the fleet OWNER's Company details — the address
/// (typed only while empty; once set it is shown with "Contact Movera …"),
/// the VAT answer, the VAT number (only with Yes) and the day the answer
/// applies from (read only; Movera sets it). Saves with
/// `PUT /driver/fleet/seller-details`; refusals in the contract's words.
class FleetSellerDetailsScreen extends StatefulWidget {
  const FleetSellerDetailsScreen({super.key, required this.account});

  final DriverAccountSession account;

  @override
  State<FleetSellerDetailsScreen> createState() =>
      _FleetSellerDetailsScreenState();
}

class _FleetSellerDetailsScreenState extends State<FleetSellerDetailsScreen> {
  final _address = TextEditingController();
  final _vatNumber = TextEditingController();
  Fleet? _fleet;
  VatAnswer _vat = VatAnswer.unknown;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _address.dispose();
    _vatNumber.dispose();
    super.dispose();
  }

  void _show(Fleet fleet) {
    _fleet = fleet;
    _vat = vatAnswerOf(fleet.vatRegistered);
    _vatNumber.text = fleet.vatNumber ?? '';
    if ((fleet.address ?? '').trim().isNotEmpty) _address.text = fleet.address!;
  }

  Future<void> _load() async {
    try {
      final view = await widget.account.repository.fleet();
      if (!mounted) return;
      setState(() {
        if (view != null) _show(view.fleet);
        _error = view == null ? tr.sellerReasonNotFleetOwner : null;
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

  Future<void> _save() async {
    final fleet = _fleet;
    if (_busy || fleet == null) return;
    final built = sellerBody(
      fleet,
      SellerForm(address: _address.text, vat: _vat, vatNumber: _vatNumber.text),
    );
    if (built.reason != null) {
      setState(() {
        _error = sellerReasonText(built.reason);
        _notice = null;
      });
      return;
    }
    if (built.body == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final saved = await widget.account.repository.putSellerDetails(
        built.body!,
      );
      if (!mounted) return;
      setState(() {
        _show(saved);
        _notice = tr.sellerSaved;
      });
    } catch (error) {
      if (!mounted) return;
      final reason = error is ApiError ? error.reason : null;
      setState(
        () => _error =
            sellerReasonText(reason) ??
            accountErrorMessage(error, fallback: tr.startCompanyFailed),
      );
      if (reason == 'version_mismatch') await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fleet = _fleet;
    final locked = (fleet?.address ?? '').trim().isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AccountStyle.appBar(
        context,
        tr.sellerTitle,
        onBack: _busy ? null : () => maybePopOwned(context),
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
                    Text(tr.sellerAddress, style: AccountStyle.label()),
                    const SizedBox(height: 6),
                    if (locked) ...[
                      Text(
                        fleet.address!,
                        key: const ValueKey('seller-address-locked'),
                        style: AccountStyle.rowTitle(),
                      ),
                      const SizedBox(height: 4),
                      Text(tr.sellerAskMovera, style: AccountStyle.hint()),
                    ] else ...[
                      Container(
                        key: const ValueKey('seller-address-missing'),
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: AccountStyle.amber.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          tr.sellerAddressMissing,
                          style: AccountStyle.body().copyWith(
                            color: AccountStyle.amber,
                          ),
                        ),
                      ),
                      TextField(
                        key: const ValueKey('seller-address'),
                        controller: _address,
                        enabled: !_busy,
                        maxLength: 200,
                        textCapitalization: TextCapitalization.sentences,
                        style: AuthText.urbanist(size: 15),
                        cursorColor: AccountStyle.ink,
                        decoration: AccountStyle.decoration(
                          hint: tr.acctCompanyAddressHint,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    VatAnswerPicker(
                      keyPrefix: 'seller-vat',
                      value: _vat,
                      enabled: !_busy,
                      onChanged: (v) => setState(() => _vat = v),
                    ),
                    if (_vat == VatAnswer.yes) ...[
                      const SizedBox(height: 14),
                      Text(tr.sellerVatNumber, style: AccountStyle.label()),
                      const SizedBox(height: 6),
                      TextField(
                        key: const ValueKey('seller-vat-number'),
                        controller: _vatNumber,
                        enabled: !_busy,
                        maxLength: 40,
                        textCapitalization: TextCapitalization.characters,
                        style: AuthText.urbanist(size: 15),
                        cursorColor: AccountStyle.ink,
                        decoration: AccountStyle.decoration(
                          hint: fleet.country == 'FR'
                              ? 'FR12345678901'
                              : 'SE556036079301',
                        ),
                      ),
                    ],
                    if (fleet.vatRegisteredFrom != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        '${tr.sellerVatRegisteredFrom}: ${fleet.vatRegisteredFrom}',
                        key: const ValueKey('seller-vat-from'),
                        style: AccountStyle.hint(),
                      ),
                    ],
                    if (_error != null) AccountErrorLine(_error!),
                    if (_notice != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _notice!,
                          key: const ValueKey('seller-saved'),
                          style: AccountStyle.body().copyWith(
                            color: AccountStyle.green,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    KeepAboveKeyboard(
                      child: AccountButton(
                        key: const ValueKey('seller-save'),
                        label: tr.sellerSave,
                        busy: _busy,
                        onPressed: _save,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// The VAT question with Yes / No (contract.json#sellerDetails.texts
/// .vatRegistered, .yes, .no); shared with "Start my own company".
class VatAnswerPicker extends StatelessWidget {
  const VatAnswerPicker({
    super.key,
    required this.keyPrefix,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String keyPrefix;
  final VatAnswer value;
  final ValueChanged<VatAnswer> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(tr.sellerVatRegistered, style: AccountStyle.label()),
      const SizedBox(height: 8),
      Wrap(
        spacing: 10,
        children: [
          for (final (answer, label, key) in [
            (VatAnswer.yes, tr.sellerYes, '$keyPrefix-yes'),
            (VatAnswer.no, tr.sellerNo, '$keyPrefix-no'),
          ])
            ChoiceChip(
              key: ValueKey(key),
              label: Text(label),
              selected: value == answer,
              onSelected: enabled ? (_) => onChanged(answer) : null,
            ),
        ],
      ),
    ],
  );
}
