/// The driver's account as the server keeps it (contract v0.5.3 §14:
/// `Driver`, `Fleet`, `FleetView`, `Vehicle`, `Document`).
library;

import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/notifications/notice_groups.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/bank_details.dart';

String? _text(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

List<String> _strings(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is String) item,
];

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

int _whole(Object? value, [int fallback = 0]) =>
    value is num ? value.toInt() : fallback;

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

/// `DocumentSummary` on a driver or a car.
class DocumentSummary {
  const DocumentSummary({
    required this.documentId,
    required this.type,
    required this.status,
    this.expiresAt,
    this.renewalOf,
  });

  factory DocumentSummary.fromJson(Map<String, dynamic> json) =>
      DocumentSummary(
        documentId: _text(json['documentId']) ?? '',
        type: _text(json['type']) ?? '',
        status: _text(json['status']) ?? 'missing',
        expiresAt: _time(json['expiresAt']),
        renewalOf: _text(json['renewalOf']),
      );

  final String documentId;
  final String type;

  /// `missing`, `in_review`, `approved`, `rejected`, `expired`.
  final String status;
  final DateTime? expiresAt;

  /// Contract v0.18.5 (G2-D1): a renewal waiting next to the approved
  /// document it renews (that document's id); null for the document
  /// itself.
  final String? renewalOf;

  bool get isRenewal => renewalOf != null;
}

/// `Document`, as `GET /driver/documents` and an upload answer it.
class AccountDocument {
  const AccountDocument({
    required this.documentId,
    required this.ownerId,
    required this.type,
    required this.status,
    required this.version,
    this.expiresAt,
    this.fileUrl,
    this.fileName,
    this.mediaType,
    this.uploadedAt,
    this.reviewNote,
    this.renewalOf,
  });

  factory AccountDocument.fromJson(Map<String, dynamic> json) =>
      AccountDocument(
        documentId: _text(json['documentId']) ?? '',
        ownerId: _text(json['ownerId']) ?? '',
        type: _text(json['type']) ?? '',
        status: _text(json['status']) ?? 'missing',
        version: _whole(json['version'], 1),
        expiresAt: _time(json['expiresAt']),
        fileUrl: _text(json['fileUrl']),
        fileName: _text(json['fileName']),
        mediaType: _text(json['mediaType']),
        uploadedAt: _time(json['uploadedAt']),
        reviewNote: _text(json['reviewNote']),
        renewalOf: _text(json['renewalOf']),
      );

  final String documentId;

  /// The driverId, or the vehicleId of a car document.
  final String ownerId;
  final String type;
  final String status;
  final int version;
  final DateTime? expiresAt;
  final String? fileUrl;
  final String? fileName;
  final String? mediaType;
  final DateTime? uploadedAt;
  final String? reviewNote;

  /// Contract v0.18.5 (G2-D1, owner "Keep old until new approved"): the
  /// approved document this upload renews; the approved one stays valid
  /// until its own end date while this one waits.
  final String? renewalOf;

  bool get isRenewal => renewalOf != null;

  DocumentSummary get summary => DocumentSummary(
    documentId: documentId,
    type: type,
    status: status,
    expiresAt: expiresAt,
    renewalOf: renewalOf,
  );
}

/// `Driver.fleet`.
class FleetSummary {
  const FleetSummary({
    required this.fleetId,
    required this.name,
    required this.role,
    required this.status,
  });

  factory FleetSummary.fromJson(Map<String, dynamic> json) => FleetSummary(
    fleetId: _text(json['fleetId']) ?? '',
    name: _text(json['name']) ?? '',
    role: _text(json['role']) ?? 'member',
    status: _text(json['status']) ?? 'pending',
  );

  final String fleetId;
  final String name;

  /// `owner` or `member`.
  final String role;

  /// `pending`, `approved`, `rejected`, `blocked`.
  final String status;

  bool get isOwner => role == 'owner';
}

/// Contract v0.18.13 `Driver.drivingTime { drivenMinutes, maxMinutes,
/// reached, resetAfterOfflineHours, canDriveAt? }`: the server's count.
class DriverDrivingTime {
  const DriverDrivingTime({
    required this.drivenMinutes,
    this.maxMinutes,
    this.reached = false,
    this.canDriveAt,
    this.resetAfterOfflineHours,
  });

