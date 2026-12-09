import 'package:flutter/material.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/vehicle/vehicle_features.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/widgets/owned_route_exit.dart';

/// "My car features" (Rules plan/NEWCAT-STEPS-S1.md D-4 DRIVER, mockup
/// plan/mockups/newcat-driver-vehicle-features.png): the driver switches on
/// what the car has for the new categories. A feature switched on shows
/// "Waiting for admin" until admin approves it; rides with it come only
/// after approval.
class CarFeaturesScreen extends StatefulWidget {
  CarFeaturesScreen({super.key, VehicleFeaturesRepository? repository})
    : repository = repository ?? FixtureVehicleFeaturesRepository.instance;

  final VehicleFeaturesRepository repository;

  @override
  State<CarFeaturesScreen> createState() => _CarFeaturesScreenState();
}

class _CarFeaturesScreenState extends State<CarFeaturesScreen> {
  CarFeatures? _car;
  Set<VehicleFeature> _on = {};
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final car = await widget.repository.load();
      if (!mounted) return;
      setState(() => _show(car));
    } catch (_) {
      if (mounted) setState(() => _error = tr.acctTryAgain);
    }
  }

  void _show(CarFeatures car) {
    _car = car;
    _on = {
      for (final s in car.features)
        if (s.on) s.feature,
    };
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final car = await widget.repository.save({..._on});
      if (!mounted) return;
      setState(() => _show(car));
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(tr.carFeaturesSaved)));
    } catch (_) {
      if (mounted) setState(() => _error = tr.acctTryAgain);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String _title(VehicleFeature f) => switch (f) {
    VehicleFeature.wheelchairRamp => tr.carFeatureWheelchairRamp,
    VehicleFeature.boosterSeat => tr.carFeatureBoosterSeat,
    VehicleFeature.petsAllowed => tr.carFeaturePetsAllowed,
    VehicleFeature.fullyElectric => tr.carFeatureFullyElectric,
  };

  static String _hint(VehicleFeature f) => switch (f) {
    VehicleFeature.wheelchairRamp => tr.carFeatureWheelchairRampHint,
    VehicleFeature.boosterSeat => tr.carFeatureBoosterSeatHint,
    VehicleFeature.petsAllowed => tr.carFeaturePetsAllowedHint,
    VehicleFeature.fullyElectric => tr.carFeatureFullyElectricHint,
  };

  /// What the row shows now: the saved status, or "Waiting for admin" for
  /// a feature just switched on (it will need admin's approval).
  FeatureState _state(VehicleFeature f) => _car!.withOn(_on).of(f);

  @override
  Widget build(BuildContext context) {
    final car = _car;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AccountStyle.appBar(
        context,
        '',
        onBack: () => maybePopOwned(context),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr.carFeaturesTitle,
                style: AccountStyle.title().copyWith(fontSize: 32),
              ),
              if (car != null && car.vehicleLine.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  car.vehicleLine,
                  key: const ValueKey('car-features-vehicle'),
                  style: AccountStyle.hint().copyWith(fontSize: 16),
                ),
              ],
              const SizedBox(height: 16),
              if (car == null && _error == null)
                const LinearProgressIndicator(color: AccountStyle.ink),
              if (car != null)
                for (final f in VehicleFeature.values) _row(f),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F1F3),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr.carFeaturesAdminTitle,
                      style: AccountStyle.rowTitle(),
                    ),
                    const SizedBox(height: 6),
                    Text(tr.carFeaturesAdminBody, style: AccountStyle.hint()),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                AccountErrorLine(_error!),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: AccountButton(
          key: const ValueKey('car-features-save'),
          label: tr.carFeaturesSave,
          busy: _saving,
          onPressed: car == null ? null : _save,
        ),
      ),
    );
  }

  Widget _row(VehicleFeature f) {
    final state = _state(f);
    final status = state.approved
        ? (tr.carFeatureApproved, AccountStyle.green)
        : state.waiting
        ? (tr.carFeatureWaitingForAdmin, AccountStyle.amber)
        : null;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AccountStyle.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_title(f), style: AccountStyle.rowTitle()),
                const SizedBox(height: 4),
                Text(_hint(f), style: AccountStyle.hint()),
                if (status != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    status.$1,
                    key: ValueKey('car-feature-status-${f.key}'),
                    style: AccountStyle.hint().copyWith(color: status.$2),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            key: ValueKey('car-feature-${f.key}'),
            value: _on.contains(f),
            activeTrackColor: AccountStyle.green,
            activeThumbColor: Colors.white,
            onChanged: _saving
                ? null
                : (v) => setState(() => v ? _on.add(f) : _on.remove(f)),
          ),
        ],
      ),
    );
  }
}
