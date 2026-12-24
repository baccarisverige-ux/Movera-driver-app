import 'package:movera/widgets/color_picker.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/vehicle/car_look.dart';
import 'package:movera/widgets/car_picture.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/large_text.dart';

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
    this.inBand = false,
  });

  /// wfle1.png: inside My fleet's Cars band, which draws the lines.
  final bool inBand;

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

  /// Driver new design (P3, wveh3.png): the shared status colours.
  static (String, Color) statusOf(String status) => switch (status) {
    // v0.10.4: contract words (statusWords vehicleReviewStatus).
    'approved' => (tr.swVehicleReviewStatusApproved, MoveraPageColors.green),
    'rejected' => (tr.swVehicleReviewStatusRejected, MoveraPageColors.red),
    'blocked' => (tr.vehStatusBlocked, MoveraPageColors.red),
    _ => (tr.swVehicleReviewStatusInReview, MoveraPageColors.amber),
  };

  // Sizes of wveh3.png (.vc, .vt, .vl, .vb) / 3.069.
  static const _second = Color(0xFF666A73);
  static const _line = Color(0xFFE9EBEF);
  static const _red = MoveraPageColors.red;

  static TextStyle get _sub =>
      MoveraPageText.style(13.69, color: _second, line: 18.9);
  static TextStyle _foot({Color color = MoveraPageColors.ink}) =>
      MoveraPageText.style(
        14.34,
        weight: color == MoveraPageColors.ink || color == _red
            ? FontWeight.w500
            : FontWeight.w400,
        color: color,
        line: 18.25,
      );

  /// The lower part of the card, under a line (wveh3 .vl).
  static Widget _footer(Widget child) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 11.08),
    padding: const EdgeInsets.only(top: 10.43),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: _line, width: 0.98)),
    ),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    // v0.18.14: the server says which car is the active one.
    final active = activeVehicleId;
    final mine = vehicle.active != null
        ? vehicle.active!
        : active != null
        ? vehicle.vehicleId == active
        : vehicle.driverId == myDriverId;
    final takenByOther = vehicle.driverId != null && !mine;
    final (statusLabel, statusColor) = statusOf(vehicle.status);
    // Page audit round 2: an empty or unknown category id adds nothing, so the line never ends with " · ".
    final types = [
      for (final id in vehicle.categoryIds)
        if (id.trim().isNotEmpty)
          categoryNameText(CategoryCatalog.driverLabels[id] ?? id).trim(),
    ].where((s) => s.isNotEmpty).toSet().join(' · ');
    final details = [
      vehicle.plate,
      localizedCarColor(vehicle.color),
      tr.fleetCarSeatsCount(vehicle.seats),
    ].where((s) => s.isNotEmpty).join(' · ');
    final large = isLargeText(context);
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 1.95),
          child: Row(
            children: [
              if (brandLogoAsset(vehicle.make) != null) ...[
                BrandLogo(make: vehicle.make, size: 18.9),
                const SizedBox(width: 6.52),
              ],
              Expanded(
                child: KeepWordsText(
                  vehicle.title,
                  style: MoveraPageText.style(
                    16.29,
                    weight: FontWeight.w600,
                    line: 20.85,
                    spacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (details.isNotEmpty) KeepWordsText(details, style: _sub),
        // Categories left, status right; at large text the
        // status goes under them when the line is full.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              if (types.isNotEmpty) KeepWordsText(types, style: _sub),
              KeepWordsText(
                statusLabel,
                style: MoveraPageText.style(
                  13.69,
                  weight: FontWeight.w500,
                  color: statusColor,
                  line: 18.9,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    return Container(
      key: ValueKey('car-${vehicle.vehicleId}'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(15.64, 14.34, 15.64, 14.34),
      decoration: BoxDecoration(
        color: Colors.white,
        border: inBand
            ? null
            : const Border.symmetric(
                horizontal: BorderSide(
                  color: MoveraPageColors.bandLine,
                  width: 0.98,
                ),
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Job 35: from text 1.6 the car stands above the words, so they
          // keep the card's width; below 1.6 they are side by side.
          if (large) ...[
            CarPicture(
              colour: vehicle.color,
              seats: vehicle.seats,
              width: 74.94,
            ),
            const SizedBox(height: 8),
            texts,
          ] else
            Row(
              children: [
                CarPicture(
                  colour: vehicle.color,
                  seats: vehicle.seats,
                  width: 74.94,
                ),
                const SizedBox(width: 11.73),
                Expanded(child: texts),
              ],
            ),
          if (mine)
            _footer(
              Row(
                children: [
                  const MoveraPageIcon(
                    MoveraIcon.checkCircle,
                    size: 18.25,
                    color: MoveraPageColors.green,
                  ),
                  const SizedBox(width: 5.87),
                  Flexible(
                    child: KeepWordsText(tr.fleetYourCar, style: _foot()),
                  ),
                ],
              ),
            )
          else if (takenByOther && vehicle.inUse)
            _footer(
              KeepWordsText(
                tr.fleetInUse,
                textKey: ValueKey('car-in-use-${vehicle.vehicleId}'),
                style: _foot(color: MoveraPageColors.second),
              ),
            )
          else if (takenByOther && pickedByName != null)
            _footer(
              KeepWordsText(
                tr.fleetPickedBy(pickedByName!),
                style: _foot(color: MoveraPageColors.second),
              ),
            ),
          if (!owner && vehicle.cantDriveReason == 'vehicle_not_approved')
            _footer(
              KeepWordsText(
                tr.vehNotApprovedCantDrive,
                textKey: ValueKey('car-not-approved-${vehicle.vehicleId}'),
                style: _foot(color: _red),
              ),
            ),
          if (!owner &&
              vehicle.cantDriveReason == 'vehicle_documents_not_approved')
            _footer(
              KeepWordsText(
                tr.vehDocsMissingOwnerUploads,
                textKey: ValueKey('car-docs-missing-${vehicle.vehicleId}'),
                style: _foot(color: _red),
              ),
            ),
          if (vehicle.isApproved &&
              vehicle.missingDocuments.isNotEmpty &&
              owner)
            _footer(
              Column(
                key: ValueKey('car-docs-missing-${vehicle.vehicleId}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(
                    tr.vehDocsMissingCantDrive,
                    style: _foot(color: _red),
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
                    style: _sub,
                  ),
                ],
              ),
            ),
          // wveh3.png: a car in use by another driver shows that line and no
          // button (before: a pale button that could not be tapped).
          if (!mine &&
              onPick != null &&
              vehicle.canBeDriven &&
              !(takenByOther && vehicle.inUse))
            Padding(
              padding: const EdgeInsets.only(top: 11.73),
              child: MoveraButton(
                key: ValueKey('car-pick-${vehicle.vehicleId}'),
                label: tr.fleetChooseCar,
                height: 41.06,
                busy: busy,
                onTap: onPick,
              ),
            ),
        ],
      ),
    );
  }
}
