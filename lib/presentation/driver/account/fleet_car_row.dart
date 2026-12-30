import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/vehicle/car_look.dart';
import 'package:movera/presentation/driver/account/fleet_car_card.dart';
import 'package:movera/widgets/car_picture.dart';
import 'package:movera/widgets/color_picker.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// A car of My fleet in the new design (approved picture wfle1): our car in
/// its own colour, the make's logo and name, plate, colour and seats, its
/// categories and review status; under a line who drives it, what is
/// missing and "Choose this car". The same rules and keys as
/// [FleetCarCard]. Vehicles shows it too, each car in a band of its own.
class FleetCarRow extends StatelessWidget {
  const FleetCarRow({
    super.key,
    required this.vehicle,
    required this.myDriverId,
    this.pickedByName,
    this.onPick,
    this.busy = false,
    this.owner = true,
    this.activeVehicleId,
    this.ownBand = false,
  });

  final FleetVehicle vehicle;
  final String myDriverId;
  final String? pickedByName;
  final VoidCallback? onPick;
  final bool busy;
  final bool owner;
  final String? activeVehicleId;

  /// The car has a band of its own (Vehicles, wveh3): no line above
  /// "Choose this car" alone, and no such button while another driver
  /// uses the car, only the words.
  final bool ownBand;

  static TextStyle _greyIn(BuildContext context) => MoveraPageText.style(
    13.7,
    color: AuthPalette.of(context).fleetGrey,
    line: 18.9,
  );
  static TextStyle _strongIn(BuildContext context) => MoveraPageText.style(
    14.3,
    weight: FontWeight.w500,
    line: 18.9,
    color: MoveraTokens.of(context).text,
  );
  static TextStyle _redIn(BuildContext context) =>
      _strongIn(context).copyWith(color: MoveraTokens.of(context).danger);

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
    final (statusLabel, _) = FleetCarCard.statusOf(context, vehicle.status);
    // Page audit round 2: an empty or unknown category id adds nothing, so the line never ends with " · ".
    final types = [
      for (final id in vehicle.categoryIds)
        if (id.trim().isNotEmpty)
          categoryNameText(CategoryCatalog.driverLabels[id] ?? id).trim(),
    ].where((s) => s.isNotEmpty).toSet().join(' · ');
    final large = isLargeText(context);
    final status = MoveraStatusText(statusLabel, switch (vehicle.status) {
      'approved' => MoveraStatus.good,
      'rejected' || 'blocked' => MoveraStatus.bad,
      _ => MoveraStatus.waiting,
    });
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (brandLogoAsset(vehicle.make) != null) ...[
              BrandLogo(make: vehicle.make),
              const SizedBox(width: 6.5),
            ],
            Expanded(
              child: KeepWordsText(
                vehicle.title,
                style: MoveraPageText.style(
                  16.3,
                  weight: FontWeight.w600,
                  line: 20.9,
                  spacing: -.2,
                  color: MoveraTokens.of(context).text,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        KeepWordsText(
          [
            vehicle.plate,
            localizedCarColor(vehicle.color),
            tr.fleetCarSeatsCount(vehicle.seats),
          ].where((s) => s.isNotEmpty).join(' · '),
          style: _greyIn(context),
        ),
        if (large) ...[
          if (types.isNotEmpty) KeepWordsText(types, style: _greyIn(context)),
          status,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: KeepWordsText(types, style: _greyIn(context))),
              const SizedBox(width: 10),
              status,
            ],
          ),
      ],
    );
    final inUse = takenByOther && vehicle.inUse;
    final choose =
        !mine && onPick != null && vehicle.canBeDriven && !(ownBand && inUse);
    // What stands under the line; none of it, no line.
    final below = <Widget>[
      if (mine)
        Row(
          children: [
            MoveraPageIcon(
              MoveraIcon.checkCircle,
              size: 18.2,
              color: MoveraTokens.of(context).success,
            ),
            const SizedBox(width: 5.9),
            Expanded(
              child: KeepWordsText(tr.fleetYourCar, style: _strongIn(context)),
            ),
          ],
        )
      else if (inUse)
        KeepWordsText(
          tr.fleetInUse,
          textKey: ValueKey('car-in-use-${vehicle.vehicleId}'),
          style: _greyIn(context),
        )
      else if (takenByOther && pickedByName != null)
        KeepWordsText(tr.fleetPickedBy(pickedByName!), style: _greyIn(context)),
      if (!owner && vehicle.cantDriveReason == 'vehicle_not_approved')
        KeepWordsText(
          tr.vehNotApprovedCantDrive,
          textKey: ValueKey('car-not-approved-${vehicle.vehicleId}'),
          style: _redIn(context),
        ),
      if (!owner && vehicle.cantDriveReason == 'vehicle_documents_not_approved')
        KeepWordsText(
          tr.vehDocsMissingOwnerUploads,
          textKey: ValueKey('car-docs-missing-${vehicle.vehicleId}'),
          style: _redIn(context),
        ),
      if (vehicle.isApproved && vehicle.missingDocuments.isNotEmpty && owner)
        Column(
          key: ValueKey('car-docs-missing-${vehicle.vehicleId}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeepWordsText(tr.vehDocsMissingCantDrive, style: _redIn(context)),
            KeepWordsText(
              {
                for (final type in vehicle.missingDocuments)
                  OnboardingSettingsStore.instance.nameOf(type, tr.localeName),
              }.join(', '),
              style: _greyIn(context),
            ),
          ],
        ),
      if (choose)
        MoveraButton(
          key: ValueKey('car-pick-${vehicle.vehicleId}'),
          label: tr.fleetChooseCar,
          height: 44,
          busy: busy,
          // In use by another driver: shown, not tappable.
          onTap: inUse ? null : onPick,
        ),
    ];
    final picture = CarPicture(colour: vehicle.color, seats: vehicle.seats);
    return Padding(
      key: ValueKey('car-${vehicle.vehicleId}'),
      padding: const EdgeInsets.fromLTRB(15.64, 14.3, 15.64, 11.7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (large) ...[
            Align(alignment: AlignmentDirectional.centerStart, child: picture),
            const SizedBox(height: 8),
            words,
          ] else
            Row(
              children: [
                picture,
                const SizedBox(width: 11.7),
                Expanded(child: words),
              ],
            ),
          if (below.isNotEmpty) ...[
            if (!(ownBand && choose && below.length == 1)) ...[
              SizedBox(height: 11),
              SizedBox(
                height: .98,
                child: ColoredBox(color: MoveraTokens.of(context).line),
              ),
            ],
            for (final part in below) ...[const SizedBox(height: 10.4), part],
          ],
        ],
      ),
    );
  }
}
