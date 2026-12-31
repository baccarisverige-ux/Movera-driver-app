import 'package:movera/widgets/color_picker.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// A fleet's car as My fleet and Vehicles show it: make, model, plate,
/// its review status, who drives it, and "Choose this car" for an
/// approved car that is free (or picked by an offline driver).
class FleetCarCard extends StatelessWidget {
  const FleetCarCard({
    super.key,
    required this.vehicle,
    required this.myDriverId,
    this.pickedByName,
    this.onPick,
    this.busy = false,
    this.owner = true,
    this.activeVehicleId,
  });

  /// The server's active car (`Driver.vehicleId`): the one marked "Your
  /// car", whatever the car row's driver says (live sweep 2026-11-02 H-2).
  final String? activeVehicleId;

  /// The fleet owner sees which car documents are missing; a member driver
  /// only sees why the car can't be driven (owner decision 19).
  final bool owner;

  final FleetVehicle vehicle;
  final String myDriverId;

  /// The owner's view knows the drivers' names.
  final String? pickedByName;

  /// Null hides the pick button (a car that is not approved).
  final VoidCallback? onPick;
  final bool busy;

  static (String, Color) statusOf(BuildContext context, String status) =>
      switch (status) {
        // v0.10.4: contract words (statusWords vehicleReviewStatus).
        'approved' => (
          tr.swVehicleReviewStatusApproved,
          AccountStyle.of(context).green,
        ),
        'rejected' => (
          tr.swVehicleReviewStatusRejected,
          AccountStyle.of(context).error,
        ),
        'blocked' => (tr.vehStatusBlocked, AccountStyle.of(context).error),
        _ => (tr.swVehicleReviewStatusInReview, AccountStyle.of(context).amber),
      };

  @override
  Widget build(BuildContext context) {
    final active = activeVehicleId;
    // v0.18.14: the server says which car is the active one.
    final mine = vehicle.active != null
        ? vehicle.active!
        : active != null
        ? vehicle.vehicleId == active
        : vehicle.driverId == myDriverId;
    final takenByOther = vehicle.driverId != null && !mine;
    final (statusLabel, statusColor) = statusOf(context, vehicle.status);
    // Page audit round 2: an empty or unknown category id adds nothing, so the line never ends with " · ".
    final types = [
      for (final id in vehicle.categoryIds)
        if (id.trim().isNotEmpty)
          categoryNameText(CategoryCatalog.driverLabels[id] ?? id).trim(),
    ].where((s) => s.isNotEmpty).toSet().join(' · ');
    return Container(
      key: ValueKey('car-${vehicle.vehicleId}'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AuthPalette.of(context).card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: mine
              ? AccountStyle.of(context).ink
              : AccountStyle.of(context).line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: KeepWordsText(
                  vehicle.title,
                  style: AuthText.of(
                    context,
                  ).urbanist(size: 17, weight: FontWeight.w800),
                ),
              ),
              StatusChip(statusLabel, color: statusColor),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              vehicle.plate,
              localizedCarColor(vehicle.color),
              tr.fleetCarSeatsCount(vehicle.seats),
            ].where((s) => s.isNotEmpty).join(' · '),
            style: AccountStyle.of(context).hint(),
          ),
          if (types.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(types, style: AccountStyle.of(context).hint()),
            ),
          if (mine)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AccountStyle.of(context).green,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      tr.fleetYourCar,
                      style: AuthText.of(context).urbanist(
                        size: 14,
                        weight: FontWeight.w700,
                        color: AccountStyle.of(context).green,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else if (takenByOther && vehicle.inUse)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                tr.fleetInUse,
                key: ValueKey('car-in-use-${vehicle.vehicleId}'),
                style: AuthText.of(context).urbanist(
                  size: 13.5,
                  weight: FontWeight.w600,
                  color: AccountStyle.of(context).muted,
                ),
              ),
            )
          else if (takenByOther && pickedByName != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                tr.fleetPickedBy(pickedByName!),
                style: AccountStyle.of(context).hint(),
              ),
            ),
          if (!owner && vehicle.cantDriveReason == 'vehicle_not_approved')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                tr.vehNotApprovedCantDrive,
                key: ValueKey('car-not-approved-${vehicle.vehicleId}'),
                style: AuthText.of(context).urbanist(
                  size: 14,
                  weight: FontWeight.w700,
                  color: AccountStyle.of(context).error,
                ),
              ),
            ),
          if (!owner &&
              vehicle.cantDriveReason == 'vehicle_documents_not_approved')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                tr.vehDocsMissingOwnerUploads,
                key: ValueKey('car-docs-missing-${vehicle.vehicleId}'),
                style: AuthText.of(context).urbanist(
                  size: 14,
                  weight: FontWeight.w700,
                  color: AccountStyle.of(context).error,
                ),
              ),
            ),
          if (vehicle.isApproved &&
              vehicle.missingDocuments.isNotEmpty &&
              owner)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                key: ValueKey('car-docs-missing-${vehicle.vehicleId}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.vehDocsMissingCantDrive,
                    style: AuthText.of(context).urbanist(
                      size: 14,
                      weight: FontWeight.w700,
                      color: AccountStyle.of(context).error,
                    ),
                  ),
                  const SizedBox(height: 2),
                  KeepWordsText(
                    {
                      for (final type in vehicle.missingDocuments)
                        OnboardingSettingsStore.instance.nameOf(
                          type,
                          tr.localeName,
                        ),
                    }.join(', '),
                    style: AccountStyle.of(context).hint(),
                  ),
                ],
              ),
            ),
          if (!mine && onPick != null && vehicle.canBeDriven)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SizedBox(
                width: double.infinity,
                child: AccountButton(
                  key: ValueKey('car-pick-${vehicle.vehicleId}'),
                  label: tr.fleetChooseCar,
                  outlined: true,
                  busy: busy,
                  // In use by another driver: shown, not tappable.
                  onPressed: takenByOther && vehicle.inUse ? null : onPick,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
