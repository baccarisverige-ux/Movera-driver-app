/// Contract v0.17.0 §25 (`contract.json#driverOnboarding.reminders`),
/// owner decisions of 2026-10-29, driver group 2 items 1, 2, 3, 8 and 9:
/// what the Home sheet "Important reminders (N)" shows, one line per issue
/// with tap-to-fix, from `GET /driver/reminders`. Red lines block going
/// online, orange ones are due soon (from the admin's first warning day,
/// 30 by default), the rest wait on Movera. The same list says why an
/// account that is not active cannot go online (group 1).
library;

import 'package:flutter/foundation.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';

String? _text(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

/// A contract `Money`, or null when it is missing or malformed.
Money? _money(Object? value) {
  if (value is! Map) return null;
  try {
    return Money.fromJson(Map<String, dynamic>.from(value));
  } on FormatException {
    return null;
  }
}

enum ReminderLevel {
  /// Red: going online is refused until it is fixed.
  blocksOnline,

  /// Orange: expires within the warning window, still works.
  dueSoon,

  /// Nothing to do; Movera acts next.
  waiting;

  static ReminderLevel of(Object? wire) => switch (wire) {
    'blocks_online' => blocksOnline,
    'due_soon' => dueSoon,
    _ => waiting,
  };
}

/// Where a tap on a line goes (`ReminderFix.target`).
enum ReminderFixTarget {
  /// The document's upload guide.
  document,

  /// "How to book your info session" (content slot driver-info-session).
  infoSession,

  /// My fleet › cars (the owner adds or finishes a car).
  fleetVehicles,

  /// The fleet's car list, to pick one.
  pickVehicle,

  /// Contract v0.18.3 (R4): My fleet › Join a fleet.
  joinFleet,

  /// Contract v0.18.3 (R4): My fleet › Start my own company.
  startCompany,

  /// Contract v0.18.5 (G2-D5.6): accept the fleet's invitation
  /// (`POST /driver/fleet/invitations/{invitationId}/accept`).
  acceptInvitation,

  /// Contract v0.18.5 (G2-D5.6): decline it (`…/decline`).
  declineInvitation,

  /// Contract v0.18.76 (G30): Account › E-mail, the code check with his
  /// address filled (`reminders.kinds.email_not_verified`).
  verifyEmail;

  static ReminderFixTarget? of(Object? wire) => switch (wire) {
    'document' => document,
    'info_session' => infoSession,
    'fleet_vehicles' => fleetVehicles,
    'pick_vehicle' => pickVehicle,
    'join_fleet' => joinFleet,
    'start_company' => startCompany,
    'accept_invitation' => acceptInvitation,
    'decline_invitation' => declineInvitation,
    'verify_email' => verifyEmail,
    _ => null,
  };
}

@immutable
class ReminderFix {
  const ReminderFix({
    required this.target,
    this.documentType,
    this.scope,
    this.vehicleId,
    this.contentSlot,
    this.invitationId,
  });

  static ReminderFix? fromJson(Object? json) {
    if (json is! Map) return null;
    final target = ReminderFixTarget.of(json['target']);
    if (target == null) return null;
    return ReminderFix(
      target: target,
      documentType: _text(json['documentType']),
      scope: _text(json['scope']),
      vehicleId: _text(json['vehicleId']),
      contentSlot: _text(json['contentSlot']),
      invitationId: _text(json['invitationId']),
    );
  }

  final ReminderFixTarget target;
  final String? documentType;
  final String? scope;
  final String? vehicleId;
  final String? contentSlot;

  /// v0.18.5: the invitation an accept / decline button answers.
  final String? invitationId;
}

/// `DriverReminder`.
@immutable
class DriverReminder {
  const DriverReminder({
    required this.kind,
    required this.level,
    this.scope,
    this.documentType,
    this.documentTypes,
    this.documentId,
    this.vehicleId,
    this.status,
    this.expiresAt,
    this.daysLeft,
    this.reviewNote,
    this.fix,
    this.actions = const [],
    this.renewalStatus,
    this.invitationId,
    this.fleetName,
    this.owed,
    this.limit,
  });

  /// Contract v0.18.84 (`debtModel.driverOwes.homeLine`): he owes Movera
  /// at or over his country's owes-limit, so he gets no cash trips.
  static const owesMoveraKind = 'owes_movera_over_limit';

  factory DriverReminder.fromJson(Map<String, dynamic> json) => DriverReminder(
    kind: _text(json['kind']) ?? '',
    // v0.18.84: the owes-limit line is an orange warning; it never keeps
    // the driver offline (driverOwes.cashOffers "going online is never
    // refused by it"), whatever level a server sends with it.
    level: _text(json['kind']) == owesMoveraKind
        ? ReminderLevel.dueSoon
        : ReminderLevel.of(json['level']),
    scope: _text(json['scope']),
    documentType: _text(json['documentType']),
    documentTypes: switch (json['documentTypes']) {
      final List<Object?> raw => [
        for (final type in raw)
          if (_text(type) case final text?) text,
      ],
      _ => null,
    },
    documentId: _text(json['documentId']),
    vehicleId: _text(json['vehicleId']),
    status: _text(json['status']),
    expiresAt: json['expiresAt'] is String
        ? DateTime.tryParse(json['expiresAt'] as String)?.toUtc()
        : null,
    daysLeft: json['daysLeft'] is num
        ? (json['daysLeft'] as num).toInt()
        : null,
    reviewNote: _text(json['reviewNote']),
    fix: ReminderFix.fromJson(json['fix']),
    actions: [
      if (json['actions'] case final List<Object?> raw)
        for (final row in raw)
          if (ReminderFix.fromJson(row) case final action?) action,
    ],
    renewalStatus: _text(json['renewalStatus']),
    invitationId: _text(json['invitationId']),
    fleetName: _text(json['fleetName']),
    owed: _money(json['owed']),
    limit: _money(json['limit']),
  );

  /// `document_needed`, `document_expiring`, `fleet_no_approved_car`, …
  final String kind;
  final ReminderLevel level;

  /// `driver`, `fleet` or `vehicle`.
  final String? scope;
  final String? documentType;

  /// v0.18.252 (`reminders.photosList`), on a vehicle_photos_needed line
  /// only: every car photo type still missing, in the required order.
  /// Null from an older server.
  final List<String>? documentTypes;
  final String? documentId;
  final String? vehicleId;

  /// The shown document state, e.g. `waiting_for_movera`.
  final String? status;
  final DateTime? expiresAt;
  final int? daysLeft;
  final String? reviewNote;
  final ReminderFix? fix;

  /// Contract v0.18.3 (R4): the line's buttons, in order (`no_fleet`:
  /// Join a fleet, Start my own company); [fix] stays the tap on the line.
  final List<ReminderFix> actions;

  /// Contract v0.18.5 (G2-D1): on an expiring / expired line, the renewal
  /// the driver sent: `in_review` or `rejected` (the level never changes:
  /// a renewal does not unblock).
  final String? renewalStatus;

  /// Contract v0.18.5 (G2-D5.6): a `fleet_invitation` line's invitation
  /// and the fleet's name.
  final String? invitationId;
  final String? fleetName;

  /// v0.18.84 `owes_movera_over_limit`: what he owes Movera now and his
  /// country's owes-limit, both as the server sent them (never worked out
  /// on the phone).
  final Money? owed;
  final Money? limit;

  bool get blocksOnline => level == ReminderLevel.blocksOnline;
}

/// `DriverReminderList`, in the server's order (red, orange, waiting).
@immutable
class DriverReminderList {
  const DriverReminderList(this.items);

  static const empty = DriverReminderList([]);

  factory DriverReminderList.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    final items = [
      if (raw is List)
        for (final row in raw)
          if (row is Map)
            DriverReminder.fromJson(Map<String, dynamic>.from(row)),
    ];
    // The server sends them in order; keep the levels together anyway.
    final ordered = [
      for (final level in ReminderLevel.values)
        for (final item in items)
          if (item.level == level) item,
    ];
    return DriverReminderList(ordered);
  }

  final List<DriverReminder> items;

  /// Owner decision 19: car-document lines are the fleet owner's; a member
  /// driver gets none (the server also leaves them out).
  DriverReminderList forViewer({required bool owner}) => owner
      ? this
      : DriverReminderList([
          for (final item in items)
            if (item.scope != 'vehicle') item,
        ]);

  int get count => items.length;
  bool get isEmpty => items.isEmpty;

  /// Lines with level blocks_online.
  int get blocksOnline => items.where((item) => item.blocksOnline).length;

  DriverReminder? get firstBlocking {
    for (final item in items) {
      if (item.blocksOnline) return item;
    }
    return null;
  }
}