  factory DriverDrivingTime.fromJson(Map<String, dynamic> json) =>
      DriverDrivingTime(
        drivenMinutes: _whole(json['drivenMinutes']),
        maxMinutes: json['maxMinutes'] is num
            ? _whole(json['maxMinutes'])
            : null,
        reached: json['reached'] == true,
        canDriveAt: _time(json['canDriveAt']),
        resetAfterOfflineHours: json['resetAfterOfflineHours'] is num
            ? (json['resetAfterOfflineHours'] as num).toDouble()
            : null,
      );

  final int drivenMinutes;

  /// 0 = no limit; null when the server did not send it.
  final int? maxMinutes;
  final bool reached;
  final DateTime? canDriveAt;

  /// BQ-V21: the admin's per-country offline reset (hours); null from an
  /// older server.
  final double? resetAfterOfflineHours;
}

/// `Driver` (`GET /driver/profile`).
class DriverAccount {
  const DriverAccount({
    required this.driverId,
    required this.accountStatus,
    required this.firstName,
    required this.version,
    this.accountType,
    this.lastName,
    this.dateOfBirth,
    this.email,
    this.emailVerifiedAt,
    this.country,
    this.cityId,
    this.language,
    this.appLanguage,
    this.knowsAppLanguage = false,
    this.zoneIds = const [],
    this.categoryIds = const [],
    this.vehicleId,
    this.fleet,
    this.payoutTo,
    this.pendingFleetInvitations = 0,
    this.documents = const [],
    this.requiredDocuments = const [],
    this.requiredFleetDocuments = const [],
    this.onlineStatus,
    this.performance,
    this.offlineReason,
    this.offlineNote,
    this.offlineAt,
    this.drivingTime,
    this.activeTripId,
    this.personalNumber,
    this.taxiLicenseNumber,
    this.address,
  });

  factory DriverAccount.fromJson(Map<String, dynamic> json) {
    final fleet = json['fleet'];
    return DriverAccount(
      driverId: _text(json['driverId']) ?? '',
      accountStatus: _text(json['accountStatus']) ?? 'pending',
      firstName: _text(json['firstName']) ?? '',
      version: _whole(json['version'], 1),
      accountType: _text(json['accountType']),
      lastName: _text(json['lastName']),
      dateOfBirth: _text(json['dateOfBirth']),
      email: _text(json['email']),
      emailVerifiedAt: _time(json['emailVerifiedAt']),
      country: _text(json['country']),
      cityId: _text(json['cityId']),
      language: _text(json['language']),
      appLanguage: _text(json['appLanguage']),
      knowsAppLanguage: json.containsKey('appLanguage'),
      zoneIds: _strings(json['zoneIds']),
      categoryIds: _strings(json['categoryIds']),
      vehicleId: _text(json['vehicleId']),
      fleet: fleet is Map ? FleetSummary.fromJson(_map(fleet)) : null,
      payoutTo: _text(json['payoutTo']),
      pendingFleetInvitations: _whole(json['pendingFleetInvitations']),
      documents: [
        if (json['documents'] is List)
          for (final item in json['documents'] as List)
            if (item is Map) DocumentSummary.fromJson(_map(item)),
      ],
      requiredDocuments: _strings(json['requiredDocuments']),
      requiredFleetDocuments: _strings(json['requiredFleetDocuments']),
      personalNumber: _text(json['personalNumber']),
      taxiLicenseNumber: _text(json['taxiLicenseNumber']),
      address: DriverAddress.fromJson(json['address']),
      onlineStatus: _text(json['onlineStatus']),
      offlineReason: _text(json['offlineReason']),
      offlineNote: _text(json['offlineNote']),
      offlineAt: _time(json['offlineAt']),
      activeTripId: _text(json['activeTripId']),
      drivingTime: json['drivingTime'] is Map
          ? DriverDrivingTime.fromJson(_map(json['drivingTime']))
          : null,
      performance: json.containsKey('performance')
          ? DriverPerformanceConfig.fromServer(json['performance'])
          : null,
    );
  }

  final String driverId;

  /// `Driver.activeTripId`: the trip the server holds for this driver
  /// (D-3), or null.
  final String? activeTripId;

