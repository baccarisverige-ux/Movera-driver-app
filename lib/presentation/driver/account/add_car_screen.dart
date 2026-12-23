import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/account/car_photos_screen.dart';
import 'package:movera/presentation/driver/account/car_picker.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/vehicle/car_catalogue.dart';
import 'package:movera/presentation/driver/documents/onboarding_refresh.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';
import 'package:movera/widgets/large_text.dart';

/// A fleet owner adds a car (`POST /driver/vehicles`); Movera reviews it.
/// Contract v0.17.0 (owner item 11, "Make them real"): the admin's car
/// rules of the driver's country (`GET /driver/onboarding/settings`) say
/// which car types the car fits (year, seats, fuel); only those are
/// offered. After the car is added the app asks its four photos.
/// v0.18.178 (contract.json#carCatalogue): Märke / Modell open the car
/// picker (makeId / modelId sent; typed = null) and the whole screen is
/// black and white (owner 2026-11-28).
class AddCarScreen extends StatefulWidget {
  const AddCarScreen({super.key, required this.account, this.onAdded});

  final DriverAccountSession account;
  final void Function(BuildContext context, FleetVehicle vehicle)? onAdded;

  @override
  State<AddCarScreen> createState() => _AddCarScreenState();
}

class _AddCarScreenState extends State<AddCarScreen> {
  final _make = TextEditingController();
  final _model = TextEditingController();
  final _year = TextEditingController();
  final _color = TextEditingController();
  final _plate = TextEditingController();
  final _seats = TextEditingController(text: '4');
  final _makeId = ValueNotifier<String?>(null);
  final _modelId = ValueNotifier<String?>(null);
  CarCatalogue? _catalogue = CarCatalogueStore.instance.cached;
  String? _fuel;
  bool _busy = false;
  String? _error;

  OnboardingSettings? _rules;

  @override
  void initState() {
    super.initState();
    _rules = OnboardingSettingsStore.instance.settings;
    _loadRules();
    _loadCatalogue();
    _makeId.addListener(_makeChanged);
  }

  /// v0.18.178: the list to pick from; when it cannot be read the fields
  /// stay plain text (never blocks adding a car).
  Future<void> _loadCatalogue() async {
    if (_catalogue != null) return;
    final c = await CarCatalogueStore.instance.load(
      widget.account.repository.api,
    );
    if (mounted && c != null) setState(() => _catalogue = c);
  }

  /// Owner 2026-12-23: this phone's car list is older than the server's
  /// (contract.json#carCatalogue.vehicleIds). It is read again, make and
  /// model are emptied, and the driver chooses the make again.
  Future<void> _renewCatalogue() async {
    CarCatalogueStore.instance.forget();
    _make.clear();
    _model.clear();
    _makeId.value = null;
    _modelId.value = null;
    setState(() {
      _catalogue = null;
      _error = tr.fleetCarListRenewed;
    });
    await _loadCatalogue();
  }

  String? _lastMakeId;
  void _makeChanged() {
    // Another make: the model of the old one no longer fits.
    if (_makeId.value != _lastMakeId) {
      if (_lastMakeId != null || _makeId.value != null) {
        _model.clear();
        _modelId.value = null;
      }
      _lastMakeId = _makeId.value;
    }
    if (mounted) setState(() {});
  }

  /// The country's car rules (base year, the four photos asked after).
  Future<void> _loadRules() async {
    try {
      final rules = await refreshOnboardingSettings(widget.account);
      if (mounted) setState(() => _rules = rules);
    } catch (_) {
      // The server checks the car anyway; the photos step waits for rules.
    }
  }

  @override
  void dispose() {
    for (final c in [_make, _model, _year, _color, _plate, _seats]) {
      c.dispose();
    }
    _makeId.dispose();
    _modelId.dispose();
    super.dispose();
  }

  bool get _complete {
    final year = int.tryParse(_year.text.trim()) ?? 0;
    final seats = int.tryParse(_seats.text.trim()) ?? 0;
    return _make.text.trim().isNotEmpty &&
        _model.text.trim().isNotEmpty &&
        year >= 1950 &&
        year <= 2100 &&
        _color.text.trim().isNotEmpty &&
        _plate.text.trim().isNotEmpty &&
        seats >= 1 &&
        seats <= 20 &&
        _fuel != null;
  }