/// The Home sheet's reminders for the session: read when Home opens, comes
/// back on top, the app returns or a document goes up; the last list stays
/// when a read fails. The demo never reads it (empty).
class DriverRemindersStore extends ChangeNotifier {
  DriverRemindersStore();

  static DriverRemindersStore instance = DriverRemindersStore();

  DriverReminderList _list = DriverReminderList.empty;
  Future<DriverReminderList>? _loading;

  /// Job 40 (L-LATE-ANSWERS-ALL): raised by [clear]; an answer asked
  /// before a sign-out is dropped when it comes after it.
  int _cleared = 0;
  bool _loaded = false;
  Map<String, String> _plates = const {};
  Future<void>? _platesLoading;

  /// The plate of the car a line is about, or null when not known.
  String? plateOf(String vehicleId) {
    final plate = _plates[vehicleId];
    return plate == null || plate.isEmpty ? null : plate;
  }

  /// The server's lines carry only the car's id. [load] (id to plate) runs
  /// when a line is about a car not asked for yet; a car the answer does not
  /// have is not asked for again.
  Future<void> readPlates(Future<Map<String, String>> Function() load) {
    final active = _platesLoading;
    if (active != null) return active;
    final wanted = {
      for (final item in items)
        if (item.scope == 'vehicle') ?item.vehicleId,
    };
    if (wanted.every(_plates.containsKey)) return Future.value();
    final before = _plates;
    late final Future<void> pending;
    pending = load().then((plates) {
      // Signed out meanwhile: these are the last driver's cars.
      if (!identical(_platesLoading, pending)) return;
      _plates = {...before, for (final id in wanted) id: '', ...plates};
      notifyListeners();
    });
    _platesLoading = pending;
    pending.whenComplete(() {
      if (identical(_platesLoading, pending)) _platesLoading = null;
    }).ignore();
    return pending;
  }