  /// `pending` (no details yet), `on_hold`, `active`, `suspended`.
  final String accountStatus;
  final String firstName;
  final int version;

  /// `driver` or `fleet`; null before the details were sent.
  final String? accountType;
  final String? lastName;

  /// `YYYY-MM-DD`.
  final String? dateOfBirth;
  final String? email;

  /// Contract v0.18.76 (G30) `Driver.emailVerifiedAt`: when the CURRENT
  /// e-mail was proven by a code (or by Apple / Google). Absent = Not
  /// verified (`contract.json#emailVerified.field`).
  final DateTime? emailVerifiedAt;

  /// G30: an e-mail with a proof; a date without an address proves nothing.
  bool get emailVerified => email != null && emailVerifiedAt != null;
  final String? country;
  final String? cityId;
  final String? language;

  /// `Driver.appLanguage` (contract `noticeLanguage.appLanguage`): the
  /// language the server was last told the app shows; null: never told.
  final String? appLanguage;

  /// False: a server from before that field. It is told nothing.
  final bool knowsAppLanguage;
  final List<String> zoneIds;

  /// The ride categories the admin gave him with his car.
  final List<String> categoryIds;
  final String? vehicleId;
  final FleetSummary? fleet;

  /// `fleet` or `self`.
  final String? payoutTo;

  /// Round 4b: invitations waiting for this account's answer (a driver's
  /// owner invites, an owner's driver requests): the badge on Home and in
  /// My fleet.
  final int pendingFleetInvitations;
  final List<DocumentSummary> documents;
  final List<String> requiredDocuments;
  final List<String> requiredFleetDocuments;

  /// v0.18.166 (`signupV2`): the sign-up details the server keeps.
  final String? personalNumber;
  final String? taxiLicenseNumber;
  final DriverAddress? address;

  /// `offline`, `online` or `on_trip` (driver group 3: the server sets a
  /// driver without a position offline, G3-R1); null when not sent.
  final String? onlineStatus;

  /// Contract v0.18.6 `driverHome.setOffline.offlineReason` (owner "Send
  /// the real reason"): why the SERVER set him offline (`no_position`,
  /// `missed_offers`, `vehicle_blocked`, `fleet_removed`,
  /// `account_status`, `admin`), while offline; null when he went offline
  /// himself or the server is older.
  final String? offlineReason;

  /// `vehicle_blocked`: the admin's note.
  final String? offlineNote;

  /// When the server set him offline.
  final DateTime? offlineAt;

  /// Contract v0.18.13 `Driver.drivingTime`; null from an older server.
  final DriverDrivingTime? drivingTime;

  /// G3-D2: `performance` (only `GET /driver/profile` sends it; command
  /// answers do not, so null here keeps the numbers the app has).
  final DriverPerformanceConfig? performance;

  bool get isActive => accountStatus == 'active';

  /// Signed in, details not sent yet: the details screen comes next.
  bool get needsDetails => accountStatus == 'pending';

  /// v0.18.162 (`driverCountryFirst`): no country yet, before approval: the
  /// country step comes first (once).
  bool get needsCountry =>
      (country == null || country!.isEmpty) && canSendDetails;

  /// The details may be (re)sent.
  bool get canSendDetails =>
      accountStatus == 'pending' || accountStatus == 'on_hold';

  bool get isFleetAccount => accountType == 'fleet';

  /// A driver account that has no fleet yet: no cars until it joins one.
  bool get awaitsFleet => accountType == 'driver' && fleet == null;

  String get fullName =>
      [firstName, if (lastName != null) lastName!].join(' ').trim();
}

/// `Vehicle` with its v0.5.3 fields.
class FleetVehicle {
  const FleetVehicle({
    required this.vehicleId,
    required this.make,
    required this.model,
    required this.year,
    required this.color,
    required this.plate,
    required this.seats,
    required this.categoryIds,
    required this.status,
    required this.version,
    this.fleetId,
    this.driverId,
    this.inUse = false,
    this.documents = const [],
    this.requiredDocuments = const [],
    this.fuel,
    this.pickable,
    this.notPickableReason,
    this.active,
  });

