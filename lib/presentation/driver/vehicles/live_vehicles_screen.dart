import 'package:flutter/material.dart';
import 'package:movera/core/api/comes_back_online.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/fleet_actions.dart';
import 'package:movera/presentation/driver/account/fleet_car_row.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/single_route_entry.dart';

/// Vehicles, live: the fleet's cars (`GET /driver/vehicles`) with the one
/// this driver drives; the owner adds cars here too. A driver account
/// without a fleet sees that the fleet's vehicle details are awaited.
class LiveVehiclesScreen extends StatefulWidget {
  const LiveVehiclesScreen({super.key, required this.account});

  final DriverAccountSession account;

  @override
  State<LiveVehiclesScreen> createState() => _LiveVehiclesScreenState();
}

class _LiveVehiclesScreenState extends State<LiveVehiclesScreen>
    with ComesBackOnline<LiveVehiclesScreen> {
  List<FleetVehicle> _cars = const [];
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    widget.account.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    widget.account.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cars = await widget.account.repository.vehicles();
      if (!mounted) return;
      // The server's active car first (live sweep 2026-11-02 H-2).
      final active = widget.account.account?.vehicleId;
      final sorted = [
        ...cars.where((c) => c.active ?? c.vehicleId == active),
        ...cars.where((c) => !(c.active ?? c.vehicleId == active)),
      ];
      setState(() => _cars = sorted);
      backOnline();
    } catch (error) {
      if (!mounted) return;
      retryWhenOffline(error, _load);
      setState(
        () => _error = accountErrorMessage(error, fallback: tr.acctTryAgain),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pick(FleetVehicle vehicle) async {
    // One pick at a time: a second car tapped meanwhile would race the
    // first on the profile's version (audit Phase 5).
    if (_busyId != null) return;
    setState(() => _busyId = vehicle.vehicleId);
    try {
      if (await pickFleetCar(context, widget.account, vehicle)) await _load();
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _addCar() async {
    await pushSingle(
      context,
      RightToLeftTransition(AddCarScreen(account: widget.account)),
    );
    if (mounted) await _load();
  }

  Future<void> _join() async {
    await pushSingle(
      context,
      RightToLeftTransition(JoinFleetScreen(account: widget.account)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.account.account;
    final owner = me?.fleet?.isOwner ?? false;
    return MoveraPage(
      title: tr.vehicles,
      action: owner
          ? IconButton(
              key: const ValueKey('vehicles-add'),
              tooltip: tr.fleetAddCar,
              onPressed: _addCar,
              icon: const PlusIcon(),
            )
          : null,
      body: RefreshIndicator(
        color: MoveraTokens.of(context).text,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            bottom: 28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: moveraSpaced([
            if (_loading) const MoveraLoadingLine(),
            if (_error != null) ...[
              ErrorNotice(_error!),
              MoveraButtons([
                MoveraButton.white(label: tr.retry, onTap: _load),
              ]),
            ],
            if (me != null && me.awaitsFleet) ...[
              LeadWords(
                tr.holdWaitingFleetVehicle,
                tr.fleetVehiclesAwait,
                titleKey: const ValueKey('vehicles-awaiting-fleet'),
              ),
              MoveraButtons([
                MoveraButton.white(
                  key: const ValueKey('vehicles-join'),
                  label: tr.fleetJoinLink,
                  onTap: _join,
                ),
              ]),
            ] else if (!_loading && _cars.isEmpty && _error == null)
              MoveraNotice(owner ? tr.fleetNoCars : tr.fleetNoCarsMember),
            if (_cars.isNotEmpty)
              ClosePanels([
                for (final car in _cars)
                  MoveraBand(
                    children: [
                      FleetCarRow(
                        vehicle: car,
                        myDriverId: me?.driverId ?? '',
                        activeVehicleId: me?.vehicleId,
                        busy: _busyId == car.vehicleId,
                        owner: owner,
                        ownBand: true,
                        onPick: () => _pick(car),
                      ),
                    ],
                  ),
              ]),
          ]),
        ),
      ),
    );
  }
}