  DriverReminderList get list => _list;
  List<DriverReminder> get items => _list.items;

  /// True once a list came from the server.
  bool get loaded => _loaded;

  /// True while a red line keeps the driver offline.
  bool get blocksOnline => _list.blocksOnline > 0;

  DriverReminder? get firstBlocking => _list.firstBlocking;

  /// One read at a time.
  Future<DriverReminderList> refresh(
    Future<DriverReminderList> Function() load,
  ) {
    final active = _loading;
    if (active != null) return active;
    final cleared = _cleared;
    final pending = load().then((list) {
      if (cleared != _cleared) throw StateError('Signed out meanwhile');
      return replace(list);
    });
    _loading = pending;
    pending.whenComplete(() {
      if (identical(_loading, pending)) _loading = null;
    }).ignore();
    return pending;
  }

  DriverReminderList replace(DriverReminderList list) {
    _list = list;
    _loaded = true;
    notifyListeners();
    return list;
  }

  void clear() {
    _cleared++;
    _loading = null;
    _list = DriverReminderList.empty;
    _loaded = false;
    _plates = const {};
    _platesLoading = null;
    notifyListeners();
  }
}

/// One line's words: what is wrong and, when there is a fix, the button.
@immutable
class ReminderWords {
  const ReminderWords(this.title, {this.detail, this.action});

  final String title;
  final String? detail;
  final String? action;
}

/// The label of a line's button (`reminders.texts.actions`).
String reminderActionLabel(ReminderFixTarget target) => switch (target) {
  ReminderFixTarget.joinFleet => tr.remActionJoinFleet,
  ReminderFixTarget.startCompany => tr.remActionStartCompany,
  ReminderFixTarget.document => tr.remUpload,
  ReminderFixTarget.infoSession => tr.infoHowToBookShort,
  ReminderFixTarget.fleetVehicles => tr.myFleet,
  ReminderFixTarget.pickVehicle => tr.fleetChooseCar,
  ReminderFixTarget.acceptInvitation => tr.remActionAcceptInvitation,
  ReminderFixTarget.declineInvitation => tr.remActionDeclineInvitation,
  ReminderFixTarget.verifyEmail => tr.contactVerifyEmail,
};

/// R10 (owner 2026-10-30, "Bank details were rejected"): an English name
/// that is a plural ("Bank details", "Company bank details (RIB)") takes
/// "were" / "are" / "have".
bool _pluralName(String english) => RegExp(
  r'\b(details|papers|documents)\b',
  caseSensitive: false,
).hasMatch(english);