  factory FleetVehicle.fromJson(Map<String, dynamic> json) => FleetVehicle(
    vehicleId: _text(json['vehicleId']) ?? '',
    make: _text(json['make']) ?? '',
    model: _text(json['model']) ?? '',
    year: _whole(json['year']),
    color: _text(json['color']) ?? '',
    plate: _text(json['plate']) ?? '',
    seats: _whole(json['seats'], 4),
    categoryIds: _strings(json['categoryIds']),
    status: _text(json['status']) ?? 'pending',
    version: _whole(json['version'], 1),
    fleetId: _text(json['fleetId']),
    driverId: _text(json['driverId']),
    inUse: json['inUse'] == true,
    documents: [
      if (json['documents'] is List)
        for (final item in json['documents'] as List)
          if (item is Map) DocumentSummary.fromJson(_map(item)),
    ],
    requiredDocuments: _strings(json['requiredDocuments']),
    fuel: _text(json['fuel']),
    pickable: json['pickable'] is bool ? json['pickable'] as bool : null,
    notPickableReason: _text(json['notPickableReason']),
    active: json['active'] is bool ? json['active'] as bool : null,
  );

  /// Contract v0.18.14 `deepFix1.vehicles`: the driver's active car
  /// (`Driver.vehicleId`, listed first); null from an older server.
  final bool? active;

  final String vehicleId;
  final String make;
  final String model;
  final int year;
  final String color;
  final String plate;
  final int seats;
  final List<String> categoryIds;

  /// `pending`, `approved`, `rejected`, `blocked`.
  final String status;
  final int version;
  final String? fleetId;

  /// The driver who has the car picked; null = free.
  final String? driverId;

  /// That driver is online or on a trip.
  final bool inUse;
  final List<DocumentSummary> documents;
  final List<String> requiredDocuments;

  /// v0.17.0 `Vehicle.fuel`.
  final String? fuel;

  /// v0.18.0 (owner decision 19): the server says whether the car can be
  /// picked; members get no car documents, so they rely on this. Null
  /// from an older server.
  final bool? pickable;

  /// `vehicle_not_approved`, `vehicle_documents_not_approved` or
  /// `vehicle_in_use`, when [pickable] is false.
  final String? notPickableReason;

  bool get isApproved => status == 'approved';

  /// Contract v0.14.0: the required car documents that are not approved.
  List<String> get missingDocuments {
    final approved = {
      for (final doc in documents)
        if (doc.status == 'approved') doc.type,
    };
    return [
      for (final type in requiredDocuments)
        if (!approved.contains(type)) type,
    ];
  }

  /// Nobody can pick or drive a car whose documents are not all approved.
  bool get canBeDriven => pickable ?? (isApproved && missingDocuments.isEmpty);

  /// Why it can't be driven, in the contract's words.
  String? get cantDriveReason =>
      notPickableReason ??
      (!isApproved
          ? 'vehicle_not_approved'
          : missingDocuments.isNotEmpty
          ? 'vehicle_documents_not_approved'
          : null);

  /// "Volvo XC60 2022".
  String get title => '$make $model${year > 0 ? ' $year' : ''}'.trim();
}

/// `Fleet`.
class Fleet {
  const Fleet({
    required this.fleetId,
    required this.name,
    required this.orgNumber,
    required this.country,
    required this.cityId,
    required this.ownerName,
    required this.status,
    required this.driverCount,
    required this.vehicleCount,
    required this.version,
    this.address,
    this.ownerEmail,
    this.code,
    this.vatNumber,
    this.vatRegistered,
    this.vatRegisteredFrom,
  });

  factory Fleet.fromJson(Map<String, dynamic> json) => Fleet(
    fleetId: _text(json['fleetId']) ?? '',
    name: _text(json['name']) ?? '',
    orgNumber: _text(json['orgNumber']) ?? '',
    country: _text(json['country']) ?? '',
    cityId: _text(json['cityId']) ?? '',
    ownerName: _text(json['ownerName']) ?? '',
    status: _text(json['status']) ?? 'pending',
    driverCount: _whole(json['driverCount']),
    vehicleCount: _whole(json['vehicleCount']),
    version: _whole(json['version'], 1),
    address: _text(json['address']),
    ownerEmail: _text(json['ownerEmail']),
    code: _text(json['code']),
    vatNumber: _text(json['vatNumber']),
    vatRegistered: json['vatRegistered'] is bool
        ? json['vatRegistered'] as bool
        : null,
    vatRegisteredFrom: _text(json['vatRegisteredFrom']),
  );