  Future<void> _save() async {
    if (_busy || !_complete) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final vehicle = await widget.account.repository.addVehicle(
        NewVehicle(
          make: _make.text,
          model: _model.text,
          makeId: _makeId.value,
          modelId: _modelId.value,
          year: int.parse(_year.text.trim()),
          color: _color.text,
          plate: _plate.text,
          seats: int.parse(_seats.text.trim()),
          // Contract v0.18.5 `vehicleRules.categoriesByAdmin` (owner
          // G2-D5.3 "The owner never decide"): no ride types are sent;
          // Movera gives them when it approves the car.
          categoryIds: const [],
          fuel: _fuel,
        ),
      );
      if (!mounted) return;
      final onAdded = widget.onAdded;
      if (onAdded != null) {
        onAdded(context, vehicle);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr.fleetCarAdded)));
        // Owner item 11: the four photos next (when the admin asks them).
        final photos = _rules?.carPhotos ?? const <String>[];
        if (photos.isNotEmpty) {
          await pushSingle(
            context,
            RightToLeftTransition(
              CarPhotosScreen(
                account: widget.account,
                vehicle: vehicle,
                photoTypes: photos,
              ),
            ),
          );
        }
        if (mounted) popOwned(context, vehicle);
      }
    } catch (error) {
      if (!mounted) return;
      if (error is ApiError &&
          (error.detail == 'unknown_make' || error.detail == 'unknown_model')) {
        await _renewCatalogue();
        return;
      }
      setState(
        () => _error = accountErrorMessage(
          error,
          fallback: tr.fleetCouldNotAddCar,
          baseYear: _rules?.baseYear,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = _catalogue;
    final modelOptions = catalogue?.makeById(_makeId.value)?.models;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AccountStyle.appBar(
        context,
        tr.fleetAddCar,
        onBack: _busy ? null : () => maybePopOwned(context),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            _make,
            _model,
            _year,
            _color,
            _plate,
            _seats,
          ]),
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _labelled(
                  tr.make,
                  CarNameField(
                    fieldKey: 'car-make',
                    kind: CarPickKind.make,
                    controller: _make,
                    id: _makeId,
                    options: catalogue?.makes,
                    attribution: catalogue?.attribution,
                    enabled: !_busy,
                  ),
                ),
                _labelled(
                  tr.model,
                  CarNameField(
                    fieldKey: 'car-model',
                    kind: CarPickKind.model,
                    controller: _model,
                    id: _modelId,
                    // Typed make (Annat): Modell is a plain text field. With
                    // the list and no make yet: the picker look, off.
                    options: catalogue == null
                        ? null
                        : _make.text.trim().isEmpty
                        ? const <CarOption>[]
                        : (modelOptions == null || modelOptions.isEmpty
                              ? null
                              : modelOptions),
                    // GM 2026-11-28: the catalogue's attribution shows on the model sheet
                    // too (the models come from the same EEA list).
                    attribution: catalogue?.attribution,
                    // With the list: Modell waits for a make.
                    enabled:
                        !_busy &&
                        (catalogue == null || _make.text.trim().isNotEmpty),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _field(
                        'car-year',
                        tr.year,
                        _year,
                        keyboard: TextInputType.number,
                        formatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(
                        'car-seats',
                        tr.fleetSeats,
                        _seats,
                        keyboard: TextInputType.number,
                        formatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                      ),
                    ),
                  ],
                ),
                _field(
                  'car-color',
                  tr.fleetColour,
                  _color,
                  capitalization: TextCapitalization.words,
                ),
                _field(
                  'car-plate',
                  tr.fleetPlate,
                  _plate,
                  capitalization: TextCapitalization.characters,
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(tr.carFuel, style: CarFormStyle.label()),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final fuel in OnboardingSettings.fuels)
                      CarFuelChip(
                        key: ValueKey('car-fuel-$fuel'),
                        label: fuelLabel(fuel),
                        selected: _fuel == fuel,
                        onSelected: _busy
                            ? null
                            : (on) => setState(() => _fuel = on ? fuel : null),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                // Contract v0.18.5 (G2-D5.3): no ride-type choice here.
                Text(
                  tr.carTypesByMovera,
                  key: const ValueKey('car-types-by-movera'),
                  style: CarFormStyle.hintText(),
                ),
                const SizedBox(height: 12),
                Text(tr.vehDocumentsOnDocs, style: CarFormStyle.hintText()),
                if (_error != null) AccountErrorLine(_error!),
                const SizedBox(height: 20),
                KeepAboveKeyboard(
                  child: CarFormButton(
                    key: const ValueKey('car-save'),
                    label: tr.fleetAddCar,
                    busy: _busy,
                    onPressed: _complete ? _save : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _labelled(String label, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: KeepWordsText(label, style: CarFormStyle.label()),
        ),
        child,
      ],
    ),
  );

  Widget _field(
    String key,
    String label,
    TextEditingController controller, {
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
  }) {
    return _labelled(
      label,
      TextField(
        key: ValueKey(key),
        controller: controller,
        enabled: !_busy,
        keyboardType: keyboard,
        textCapitalization: capitalization,
        inputFormatters: formatters,
        style: CarFormStyle.text(),
        cursorColor: CarFormStyle.ink,
        decoration: CarFormStyle.decoration(),
      ),
    );
  }
}

/// "Petrol", "Diesel", "Hybrid", "Electric" in the app's language.
String fuelLabel(String fuel) => switch (fuel) {
  'petrol' => tr.fuelPetrol,
  'diesel' => tr.fuelDiesel,
  'hybrid' => tr.fuelHybrid,
  _ => tr.fuelElectric,
};
