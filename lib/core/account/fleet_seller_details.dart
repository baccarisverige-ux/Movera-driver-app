import 'package:flutter/foundation.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

/// Contract v0.18.226 P1b (contract.json#sellerDetails; owner 2026-12-16:
/// the seller of a ride is the driver's company): the rules of the fleet
/// OWNER's company details — one place, used by the Company details screen
/// (`PUT /driver/fleet/seller-details`) and by "Start my own company"
/// (`POST /driver/fleet/start-company`, company.vatNumber). The words are
/// the contract's own texts (sellerDetails.texts, .texts.reasons).

/// The VAT answer: absent on the server = not answered (never "no").
enum VatAnswer { yes, no, unknown }

VatAnswer vatAnswerOf(bool? registered) => switch (registered) {
  true => VatAnswer.yes,
  false => VatAnswer.no,
  null => VatAnswer.unknown,
};

@immutable
class SellerForm {
  const SellerForm({
    required this.address,
    required this.vat,
    required this.vatNumber,
  });

  factory SellerForm.of(Fleet fleet) => SellerForm(
    address: fleet.address ?? '',
    vat: vatAnswerOf(fleet.vatRegistered),
    vatNumber: fleet.vatNumber ?? '',
  );

  final String address;
  final VatAnswer vat;
  final String vatNumber;
}

/// What the screen sends: a body, a refusal (a contract reason) or nothing.
@immutable
class SellerBody {
  const SellerBody(this.body) : reason = null;
  const SellerBody.refused(String this.reason) : body = null;
  const SellerBody.nothing() : body = null, reason = null;

  final Map<String, dynamic>? body;
  final String? reason;

  @override
  bool operator ==(Object other) =>
      other is SellerBody &&
      other.reason == reason &&
      mapEquals(other.body, body);

  @override
  int get hashCode => Object.hash(reason, body?.length);

  @override
  String toString() => 'SellerBody($body, $reason)';
}

/// The server's own trim: spaces squeezed (sellerDetails.normalise).
String _clean(String value) => value.trim().replaceAll(RegExp(r'\s+'), ' ');

/// The PUT body with only what changed and the version seen. The address is
/// sent only while the company has none (once set, Movera changes it:
/// fleet_address_set); Yes needs the number (vat_number_required).
SellerBody sellerBody(Fleet fleet, SellerForm form) {
  final body = <String, dynamic>{'expectedVersion': fleet.version};
  final hasAddress = (fleet.address ?? '').trim().isNotEmpty;
  if (!hasAddress) {
    final address = _clean(form.address);
    if (address.isEmpty) {
      return const SellerBody.refused('fleet_address_required');
    }
    body['address'] = address;
  }
  final before = vatAnswerOf(fleet.vatRegistered);
  final number = form.vatNumber.trim();
  switch (form.vat) {
    case VatAnswer.yes:
      if (number.isEmpty) {
        return const SellerBody.refused('vat_number_required');
      }
      if (before != VatAnswer.yes || number != (fleet.vatNumber ?? '')) {
        body['vatRegistered'] = true;
        body['vatNumber'] = number;
      }
    case VatAnswer.no:
      if (before != VatAnswer.no) body['vatRegistered'] = false;
    case VatAnswer.unknown:
      break;
  }
  return body.length > 1 ? SellerBody(body) : const SellerBody.nothing();
}

/// "Start my own company": the VAT answer. The server takes only an optional
/// company.vatNumber there (sellerDetails.startCompany); "No" is saved right
/// after with the Company details call (vatRegistered false).
@immutable
class StartCompanyVat {
  const StartCompanyVat.number(String this.number) : reason = null, no = false;
  const StartCompanyVat.refused(String this.reason) : number = null, no = false;
  const StartCompanyVat.no() : number = null, reason = null, no = true;
  const StartCompanyVat.none() : number = null, reason = null, no = false;

  final String? number;
  final String? reason;
  final bool no;

  @override
  bool operator ==(Object other) =>
      other is StartCompanyVat &&
      other.number == number &&
      other.reason == reason &&
      other.no == no;

  @override
  int get hashCode => Object.hash(number, reason, no);
}

StartCompanyVat startCompanyVat(VatAnswer answer, String number) {
  final form = SellerForm(address: 'x', vat: answer, vatNumber: number);
  // The same rule as the screen: Yes without a number is refused.
  final empty = Fleet.fromJson(const {'version': 0});
  final built = sellerBody(empty, form);
  if (built.reason != null) return StartCompanyVat.refused(built.reason!);
  return switch (answer) {
    VatAnswer.yes => StartCompanyVat.number(number.trim()),
    VatAnswer.no => const StartCompanyVat.no(),
    VatAnswer.unknown => const StartCompanyVat.none(),
  };
}

/// contract.json#sellerDetails.texts → the ARB keys (the parity test).
const sellerTextKeys = [
  ('title', 'sellerTitle'),
  ('whyNeeded', 'sellerWhyNeeded'),
  ('address', 'sellerAddress'),
  ('addressMissing', 'sellerAddressMissing'),
  ('vatUnknown', 'sellerVatUnknown'),
  ('vatRegistered', 'sellerVatRegistered'),
  ('yes', 'sellerYes'),
  ('no', 'sellerNo'),
  ('vatNumber', 'sellerVatNumber'),
  ('save', 'sellerSave'),
  ('saved', 'sellerSaved'),
  ('askMovera', 'sellerAskMovera'),
  ('vatRegisteredFrom', 'sellerVatRegisteredFrom'),
];

/// contract.json#sellerDetails.reasons.
const sellerReasons = [
  'invalid_vat_number',
  'vat_org_mismatch',
  'vat_number_required',
  'vat_number_without_registration',
  'invalid_vat_from_date',
  'fleet_address_required',
  'fleet_address_set',
  'fleet_address_missing',
  'not_fleet_owner',
  'reason_required',
  'version_mismatch',
];

String sellerReasonKey(String reason) =>
    'sellerReason${reason.split('_').map((p) => p[0].toUpperCase() + p.substring(1)).join()}';

/// A server (or screen) refusal in the contract's words; null when unknown.
String? sellerReasonText(String? reason) => switch (reason) {
  'invalid_vat_number' => tr.sellerReasonInvalidVatNumber,
  'vat_org_mismatch' => tr.sellerReasonVatOrgMismatch,
  'vat_number_required' => tr.sellerReasonVatNumberRequired,
  'vat_number_without_registration' =>
    tr.sellerReasonVatNumberWithoutRegistration,
  'invalid_vat_from_date' => tr.sellerReasonInvalidVatFromDate,
  'fleet_address_required' => tr.sellerReasonFleetAddressRequired,
  'fleet_address_set' => tr.sellerReasonFleetAddressSet,
  'fleet_address_missing' => tr.sellerReasonFleetAddressMissing,
  'not_fleet_owner' => tr.sellerReasonNotFleetOwner,
  'reason_required' => tr.sellerReasonReasonRequired,
  'version_mismatch' => tr.sellerReasonVersionMismatch,
  _ => null,
};
