import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/vehicle/local_vehicle_store.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/vehicles/live_vehicles_screen.dart';
import 'package:movera/presentation/driver/add%20vehicle/add_vehicle.dart';

class DriverVehicles extends StatefulWidget {
  const DriverVehicles({super.key});

  @override
  State<DriverVehicles> createState() => _DriverVehiclesState();
}

class _DriverVehiclesState extends State<DriverVehicles> {
  final _store = LocalVehicleStore();
  List<Map<String, dynamic>> _vehicles = [];
  bool _failed = false;
  bool _loading = true;
  bool _restoring = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted || _restoring) return;
    _restoring = true;
    setState(() => _loading = true);
    try {
      final rows = await _store.list();
      if (mounted) {
        setState(() {
          _vehicles = rows;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _restoring = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Widget page) async {
    await pushSingle(context, MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    // Round 4 (live): the fleet's cars from the server, with the pick.
    if (DriverRuntimeConfig.current.authRequired) {
      final session = accountSessionOf(context);
      if (session != null) return LiveVehiclesScreen(account: session);
    }
    final off = _loading || _failed;
    return MoveraPage(
      title: tr.vehicles,
      action: IconButton(
        tooltip: tr.addVehicle,
        onPressed: off ? null : () => _open(const AddVehicle()),
        icon: PlusIcon(
          color: off
              ? MoveraTokens.of(context).textMuted
              : MoveraTokens.of(context).text,
        ),
      ),
      children: [
        if (_loading) const MoveraLoadingLine(),
        if (_failed)
          MoveraButtons([
            MoveraButton.white(
              label: tr.vehCouldNotLoadDrafts,
              onTap: _loading ? null : _load,
            ),
          ]),
        MoveraNotice(tr.vehLocalDraftsNotVerified),
        ClosePanels([
          for (final vehicle in _vehicles)
            MoveraBand(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(15.64, 14.3, 15.64, 14.3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FleetWords(
                        title:
                            '${vehicle['year']} ${vehicle['make']} '
                            '${vehicle['model']}',
                        strong: true,
                        below: [vehicle['plate'] as String, tr.vehTripsOnly],
                      ),
                      const SizedBox(height: 11.7),
                      MoveraButton.white(
                        label: tr.vehManageVehicles,
                        height: 44,
                        onTap: off
                            ? null
                            : () => _open(
                                VehicleDocuments(
                                  vehicleId: vehicle['id'] as String,
                                  make: vehicle['make'] as String,
                                  model: vehicle['model'] as String,
                                  year: vehicle['year'] as String,
                                  plate: vehicle['plate'] as String,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          MoveraBand(
            children: [
              MoveraRow(
                title: tr.vehExploreOpportunities,
                subtitle: tr.vehConnectFleetPartner,
              ),
            ],
          ),
        ]),
      ],
    );
  }
}
