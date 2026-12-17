import 'package:movera/core/l10n/driver_l10n.dart';

/// Contract v0.18.226 P1b (contract.json#sellerDetails; owner 2026-12-16:
/// the seller of a ride is the driver's company). Step 2G (owner
/// 2026-12-17 "Already company send document prove vat and adress"): Movera
/// records the address and the VAT answer from the company's documents, so
/// the driver app only SHOWS them (owner and members alike) with
/// "contact Movera to change". The words are the contract's own texts.

/// contract.json#sellerDetails.texts → the ARB keys (the parity test).
const sellerTextKeys = [
  ('title', 'sellerTitle'),
  ('whyNeeded', 'sellerWhyNeeded'),
  ('address', 'sellerAddress'),
  ('vatRegistered', 'sellerVatRegistered'),
  ('yes', 'sellerYes'),
  ('no', 'sellerNo'),
  ('vatNumber', 'sellerVatNumber'),
  ('askMovera', 'sellerAskMovera'),
  ('vatRegisteredFrom', 'sellerVatRegisteredFrom'),
];

/// The VAT answer as Movera recorded it: Yes / No, or "—" while it is not
/// recorded yet (absent on the server is never read as "no").
String vatAnswerText(bool? registered) => switch (registered) {
  true => tr.sellerYes,
  false => tr.sellerNo,
  null => '—',
};
