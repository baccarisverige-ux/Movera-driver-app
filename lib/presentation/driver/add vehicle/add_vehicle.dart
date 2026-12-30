import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/core/vehicle/vehicle_year_policy.dart';
import 'package:flutter/material.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:movera/core/vehicle/local_vehicle_store.dart';
import 'package:image_picker/image_picker.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/vehicle/car_catalogue.dart';
import 'package:movera/presentation/driver/account/car_picker.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/button_label.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

// Mounted routes can still be closing or covered by another route.
void _popVehicleRoute<T>(BuildContext context, [T? result]) {
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
    return;
  }
  Navigator.of(context).pop<T>(result);
}

/// Onboarding "Lägg till fordon". v0.18.178 (contract.json#carCatalogue):
/// Märke / Modell open the car picker; the draft keeps makeId / modelId
/// (null = typed, Annat) and hands them on (GM condition 5). Black and
/// white like the fleet screen (owner 2026-11-28).
class AddVehicle extends StatefulWidget {
  const AddVehicle({super.key, this.store, this.catalogue});

  final LocalVehicleStore? store;

  /// Tests: the list to pick from (else read with the live session).
  final CarCatalogue? catalogue;

  @override
  State<AddVehicle> createState() => _AddVehicleState();
}

class _AddVehicleState extends State<AddVehicle> {
  final _makeId = ValueNotifier<String?>(null);
  final _modelId = ValueNotifier<String?>(null);
  late CarCatalogue? _catalogue =
      widget.catalogue ?? CarCatalogueStore.instance.cached;
  String? _lastMakeId;
  final TextEditingController _make = TextEditingController();
  final TextEditingController _model = TextEditingController();
  final TextEditingController _plate = TextEditingController();
  String? _year;
  bool _saving = false;
  // Set once the draft row exists: the documents page may have added
  // photos to it since.
  bool _drafted = false;
  late final _store = widget.store ?? LocalVehicleStore();
  late final String _vehicleId =
      'local-${DateTime.now().microsecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    _make.addListener(_refresh);
    _model.addListener(_refresh);
    _plate.addListener(_refresh);
    _makeId.addListener(_makeChanged);
    _loadCatalogue();
  }

  Future<void> _loadCatalogue() async {
    final api = LiveDriverServices.instance?.api;
    if (_catalogue != null || api == null) return;
    final c = await CarCatalogueStore.instance.load(api);
    if (mounted && c != null) setState(() => _catalogue = c);
  }

  void _makeChanged() {
    if (_makeId.value != _lastMakeId) {
      if (_lastMakeId != null || _makeId.value != null) {
        _model.clear();
        _modelId.value = null;
      }
      _lastMakeId = _makeId.value;
    }
    _refresh();
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _make.dispose();
    _model.dispose();
    _plate.dispose();
    _makeId.dispose();
    _modelId.dispose();
    super.dispose();
  }

  bool get _ready =>
      _make.text.trim().isNotEmpty &&
      _model.text.trim().isNotEmpty &&
      _year != null &&
      _plate.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (!mounted || _saving || !_ready) {
      return;
    }
    final submitted = <String, dynamic>{
      'id': _vehicleId,
      'make': _make.text.trim(),
      'model': _model.text.trim(),
      'year': _year!,
      'plate': _plate.text.trim(),
      // v0.18.178: the catalogue rows picked; null = typed (Annat).
      'makeId': _makeId.value,
      'modelId': _makeId.value == null ? null : _modelId.value,
    };
    setState(() => _saving = true);
    try {
      // Back from the documents page and Continue again: keep the photos
      // saved for this draft (driver-50).
      final previous = _drafted
          ? (await _store.list()).where((row) => row['id'] == _vehicleId)
          : const <Map<String, dynamic>>[];
      await _store.upsert({...?previous.firstOrNull, ...submitted});
      _drafted = true;
      if (!mounted) {
        return;
      }
      await pushSingle(
        context,
        MaterialPageRoute<void>(
          builder: (_) => VehicleDocuments(
            vehicleId: submitted['id'] as String,
            make: submitted['make'] as String,
            model: submitted['model'] as String,
            year: submitted['year'] as String,
            plate: submitted['plate'] as String,
            store: _store,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr.vehCouldNotSaveDraft)));
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _pickYear() async {
    if (!mounted || _saving || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AuthPalette.of(context).card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        final years = VehicleYearPolicy.choices(
          now: DateTime.now(),
          selected: _year,
        );
        return ListView(
          children: [
            const SizedBox(height: 12),
            Center(
              child: Text(
                tr.year,
                style: TextStyle(
                  color: AuthPalette.of(context).carInk,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final year in years)
              ListTile(
                title: Text(year),
                onTap: () => _popVehicleRoute(context, year),
              ),
          ],
        );
      },
    );
    if (picked == null ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() => _year = picked);
  }

  List<CarOption>? get _modelOptions {
    final models = _catalogue?.makeById(_makeId.value)?.models;
    return models == null || models.isEmpty ? null : models;
  }

  @override
  Widget build(BuildContext context) {
    final showModel = _make.text.trim().isNotEmpty;
    final showYear = showModel && _model.text.trim().isNotEmpty;
    final showPlate = showYear && _year != null;

    return Scaffold(
      backgroundColor: AuthPalette.of(context).page,
      appBar: AppBar(
        backgroundColor: AuthPalette.of(context).page,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: tr.back,
          onPressed: () => maybePopOwned(context),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AuthPalette.of(context).carInk,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KeepWordsText(
                    tr.vehRequirements,
                    style: TextStyle(
                      color: AuthPalette.of(context).carInk,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr.vehRequirementsBody,
                    style: TextStyle(
                      color: AuthPalette.of(context).carInk,
                      fontSize: 16,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 28),
                  KeepWordsText(
                    tr.vehEnterInformation,
                    style: TextStyle(
                      color: AuthPalette.of(context).carInk,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _field(
                    label: tr.make,
                    child: CarNameField(
                      fieldKey: 'veh-make',
                      kind: CarPickKind.make,
                      controller: _make,
                      id: _makeId,
                      options: _catalogue?.makes,
                      attribution: _catalogue?.attribution,
                      hint: tr.searchByMake,
                      capitalization: TextCapitalization.characters,
                    ),
                  ),
                  if (showModel) ...[
                    const SizedBox(height: 16),
                    _field(
                      label: tr.model,
                      child: CarNameField(
                        fieldKey: 'veh-model',
                        kind: CarPickKind.model,
                        controller: _model,
                        id: _modelId,
                        options: _modelOptions,
                        // GM 2026-11-28: the catalogue's attribution shows on the model sheet
                        // too (the models come from the same EEA list).
                        attribution: _catalogue?.attribution,
                        hint: tr.searchByModel,
                        capitalization: TextCapitalization.characters,
                      ),
                    ),
                  ],
                  if (showYear) ...[
                    const SizedBox(height: 16),
                    _field(
                      label: tr.year,
                      child: InkWell(
                        onTap: _pickYear,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: _input(tr.selectEllipsis),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _year ?? tr.selectEllipsis,
                                  style: TextStyle(
                                    color: _year == null
                                        ? AuthPalette.of(context).carHint
                                        : AuthPalette.of(context).carInk,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: AuthPalette.of(context).carHint,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (showPlate) ...[
                    const SizedBox(height: 16),
                    _field(
                      label: tr.licensePlateNumber,
                      child: TextField(
                        controller: _plate,
                        textCapitalization: TextCapitalization.characters,
                        decoration: _input(''),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    tr.requiredMark,
                    style: TextStyle(
                      color: AuthPalette.of(context).vehError,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: HeightOrMore(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _ready && !_saving ? _save : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AuthPalette.of(context).carInk,
                  disabledBackgroundColor: AuthPalette.of(context).carDisabled,
                  disabledForegroundColor: AuthPalette.of(
                    context,
                  ).carDisabledText,
                  foregroundColor: AuthPalette.of(context).onButton,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: ButtonLabel(
                  tr.navContinue,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            style: TextStyle(
              color: AuthPalette.of(context).carInk,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
            children: [
              TextSpan(
                text: ' *',
                style: TextStyle(color: AuthPalette.of(context).vehError),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }

  InputDecoration _input(String hint) {
    return InputDecoration(
      hintText: hint.isEmpty ? null : hint,
      hintStyle: TextStyle(
        color: AuthPalette.of(context).carHint,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: AuthPalette.of(context).card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AuthPalette.of(context).carBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: AuthPalette.of(context).carInk,
          width: 1.4,
        ),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AuthPalette.of(context).carBorder),
      ),
    );
  }
}

class VehicleDocuments extends StatefulWidget {
  const VehicleDocuments({
    super.key,
    this.vehicleId,
    required this.make,
    required this.model,
    required this.year,
    required this.plate,
    this.store,
    this.capturePhoto,
  });

  final String? vehicleId;
  final String make;
  final String model;
  final String year;
  final String plate;
  final LocalVehicleStore? store;

  /// Optional capture port for controlled frontend verification.
  final Future<XFile?> Function()? capturePhoto;

  @override
  State<VehicleDocuments> createState() => _VehicleDocumentsState();
}

class _VehicleDocumentsState extends State<VehicleDocuments> {
  late final _store = widget.store ?? LocalVehicleStore();
  Map<String, dynamic>? _draft;
  bool _busy = false;
  bool _loading = true;
  bool _restoring = false;
  bool _restoreFailed = false;
  bool get _canEdit => !_loading && !_restoreFailed && !_busy && _draft != null;
  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    if (_restoring || _busy || !mounted) {
      return;
    }
    _restoring = true;
    setState(() {
      _loading = true;
      _restoreFailed = false;
    });
    try {
      final rows = await _store.list();
      final matching = rows.where((row) => row['id'] == widget.vehicleId);
      if (mounted) {
        setState(() {
          _draft = matching.isEmpty ? null : matching.first;
          _registrationDone = _draft?['registrationPhoto'] is String;
          _insuranceDone = _draft?['insurancePhoto'] is String;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _restoreFailed = true;
        });
      }
    } finally {
      _restoring = false;
    }
  }

  bool _registrationDone = false;
  bool _insuranceDone = false;

  String get _name => '${widget.make} ${widget.model}'.toUpperCase();

  Future<void> _openPhoto({
    required String title,
    required List<String> checks,
    required bool registration,
  }) async {
    if (!_canEdit) {
      return;
    }
    setState(() => _busy = true);
    try {
      await _openPhotoOwned(
        title: title,
        checks: checks,
        registration: registration,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openPhotoOwned({
    required String title,
    required List<String> checks,
    required bool registration,
  }) async {
    final saved = await pushSingle<Uint8List>(
      context,
      MaterialPageRoute(
        builder: (_) => _VehiclePhotoPage(
          title: title,
          checks: checks,
          capturePhoto: widget.capturePhoto,
        ),
      ),
    );
    if (saved == null || !mounted) {
      return;
    }
    final updated = {
      ..._draft!,
      (registration ? 'registrationPhoto' : 'insurancePhoto'): base64Encode(
        saved,
      ),
    };
    try {
      await _store.upsert(updated);
      if (!mounted) {
        return;
      }
      _draft = updated;
    } on VehiclePhotoBudgetExceeded catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr.vehPhotoCouldNotSave)));
      }
      return;
    }
    setState(() {
      if (registration) {
        _registrationDone = true;
      } else {
        _insuranceDone = true;
      }
    });
  }

  Future<void> _confirmRemove() async {
    if (!_canEdit ||
        widget.vehicleId == null ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() => _busy = true);
    try {
      await _removeOwned();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _removeOwned() async {
    final remove = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AuthPalette.of(context).card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr.vehRemoveDraftQ,
                style: TextStyle(
                  color: AuthPalette.of(context).vehInk,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                tr.vehRemovesNameAndPhotos(_name),
                style: TextStyle(
                  color: AuthPalette.of(context).vehInk,
                  fontSize: 15,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 18),
              ConstrainedBox(
                // Allow translated and enlarged labels to wrap.
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 50,
                ),
                child: FilledButton(
                  onPressed: () => _popVehicleRoute(context, false),
                  style: FilledButton.styleFrom(
                    backgroundColor: AuthPalette.of(context).vehInk,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    tr.vehKeepVehicle,
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                // Allow translated and enlarged labels to wrap.
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 50,
                ),
                child: FilledButton(
                  onPressed: () => _popVehicleRoute(context, true),
                  style: FilledButton.styleFrom(
                    // White on this red stays as today in both modes (5.0:1).
                    backgroundColor: const Color(0xFFC4473A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    tr.vehRemoveVehicle,
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (remove == true &&
        mounted &&
        widget.vehicleId != null &&
        ModalRoute.of(context)?.isCurrent == true) {
      try {
        await _store.remove(widget.vehicleId!);
      } catch (_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(tr.vehCouldNotRemoveDraft)));
        }
        return;
      }
      if (!mounted) {
        return;
      }
      _popVehicleRoute<void>(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthPalette.of(context).page,
      appBar: AppBar(
        backgroundColor: AuthPalette.of(context).page,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: tr.back,
          onPressed: () => maybePopOwned(context),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AuthPalette.of(context).vehInk,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(
            _name,
            style: TextStyle(
              color: AuthPalette.of(context).vehInk,
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            tr.vehPhotosStayOnDevice,
            style: TextStyle(
              color: AuthPalette.of(context).vehInk,
              fontSize: 16,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 22),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_restoreFailed) ...[
            Text(tr.vehCouldNotLoadDocuments),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(onPressed: _restore, child: Text(tr.retry)),
            ),
          ],
          if (!_loading && !_restoreFailed && _draft == null)
            Text(tr.vehDraftNoLongerAvailable),
          _docRow(
            title: tr.vehRegistrationCertFront,
            note: _registrationDone
                ? tr.vehSavedLocallyNotVerified
                : tr.vehRecommendedNextStep,
            noteColor: _registrationDone
                ? AuthPalette.of(context).vehGreen
                : AuthPalette.of(context).vehBlue,
            onTap: !_canEdit
                ? null
                : () => _openPhoto(
                    title: tr.vehTakePhotoRegistration,
                    checks: [tr.vehDocBlueBlackWhite, tr.vehAllFourCorners],
                    registration: true,
                  ),
          ),
          Divider(height: 1, color: AuthPalette.of(context).vehLine),
          _docRow(
            title: tr.vehInsuranceLetter,
            note: _insuranceDone ? tr.vehSavedLocallyNotVerified : null,
            noteColor: AuthPalette.of(context).vehGreen,
            onTap: !_canEdit
                ? null
                : () => _openPhoto(
                    title: tr.vehTakePhotoInsurance,
                    checks: [
                      tr.vehInsuranceShowsTaxi,
                      tr.vehInsuranceDatesVisible,
                    ],
                    registration: false,
                  ),
          ),
          for (final key in ['registrationPhoto', 'insurancePhoto'])
            if (_draft?[key] is String)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Image.memory(
                  base64Decode(_draft![key] as String),
                  height: 160,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(tr.vehSavedPhotoCannotDisplay),
                  ),
                ),
              ),
          const SizedBox(height: 22),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: 50,
            ),
            child: TextButton(
              onPressed: _canEdit ? _confirmRemove : null,
              style: TextButton.styleFrom(
                backgroundColor: AuthPalette.of(context).removeGround,
                foregroundColor: AuthPalette.of(context).vehRed,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                tr.vehRemoveVehicle,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _docRow({
    required String title,
    required VoidCallback? onTap,
    String? note,
    Color? noteColor,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AuthPalette.of(context).vehInk,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (note != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      note,
                      style: TextStyle(
                        color: noteColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AuthPalette.of(context).vehChevron,
            ),
          ],
        ),
      ),
    );
  }
}

class _VehiclePhotoPage extends StatefulWidget {
  const _VehiclePhotoPage({
    required this.title,
    required this.checks,
    this.capturePhoto,
  });

  final String title;
  final List<String> checks;
  final Future<XFile?> Function()? capturePhoto;

  @override
  State<_VehiclePhotoPage> createState() => _VehiclePhotoPageState();
}

class _VehiclePhotoPageState extends State<_VehiclePhotoPage> {
  bool _taking = false;
  String? _captureError;
  bool get _ownsRoute => mounted && ModalRoute.of(context)?.isCurrent == true;

  Future<void> _take() async {
    if (_taking || !_ownsRoute) return;
    setState(() {
      _taking = true;
      _captureError = null;
    });
    try {
      final file =
          await (widget.capturePhoto?.call() ??
              ImagePicker().pickImage(
                source: ImageSource.camera,
                imageQuality: 60,
                maxWidth: 1024,
              ));
      if (!mounted || !_ownsRoute) {
        return;
      }
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (!mounted || !_ownsRoute) {
          return;
        }
        if (bytes.length > LocalVehicleStore.maxPhotoBytes) {
          setState(() => _captureError = tr.vehPhotoTooLarge);
          return;
        }
        popOwned(context, bytes);
      }
    } catch (_) {
      if (!mounted || !_ownsRoute) {
        return;
      }
      // Bottom snackbars cover this page's retry button on compact screens.
      setState(() => _captureError = tr.vehCameraNotAvailable);
    } finally {
      if (mounted) setState(() => _taking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuthPalette.of(context).page,
      appBar: AppBar(
        backgroundColor: AuthPalette.of(context).page,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: tr.back,
          onPressed: () => maybePopOwned(context),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AuthPalette.of(context).vehInk,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    color: AuthPalette.of(context).vehInk,
                    fontSize: 30,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.7,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  height: 220,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AuthPalette.of(context).vehTile,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AuthPalette.of(context).vehLine),
                  ),
                  child: Icon(
                    Icons.description_outlined,
                    color: AuthPalette.of(context).vehIcon,
                    size: 54,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  tr.vehBeforeSavingCheck,
                  style: TextStyle(
                    color: AuthPalette.of(context).vehInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                for (final check in widget.checks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '•  ',
                          style: TextStyle(
                            color: AuthPalette.of(context).vehInk,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            check,
                            style: TextStyle(
                              color: AuthPalette.of(context).vehInk,
                              fontSize: 15,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_captureError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _captureError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                HeightOrMore(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _taking ? null : _take,
                    style: FilledButton.styleFrom(
                      backgroundColor: AuthPalette.of(context).vehInk,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: ButtonLabel(
                      _taking ? tr.takingPhoto : tr.takePhoto,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