  final String fleetId;
  final String name;
  final String orgNumber;
  final String country;
  final String cityId;
  final String ownerName;
  final String status;
  final int driverCount;
  final int vehicleCount;
  final int version;
  final String? address;
  final String? ownerEmail;

  /// Only after approval, only to the owner.
  final String? code;

  // v0.18.226 P1b (contract.json#sellerDetails): the company as the seller
  // of its rides; all absent from an older server.

  /// The VAT number, canonical; null = none.
  final String? vatNumber;

  /// true = VAT registered, false = said not registered, null = not
  /// answered (never read as false).
  final bool? vatRegistered;

  /// The day the VAT answer applies from (YYYY-MM-DD); set by the server.
  final String? vatRegisteredFrom;

  bool get isApproved => status == 'approved';
}

/// `FleetDriver`.
class FleetDriver {
  const FleetDriver({
    required this.driverId,
    required this.firstName,
    required this.accountStatus,
    required this.onlineStatus,
    this.lastName,
    this.vehicleId,
    this.linkedAt,
  });

  factory FleetDriver.fromJson(Map<String, dynamic> json) => FleetDriver(
    driverId: _text(json['driverId']) ?? '',
    firstName: _text(json['firstName']) ?? '',
    accountStatus: _text(json['accountStatus']) ?? 'pending',
    onlineStatus: _text(json['onlineStatus']) ?? 'offline',
    lastName: _text(json['lastName']),
    vehicleId: _text(json['vehicleId']),
    linkedAt: _time(json['linkedAt']),
  );

  final String driverId;
  final String firstName;
  final String accountStatus;
  final String onlineStatus;
  final String? lastName;
  final String? vehicleId;
  final DateTime? linkedAt;

  String get fullName =>
      [firstName, if (lastName != null) lastName!].join(' ').trim();
}

/// Round 4b: `FleetInvitation` (contract v0.5.3 §14, "Joining is an
/// invitation"): a `driver_request` the owner answers, or an
/// `owner_invite` the driver answers.
class FleetInvitation {
  const FleetInvitation({
    required this.invitationId,
    required this.fleetId,
    required this.fleetName,
    required this.direction,
    required this.status,
    required this.version,
    this.driverId,
    this.driverName,
    this.phone,
    this.createdAt,
    this.expiresAt,
    this.decidedAt,
  });

  factory FleetInvitation.fromJson(Map<String, dynamic> json) =>
      FleetInvitation(
        invitationId: _text(json['invitationId']) ?? '',
        fleetId: _text(json['fleetId']) ?? '',
        fleetName: _text(json['fleetName']) ?? '',
        direction: _text(json['direction']) ?? 'driver_request',
        status: _text(json['status']) ?? 'pending',
        version: _whole(json['version'], 1),
        driverId: _text(json['driverId']),
        driverName: _text(json['driverName']),
        phone: _text(json['phone']),
        createdAt: _time(json['createdAt']),
        expiresAt: _time(json['expiresAt']),
        decidedAt: _time(json['decidedAt']),
      );

  final String invitationId;
  final String fleetId;
  final String fleetName;

  /// `driver_request` or `owner_invite`.
  final String direction;

  /// The driver concerned; missing while an owner invite waits for a
  /// number without an account.
  final String? driverId;
  final String? driverName;

  /// The invited number (owner and admin views).
  final String? phone;

  /// `pending`, `accepted`, `declined`, `cancelled`, `expired`.
  final String status;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final DateTime? decidedAt;
  final int version;

  bool get isPending => status == 'pending';
  bool get isDriverRequest => direction == 'driver_request';
  bool get isOwnerInvite => direction == 'owner_invite';

  /// Whether this account answers it: a driver answers owner invites, an
  /// owner answers driver requests.
  bool awaitsAnswerFrom({required bool owner}) =>
      isPending && (owner ? isDriverRequest : isOwnerInvite);
}

/// `FleetView`.
class FleetView {
  const FleetView({
    required this.fleet,
    required this.drivers,
    required this.vehicles,
    this.invitations = const [],
  });