/// The words of [reminder]. [nameOf] names a document type in the app's
/// language (the admin's texts, custom types included); [carName] names
/// a car by its id ("ABC 123"), null when unknown; [owner] is the fleet
/// owner (the fleet_no_approved_car fix is his); [active] is false while
/// the account waits for Movera (no "go online" words then, R10).
ReminderWords reminderWords(
  DriverReminder reminder, {
  required String Function(String type) nameOf,
  String? Function(String vehicleId)? carName,
  bool owner = false,
  bool active = true,
  bool ownerOfPendingFleet = false,
}) {
  final type = reminder.documentType;
  // v0.18.252 (L-PHOTOS-MISSING-LIST): the photos still missing, when the
  // server names them and not all four are missing; else (an older server
  // names only the first) the line is about all four, as before.
  final missingPhotos = reminder.kind == 'vehicle_photos_needed'
      ? reminder.documentTypes
      : null;
  final somePhotos =
      missingPhotos != null &&
      missingPhotos.isNotEmpty &&
      missingPhotos.length < 4;
  var document = somePhotos
      ? missingPhotos.map(nameOf).join(', ')
      : reminder.kind == 'vehicle_photos_needed'
      ? tr.remCarPhotos
      : type == null
      ? tr.documents
      : nameOf(type);
  // Only the English lines change with it (sv / fr read the same).
  final plural = somePhotos
      ? (missingPhotos.length > 1 ? 'yes' : 'no')
      : _pluralName(document)
      ? 'yes'
      : 'no';
  final vehicleId = reminder.vehicleId;
  if (reminder.scope == 'vehicle' && vehicleId != null) {
    final car = carName?.call(vehicleId);
    if (car != null && car.isNotEmpty) document = tr.remDocOfCar(document, car);
  }
  return switch (reminder.kind) {
    'document_needed' => ReminderWords(
      tr.remDocumentNeeded(document, plural),
      action: tr.remUpload,
    ),
    'document_rejected' => ReminderWords(
      tr.remDocumentRejected(document, plural),
      detail: reminder.reviewNote,
      action: tr.remUploadNew,
    ),
    // v0.18.5 (G2-D1): the renewal the driver already sent is said; the
    // line keeps its colour (only Movera's approval unblocks).
    'document_expired' when reminder.renewalStatus == 'in_review' =>
      ReminderWords(
        tr.remDocumentExpired(document, plural),
        detail: tr.remRenewalInReview,
      ),
    'document_expiring' when reminder.renewalStatus == 'in_review' =>
      ReminderWords(
        tr.remDocumentExpiring(
          document,
          _daysLabel(reminder.daysLeft ?? 0),
          plural,
        ),
        detail: tr.remRenewalInReview,
      ),
    'document_expired' => ReminderWords(
      tr.remDocumentExpired(document, plural),
      detail: reminder.renewalStatus == 'rejected'
          ? _rejectedRenewal(reminder.reviewNote)
          : reminder.blocksOnline
          ? tr.remCantGoOnlineUntil
          : null,
      action: tr.remUploadNew,
    ),
    'document_expiring' => ReminderWords(
      tr.remDocumentExpiring(
        document,
        _daysLabel(reminder.daysLeft ?? 0),
        plural,
      ),
      detail: reminder.renewalStatus == 'rejected'
          ? _rejectedRenewal(reminder.reviewNote)
          : null,
      action: tr.remUploadNew,
    ),
    // v0.18.5 (G2-D5.6): "<Fleet> invited you", Accept / Decline.
    'fleet_invitation' => ReminderWords(
      tr.remFleetInvitation(reminder.fleetName ?? tr.myFleet),
    ),
    'document_in_review' => ReminderWords(tr.remDocumentInReview(document)),
    // Owner decision 16: every car needs its four photos approved.
    // v0.18.252: only the missing photos named, in the "missing" line that
    // every other document uses; the sentence of all four is not said.
    'vehicle_photos_needed' when somePhotos => ReminderWords(
      tr.remDocumentNeeded(document, plural),
      detail: active ? tr.remCarPhotosBlocked : null,
      action: reminder.fix == null ? null : tr.remUpload,
    ),
    'vehicle_photos_needed' => ReminderWords(
      document,
      detail: active
          ? '${tr.remCarPhotosWhich} ${tr.remCarPhotosBlocked}'
          : tr.remCarPhotosWhich,
      action: reminder.fix == null ? null : tr.remUpload,
    ),
    'info_session_waiting' => ReminderWords(
      document,
      detail: tr.swDocumentStatusWaitingForMovera,
      action: tr.infoHowToBookShort,
    ),
    // v0.18.240: only to an app that claims it, where the identity check is
    // on: a person at Movera looks at his scan; nothing for him to do.
    'info_session_checking' => ReminderWords(
      document,
      detail: tr.swDocumentStatusWaitingForMovera,
    ),
    'admin_check_waiting' => ReminderWords(
      document,
      detail: tr.swDocumentStatusWaitingForMovera,
    ),
    'account_not_active' => ReminderWords(
      tr.remAccountNotActive,
      detail: tr.remAccountNotActiveDetail,
    ),
    // Contract v0.18.159 (fleetNeedsCar, owner 2026-11-24 mockup A): the
    // fleet owner with no car yet: red, "Add car" opens My fleet › Add car.
    'fleet_no_car' => ReminderWords(
      tr.remFleetNoCar,
      detail: tr.remFleetNoCarDetail,
      action: reminder.fix == null ? null : tr.fleetAddCar,
    ),
    // v0.18.159 (mockup A, review M3): only the owner of a PENDING fleet
    // reads that Movera reviews after car + documents; members and
    // rejected / blocked fleets keep the title-only line.
    'fleet_not_approved' => ReminderWords(
      tr.remFleetNotApproved,
      detail: ownerOfPendingFleet ? tr.remFleetNotApprovedDetail : null,
    ),
    'fleet_no_approved_car' => ReminderWords(
      tr.remFleetNoApprovedCar,
      detail: owner
          ? tr.remFleetNoApprovedCarOwner
          : tr.remFleetNoApprovedCarMember,
      action: reminder.fix == null ? null : tr.myFleet,
    ),
    'no_vehicle' => ReminderWords(
      active ? tr.remNoVehicle : tr.remNoVehicleNotActive,
      action: tr.fleetChooseCar,
    ),
    // Contract v0.18.3 (R4): an account of type driver in no fleet.
    'no_fleet' => ReminderWords(
      tr.remNoFleet,
      action: reminder.actions.isEmpty && reminder.fix != null
          ? tr.remActionJoinFleet
          : null,
    ),
    // Contract v0.18.76 (G30, owner Q3 + S2): the server picks the level;
    // red (blocks_online) only while his country needs a verified e-mail
    // for approval and he was never active: "needed for approval".
    'email_not_verified' => ReminderWords(
      reminder.blocksOnline
          ? tr.remEmailNotVerifiedApproval
          : tr.remEmailNotVerified,
      action: reminder.fix == null ? null : tr.contactVerifyEmail,
    ),
    // Contract v0.18.84 (owner Q-S5-1 + 2026-11-13 14:54): orange, no fix
    // target (he pays Movera outside the app); the server's amounts.
    DriverReminder.owesMoveraKind => ReminderWords(
      tr.remOwesMoveraOverLimit(
        reminder.owed?.formatted ?? '',
        reminder.limit?.formatted ?? '',
      ),
    ),
    _ => ReminderWords(
      document,
      action: reminder.fix == null ? null : tr.remOpen,
    ),
  };
}

/// v0.18.5 (G2-D1): the renewal was rejected, and why when Movera said.
String _rejectedRenewal(String? note) =>
    note == null ? tr.remRenewalRejected : '${tr.remRenewalRejected}: $note';

/// "in 12 days", "tomorrow", "today".
String _daysLabel(int days) => switch (days) {
  <= 0 => tr.todayLower,
  1 => tr.tomorrowLower,
  _ => tr.inDaysCount(days),
};

/// R10 (owner 2026-10-30, "HOLD text matches the real reason"): the first
/// line of the hold sheet: the first red reminder ("Join a fleet…",
/// "Driving licence is missing"), else "your account is being checked"
/// (never "upload your documents" when every document is uploaded).
String holdHeadline(
  DriverReminderList list, {
  required String Function(String type) nameOf,
  bool owner = false,
}) {
  final first = list.firstBlocking;
  if (first == null) return tr.holdAccountChecking;
  return reminderWords(
    first,
    nameOf: nameOf,
    owner: owner,
    active: false,
  ).title;
}
