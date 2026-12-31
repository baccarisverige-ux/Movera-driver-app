import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_rules.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/documents/upload_guide_screen.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';

/// Contract v0.17.0 (owner item 11): right after a car is added, the four
/// photos the admin asks (front and back with the plate, side, inside),
/// each with its upload guide. The car cannot be picked or driven before
/// Movera approves them; they can also be sent later from Documents.
class CarPhotosScreen extends StatefulWidget {
  const CarPhotosScreen({
    super.key,
    required this.account,
    required this.vehicle,
    required this.photoTypes,
    this.filePicker = const DeviceDocumentFilePicker(),
  });

  final DriverAccountSession account;
  final FleetVehicle vehicle;
  final List<String> photoTypes;
  final DocumentFilePicker filePicker;

  @override
  State<CarPhotosScreen> createState() => _CarPhotosScreenState();
}

class _CarPhotosScreenState extends State<CarPhotosScreen> {
  final Map<String, String> _status = {};

  Future<void> _open(String type) async {
    final result = await pushSingle<Object?>(
      context,
      RightToLeftTransition(
        UploadGuideScreen(
          account: widget.account,
          type: type,
          ownerId: widget.vehicle.vehicleId,
          isCar: true,
          country:
              widget.account.account?.country ??
              DriverAccountRules.current.country,
          status: _status[type] ?? 'needed',
          filePicker: widget.filePicker,
        ),
      ),
    );
    if (!mounted || result is! AccountDocument) return;
    setState(() => _status[type] = result.status);
  }

  @override
  Widget build(BuildContext context) {
    final car = widget.vehicle.plate.isEmpty
        ? widget.vehicle.title
        : widget.vehicle.plate;
    return MoveraPage(
      title: tr.carPhotosTitle,
      listKey: const ValueKey('car-photos'),
      children: [
        MoveraNotice(tr.carPhotosIntro(car)),
        BandAndButton(
          band: MoveraBand(
            children: [for (final type in widget.photoTypes) _photoRow(type)],
          ),
          gap: 20.9,
          button: MoveraButton(
            key: const ValueKey('car-photos-done'),
            label: tr.carPhotosDone,
            onTap: () => maybePopOwned(context),
          ),
        ),
      ],
    );
  }

  Widget _photoRow(String type) {
    final status = _status[type] ?? 'needed';
    final word = MoveraStatusText(
      DocumentRow.chipOf(context, status).$1,
      switch (status) {
        'approved' => MoveraStatus.good,
        'in_review' ||
        'waiting_for_movera' ||
        'expiring' => MoveraStatus.waiting,
        'rejected' || 'expired' => MoveraStatus.bad,
        _ => MoveraStatus.neutral,
      },
    );
    final large = isLargeText(context);
    return MoveraRow(
      key: ValueKey('car-photo-$type'),
      icon: MoveraIcon.camera,
      title: OnboardingSettingsStore.instance.nameOf(type, tr.localeName),
      subtitleWidget: large ? word : null,
      trailing: large ? null : word,
      chevron: true,
      onTap: () => _open(type),
    );
  }
}