  factory FleetView.fromJson(Map<String, dynamic> json) => FleetView(
    fleet: Fleet.fromJson(_map(json['fleet'])),
    drivers: [
      if (json['drivers'] is List)
        for (final item in json['drivers'] as List)
          if (item is Map) FleetDriver.fromJson(_map(item)),
    ],
    vehicles: [
      if (json['vehicles'] is List)
        for (final item in json['vehicles'] as List)
          if (item is Map) FleetVehicle.fromJson(_map(item)),
    ],
    invitations: [
      if (json['invitations'] is List)
        for (final item in json['invitations'] as List)
          if (item is Map) FleetInvitation.fromJson(_map(item)),
    ],
  );

  final Fleet fleet;
  final List<FleetDriver> drivers;
  final List<FleetVehicle> vehicles;

  /// Round 4b: the fleet's pending invitations and requests (owner and
  /// admins; a member gets none).
  final List<FleetInvitation> invitations;
}

/// Round 4b: `Notification` (`GET /notifications`), as the server sends
/// it: a fleet invitation, an answer to one, later more kinds.
class ServerNotification {
  const ServerNotification({
    required this.notificationId,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    required this.read,
    this.tripId,
    this.deepLink,
    this.group,
    this.important = false,
    this.ticketId,
    this.deviceName,
    this.moment,
    this.amount,
  });

