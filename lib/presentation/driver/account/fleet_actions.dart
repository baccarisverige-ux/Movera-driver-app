import 'package:flutter/material.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';

/// `PATCH /driver/profile { vehicleId }`: the driver picks [vehicle]. A car
/// another driver is out with is refused (`vehicle_in_use`); a stale
/// profile version is read again and the pick retried once. Says what
/// went wrong in a snackbar; true when the car is now the driver's.
Future<bool> pickFleetCar(
  BuildContext context,
  DriverAccountSession session,
  FleetVehicle vehicle,
) async {
  final repository = session.repository;
  var version = session.account?.version ?? 1;
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      session.replace(await repository.pickVehicle(vehicle.vehicleId, version));
      return true;
    } catch (error) {
      final message = accountErrorMessage(
        error,
        fallback: tr.fleetCouldNotPick,
      );
      if (message == tr.acctChangedReload && attempt == 0) {
        try {
          version = (await session.refresh()).version;
          continue;
        } catch (_) {
          // The message below says to refresh.
        }
      }
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
      return false;
    }
  }
  return false;
}

/// A yes/no question of the account screens: what happens is the sheet's
/// title and its button, the question stands under it.
Future<bool> confirmAccountAction(
  BuildContext context, {
  required String question,
  required String yes,
  bool red = false,
}) => askInSheet(
  context,
  title: yes,
  body: question,
  yes: yes,
  no: tr.cancel,
  red: red,
  yesKey: const ValueKey('confirm-yes'),
);
