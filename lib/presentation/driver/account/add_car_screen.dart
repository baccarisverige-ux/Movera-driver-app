import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/account/car_photos_screen.dart';
import 'package:movera/presentation/driver/account/car_picker.dart';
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
    // Driver new design (P3, wadd1.png): the shared page; one band of
    // fields, the notes under it, the main button. While saving, back and X
    // stay on the page (as today's back, off while busy).
    return MoveraPage(
      title: tr.fleetAddCar,
      onBack: _busy ? () {} : () => maybePopOwned(context),
      onClose: _busy ? () {} : null,
      body: ListenableBuilder(
        listenable: Listenable.merge([
          _make,
          _model,
          _year,
          _color,
          _plate,
          _seats,
        ]),
        // Job C (2026-12-01): the fields are not in a lazy list.
        builder: (context, _) => SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: 28 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...moveraSpaced([
                MoveraBand(
                  separator: MoveraSeparator.full,
                  children: [
                    CarNameField(
                      fieldKey: 'car-make',
                      label: tr.make,
                      kind: CarPickKind.make,
                      controller: _make,
                      id: _makeId,
                      options: catalogue?.makes,
                      attribution: catalogue?.attribution,
                      enabled: !_busy,
                    ),
                    CarNameField(
                      fieldKey: 'car-model',
                      label: tr.model,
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
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                          const VerticalDivider(
                            width: 0.98,
                            thickness: 0.98,
                            color: MoveraPageColors.separator,
                          ),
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
                      padding: MoveraField.padding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          KeepWordsText(
                            tr.carFuel,
                            style: MoveraPageText.second,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 7.5,
                            runSpacing: 7.5,
                            children: [
                              for (final fuel in OnboardingSettings.fuels)
                                FuelChoiceChip(
                                  key: ValueKey('car-fuel-$fuel'),
                                  label: fuelLabel(fuel),
                                  selected: _fuel == fuel,
                                  onTap: _busy
                                      ? null
                                      : () => setState(
                                          () => _fuel = _fuel == fuel
                                              ? null
                                              : fuel,
                                        ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // Contract v0.18.5 (G2-D5.3): no ride-type choice here.
                MoveraNotice(
                  tr.carTypesByMovera,
                  textKey: const ValueKey('car-types-by-movera'),
                ),
              ]),
              MoveraNotice(tr.vehDocumentsOnDocs),
              if (_error != null) ...[
                const SizedBox(height: 14),
                MoveraInset(
                  child: KeepWordsText(
                    _error!,
                    style: MoveraPageText.notice.copyWith(
                      color: MoveraPageColors.red,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              KeepAboveKeyboard(
                child: MoveraButtons([
                  MoveraButton(
                    key: const ValueKey('car-save'),
                    label: tr.fleetAddCar,
                    busy: _busy,
                    onTap: _complete ? _save : null,
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    String key,
    String label,
    TextEditingController controller, {
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
  }) {
    return MoveraField(
      key: ValueKey(key),
      label: label,
      controller: controller,
      enabled: !_busy,
      keyboardType: keyboard,
      textCapitalization: capitalization,
      inputFormatters: formatters,
    );
  }
}

/// wadd1.png: one fuel choice. The look of the shared [MoveraChoiceChip];
/// here until 3B has it, because the shared chip's word can break at large
/// text ("Électrique", text 2.0, 320 wide): its words stay whole here.
class FuelChoiceChip extends StatelessWidget {
  const FuelChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? Colors.white : MoveraPageColors.ink;
    return Semantics(
      selected: selected,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: selected
              ? MoveraPageColors.blue
              : MoveraPageColors.body,
          foregroundColor: ink,
          elevation: 0,
          minimumSize: const Size(44, 32.6),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
          shape: const StadiumBorder(),
        ),
        child: KeepWordsText(
          label,
          style: MoveraPageText.style(14, weight: FontWeight.w500, color: ink),
        ),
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
