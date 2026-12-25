/// The short words of a Home sheet reminder in a list (owner 2026-12-23,
/// "any message come on this sheet must be like this design"): a name, one
/// status line, and the long explanation in grey under it. The full
/// sentence stays `reminderWords` (screen readers, the island, the hold
/// headline and a reminder that is alone on the sheet).
library;

import 'package:flutter/foundation.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';

@immutable
class ReminderRowWords {
  const ReminderRowWords(this.name, this.status, {this.detail, this.action});

  final String name;
  final String status;
  final String? detail;
  final String? action;
}

/// The row of [reminder]; [words] are its full words. A kind this app does
/// not know keeps its document's name (or "Reminder") and a general status.
ReminderRowWords reminderRowWords(
  DriverReminder reminder, {
  required ReminderWords words,
  required String Function(String type) nameOf,
  String? Function(String vehicleId)? carName,
}) {
  final type = reminder.documentType;
  final vehicleId = reminder.vehicleId;
  String ofCar(String name) {
    final car = reminder.scope == 'vehicle' && vehicleId != null
        ? carName?.call(vehicleId)
        : null;
    return car == null || car.isEmpty ? name : tr.remDocOfCar(name, car);
  }

  final document = ofCar(type == null ? tr.documents : nameOf(type));
  ReminderRowWords row(String name, String status, {String? detail}) =>
      ReminderRowWords(
        name,
        status,
        detail: detail ?? words.detail,
        action: words.action,
      );
  return switch (reminder.kind) {
    'document_needed' => row(document, tr.swDocumentStatusMissing),
    'document_rejected' => row(document, tr.homeRowNotApproved),
    'document_expired' => row(document, tr.swDocumentStatusExpired),
    'document_expiring' => row(
      document,
      tr.homeRowExpires(reminderDaysLabel(reminder.daysLeft ?? 0)),
    ),
    'document_in_review' => row(document, tr.homeRowMoveraChecks),
    'info_session_waiting' || 'info_session_checking' => ReminderRowWords(
      document,
      tr.docWaitingForApproval,
      action: words.action,
    ),
    // Its detail is "Waiting for Movera": it is the status itself.
    'admin_check_waiting' => ReminderRowWords(
      document,
      tr.swDocumentStatusWaitingForMovera,
      action: words.action,
    ),
    'vehicle_photos_needed' => row(
      ofCar(tr.homeRowCarPhotos),
      // The car stands in the name.
      reminderWords(reminder, nameOf: nameOf).title,
    ),
    'account_not_active' => row(tr.account, words.title),
    'fleet_no_car' => row(tr.vehicle, words.title),
    'fleet_not_approved' ||
    'fleet_no_approved_car' => row(tr.myFleet, words.title),
    'no_vehicle' => ReminderRowWords(
      tr.vehicle,
      words.title,
      action: words.action == null ? null : tr.homeRowChoose,
    ),
    'no_fleet' => row(tr.myFleet, tr.homeRowNoFleet, detail: words.title),
    'fleet_invitation' => row(
      reminder.fleetName ?? tr.myFleet,
      tr.homeRowInvited,
    ),
    'email_not_verified' => ReminderRowWords(
      tr.acctEmail,
      tr.homeRowNotVerified,
      action: words.action == null ? null : tr.authVerify,
    ),
    DriverReminder.owesMoveraKind => row(
      tr.homeRowDebt,
      tr.homeRowOwes(
        reminder.owed?.formatted ?? '',
        reminder.limit?.formatted ?? '',
      ),
      detail: tr.homeRowOwesDetail,
    ),
    _ => row(
      type == null ? tr.reminder : document,
      reminder.level == ReminderLevel.waiting
          ? tr.swDocumentStatusWaitingForMovera
          : tr.homeRowToDo,
    ),
  };
}