  factory ServerNotification.fromJson(Map<String, dynamic> json) =>
      ServerNotification(
        notificationId: _text(json['notificationId']) ?? '',
        kind: _text(json['kind']) ?? '',
        title: _text(json['title']) ?? '',
        body: _text(json['body']) ?? '',
        at: _time(json['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        read: json['read'] == true,
        tripId: _text(json['tripId']),
        deepLink: _text(json['deepLink']),
        group: NoticeGroup.parse(json['group']),
        important: json['important'] == true,
        ticketId: json['data'] is Map
            ? _text((json['data'] as Map)['ticketId'])
            : null,
        deviceName: json['data'] is Map
            ? _text((json['data'] as Map)['deviceName'])
            : null,
        moment: json['data'] is Map
            ? _text((json['data'] as Map)['moment'])
            : null,
        amount: json['data'] is Map
            ? _money((json['data'] as Map)['amount'])
            : null,
      );

  static Money? _money(Object? raw) {
    if (raw is! Map) return null;
    try {
      return Money.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  final String notificationId;

  /// Contract v0.18.202 `Notification.group` (set by the server from
  /// `fixtures/notice_groups.json`); null = ungrouped (All only).
  final NoticeGroup? group;

  /// Contract v0.18.202 `Notification.important`: bold with the red mark,
  /// counted in the bell's badge; false when absent.
  final bool important;

  /// Contract v0.18.202 `Notification.data.ticketId`: the support ticket a
  /// `support_reply` / `movera_message` row opens.
  final String? ticketId;

  /// Contract v0.18.202 `data.deviceName` (signed_in_elsewhere): the other
  /// phone, e.g. "iPhone"; null when unknown.
  final String? deviceName;

  /// `data.moment` of a `driver_trip_update` (what happened to the trip).
  final String? moment;

  /// `data.amount` of [riderPaysInCar]: the booked price to take.
  final Money? amount;

  /// Contract v0.18.252 `cardPayments.renewalRefused.driverNotice` (owner
  /// decision 122): the booked ride he holds moved from card to pay in the
  /// car. The ride goes on: news about his money, not a trip that ended.
  bool get riderPaysInCar =>
      kind == 'driver_trip_update' && moment == 'rider_pays_in_car';

  /// `fleet_invitation`, …
  final String kind;
  final String title;
  final String body;
  final DateTime at;
  final bool read;
  final String? tripId;
  final String? deepLink;

  /// A tap opens My fleet (the invitations; v0.18.3 R6: a car's
  /// approval, rejection or block, deep link `movera-driver://fleet`).
  bool get opensFleet =>
      kind == 'fleet_invitation' ||
      kind == 'vehicle_approved' ||
      kind == 'vehicle_rejected' ||
      kind == 'vehicle_blocked' ||
      // v0.18.5 (G2-D4): removed from / left the fleet.
      kind == 'fleet_membership' ||
      deepLink == 'movera-driver://fleet';

  /// FIX JOB 4 (contract v0.18.35 §59): a warning about the driver's trip —
  /// "You are not driving towards the rider" (`heading_not_to_rider`, every
  /// minute while not heading to the pickup), a booked ride given to another
  /// driver because he would be too late (`reservation_taken_back`, counts as
  /// a cancel, no fee), or the older `trip_taken_back`. The texts are the
  /// server's (sv / fr / en); the bell list shows them with a warning icon.
  /// Lifecycle L1 (contract v0.18.50 §72 `driverTripPush`): the driver's
  /// trip ended or left him because of someone else — « Course annulée »
  /// (`driver_trip_update`: rider cancel or early end, admin cancel,
  /// reassign or no-show).
  bool get isTripWarning =>
      (kind == 'driver_trip_update' && !riderPaysInCar) ||
      kind == 'heading_not_to_rider' ||
      kind == 'reservation_taken_back' ||
      kind == 'trip_taken_back';

  /// Job A7 (contract v0.18.91 `finish.refund.driverNotice`; owner
  /// 2026-11-02 "driver sees why"): an admin refund was taken from his
  /// earnings (`driver_refund_taken`). The server's title / body say how
  /// much (his share) and why (the admin's reason); the bell list shows
  /// them with a money icon.
  bool get isRefundTaken => kind == 'driver_refund_taken';

  /// Contract v0.18.139 `driverPayRequest.notice` (owner 2026-11-20): the
  /// monthly "Pay Movera" request (`driver_pay_movera`, deep link
  /// `movera-driver://pay-movera`). A tap on the bell row, or on its push
  /// (which opens the bell list on the notice), opens the Pay Movera screen.
  bool get opensPayMovera =>
      kind == 'driver_pay_movera' || deepLink == 'movera-driver://pay-movera';

  /// Contract `driverBankDetails`: his bank was approved or refused; a tap
  /// opens My bank, which says the state (never why).
  bool get opensMyBank =>
      kind == BankDetailsWire.approvedNotice ||
      kind == BankDetailsWire.refusedNotice ||
      deepLink == BankDetailsWire.link;

  /// Contract v0.18.3 `reviewNotices` (R6): the document of a
  /// `document_approved` / `document_rejected` notice, from its deep link
  /// `movera-driver://documents/{type}[?vehicleId=]`; null otherwise.
  ({String type, String? vehicleId})? get documentLink {
    final link = deepLink;
    if (link == null) return null;
    final uri = Uri.tryParse(link);
    if (uri == null || uri.scheme != 'movera-driver') return null;
    if (uri.host != 'documents' || uri.pathSegments.isEmpty) return null;
    final type = uri.pathSegments.first;
    if (type.isEmpty) return null;
    final vehicleId = uri.queryParameters['vehicleId'];
    return (
      type: type,
      vehicleId: vehicleId == null || vehicleId.isEmpty ? null : vehicleId,
    );
  }

  /// Contract v0.17.0 (owner group 2 items 1, 3 and the note check): an
  /// expiry warning (30 / 7 / 1 days), an expired document or "Finish
  /// your sign-up" opens Documents.
  bool get opensDocuments =>
      kind == 'document_expiring' ||
      kind == 'document_expired' ||
      kind == 'finish_sign_up' ||
      kind == 'document_approved' ||
      kind == 'document_rejected' ||
      documentLink != null;

  /// Contract v0.18.202: a Meddelanden row (a support reply or a message
  /// from Movera); it opens its ticket's chat.
  bool get isMessage =>
      group == NoticeGroup.messages ||
      kind == 'support_reply' ||
      kind == 'movera_message';

  ServerNotification asRead() => _withRead(true);

  /// Step 6a: a collapsed ticket row with an unread notice in it.
  ServerNotification asUnread() => _withRead(false);

  ServerNotification _withRead(bool read) => ServerNotification(
    notificationId: notificationId,
    kind: kind,
    title: title,
    body: body,
    at: at,
    read: read,
    tripId: tripId,
    deepLink: deepLink,
    group: group,
    important: important,
    ticketId: ticketId,
    deviceName: deviceName,
  );
}

/// `DriverOnboardingRequest`.
class DriverDetailsRequest {
  const DriverDetailsRequest({
    required this.firstName,
    required this.lastName,
    required this.dateOfBirth,
    required this.email,
    required this.country,
    required this.cityId,
    required this.language,
    required this.accountType,
    this.company,
    this.fleetJoin,
    this.personalNumber,
    this.taxiLicenseNumber,
    this.address,
  });

  final String firstName;
  final String lastName;

  /// `YYYY-MM-DD`.
  final String dateOfBirth;
  final String email;
  final String country;
  final String cityId;
  final String language;

  /// `driver` or `fleet`.
  final String accountType;
  final FleetCompany? company;
  final FleetJoinRequest? fleetJoin;

  /// v0.18.166 (`signupV2`): Sweden, `YYYYMMDD-XXXX`.
  final String? personalNumber;

  /// v0.18.166: the number on the Taxiförarlegitimation.
  final String? taxiLicenseNumber;

  /// v0.18.166 (owner 2026-11-26 "Oui, ajouter l'adresse"): home address.
  final DriverAddress? address;

  Map<String, dynamic> toJson() => {
    'firstName': firstName.trim(),
    'lastName': lastName.trim(),
    'dateOfBirth': dateOfBirth,
    'email': email.trim(),
    'country': country,
    'cityId': cityId,
    'language': language,
    'accountType': accountType,
    'termsAccepted': true,
    if (company != null) 'company': company!.toJson(),
    if (fleetJoin != null) 'fleetJoin': fleetJoin!.toJson(),
    if (personalNumber != null && personalNumber!.trim().isNotEmpty)
      'personalNumber': personalNumber!.trim(),
    if (taxiLicenseNumber != null && taxiLicenseNumber!.trim().isNotEmpty)
      'taxiLicenseNumber': taxiLicenseNumber!.trim(),
    if (address != null) 'address': address!.toJson(),
  };
}

/// v0.18.166 (`signupV2.address`): the driver's home address (DAC7,
/// invoices).
class DriverAddress {
  const DriverAddress({
    required this.street,
    required this.postalCode,
    required this.city,
  });

  static DriverAddress? fromJson(Object? json) {
    if (json is! Map) return null;
    final street = json['street'];
    final postal = json['postalCode'];
    final city = json['city'];
    if (street is! String || postal is! String || city is! String) return null;
    return DriverAddress(street: street, postalCode: postal, city: city);
  }

  final String street;
  final String postalCode;
  final String city;

  bool get complete =>
      street.trim().isNotEmpty &&
      postalCode.trim().isNotEmpty &&
      city.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'street': street.trim(),
    'postalCode': postalCode.trim(),
    'city': city.trim(),
  };
}

class FleetCompany {
  const FleetCompany({
    required this.name,
    required this.orgNumber,
    required this.address,
  });

  final String name;
  final String orgNumber;
  final String address;

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'orgNumber': orgNumber.trim(),
    'address': address.trim(),
  };
}

class FleetJoinRequest {
  const FleetJoinRequest({
    required this.code,
    required this.ownerName,
    required this.ownerEmail,
  });

  final String code;
  final String ownerName;
  final String ownerEmail;

  Map<String, dynamic> toJson() => {
    'code': code.trim(),
    'ownerName': ownerName.trim(),
    'ownerEmail': ownerEmail.trim(),
  };
}

/// `VehicleRequest`.
class NewVehicle {
  const NewVehicle({
    required this.make,
    required this.model,
    required this.year,
    required this.color,
    required this.plate,
    required this.seats,
    required this.categoryIds,
    this.fuel,
    this.makeId,
    this.modelId,
  });

  /// v0.18.178 (contract.json#carCatalogue.vehicleIds): the catalogue rows
  /// picked; null = typed by hand (Annat).
  final String? makeId;
  final String? modelId;

  final String make;
  final String model;
  final int year;
  final String color;
  final String plate;
  final int seats;
  final List<String> categoryIds;

  /// v0.17.0: `petrol`, `diesel`, `hybrid` or `electric`.
  final String? fuel;

  Map<String, dynamic> toJson() => {
    'make': make.trim(),
    'model': model.trim(),
    'year': year,
    'color': color.trim(),
    'plate': plate.trim().toUpperCase(),
    'seats': seats,
    'categoryIds': categoryIds,
    if (fuel != null) 'fuel': fuel,
    if (makeId != null) 'makeId': makeId,
    if (makeId != null && modelId != null) 'modelId': modelId,
  };
}
