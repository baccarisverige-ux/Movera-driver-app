import 'package:movera/core/l10n/driver_l10n.dart';

/// A ride category's name as the driver reads it (owner 2026-10-28). The
/// app keeps and sends the English names of the seed categories
/// ([CategoryCatalog.driverLabels]); the screens show the plain words among
/// them in the driver's language. Brand names ("Movera", "Movera XL",
/// "Movera Pet"), "Premium" and names admin wrote stay as they are.
String categoryNameText(String name) => switch (name.trim()) {
  'Comfort' => tr.categoryComfort,
  'Priority' => tr.categoryPriority,
  'Electric' => tr.categoryElectric,
  'Booster Seat' => tr.categoryBoosterSeat,
  // Rules plan/NEWCAT-STEPS-S1.md DRIVER-1 + section F (owner 2026-12-09).
  'Wheelchair' => tr.categoryWheelchair,
  'Pet' => tr.categoryPet,
  'Premium Electric' => tr.categoryPremiumElectric,
  'Women for women' => tr.categoryWomenForWomen,
  'Courier' => tr.categoryCourier,
  'Transport' => tr.categoryTransport,
  'XL' => 'Movera XL',
  _ => name,
};
