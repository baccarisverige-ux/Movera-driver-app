import 'dart:typed_data';

import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/live/next_trips_switch.dart';
import 'package:movera/core/live/offline_after_trips.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/onboarding/document_upload.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/notifications/notice_groups.dart';

export 'package:movera/core/notifications/notice_groups.dart';

/// The driver's account over the contract's v0.5.3 §14 endpoints: profile
/// and details, fleet, cars and documents.
class DriverAccountRepository {
  DriverAccountRepository(this._api);

  final ApiClient _api;

  /// v0.18.166: the address suggestions of the sign-up use the same client.
  ApiClient get api => _api;

  /// Owner 2026-11-29 (Profile): the photo the driver added at sign-up
  /// (`signupV2.profilePhoto`, file type profile_photo), as bytes for the
  /// Profile avatar; null when he has none (or it was rejected) or the file
  /// cannot be read now (the avatar then shows the initials).
  ///
  /// Owner 2026-11-29 (menu header): Profile and the side menu share this
  /// read; one fetch per photo document and status (a failed read is
  /// forgotten, so the next caller tries again).
  Future<Uint8List?> profilePhotoBytes(DriverAccount? account) async {
    for (final document in account?.documents ?? const <DocumentSummary>[]) {
      if (document.type != 'profile_photo' || document.isRenewal) continue;
      if (document.status == 'rejected' || document.status == 'missing') {
        continue;
      }
      if (document.documentId.isEmpty) continue;
      final key = '${document.documentId}:${document.status}';
      final cached = _photoCache[key];
      if (cached != null) return cached;
      final read = _api.getBytes(documentFilePath(document.documentId));
      _photoCache[key] = read;
      try {
        return await read;
      } catch (_) {
        if (identical(_photoCache[key], read)) _photoCache.remove(key);
        rethrow;
      }
    }
    return null;
  }

  final Map<String, Future<Uint8List?>> _photoCache = {};

  static const profilePath = '/api/v1/driver/profile';

  /// GET /driver/documents/{documentId}/file (the owner's own file).
  static String documentFilePath(String documentId) =>
      '/api/v1/driver/documents/${Uri.encodeComponent(documentId)}/file';
  static const onboardingPath = '/api/v1/driver/onboarding';
  static const countryPath = '/api/v1/driver/country';
  static const fleetPath = '/api/v1/driver/fleet';
  static const fleetJoinPath = '/api/v1/driver/fleet/join';
  static const fleetInvitePath = '/api/v1/driver/fleet/invite';
  static const fleetInvitationsPath = '/api/v1/driver/fleet/invitations';
  static const fleetLeavePath = '/api/v1/driver/fleet/leave';
  static const startCompanyPath = '/api/v1/driver/fleet/start-company';
  static const onboardingSettingsPath = '/api/v1/driver/onboarding/settings';
  static const remindersPath = '/api/v1/driver/reminders';
  static const notificationsPath = '/api/v1/notifications';
  static const homeBadgesPath = '/api/v1/driver/home-badges';
  static const vehiclesPath = '/api/v1/driver/vehicles';
  static const documentsPath = '/api/v1/driver/documents';

  static String removeDriverPath(String driverId) =>
      '/api/v1/driver/fleet/drivers/${Uri.encodeComponent(driverId)}/remove';

  /// `accept`, `decline` or `cancel` on one invitation.
  static String invitationActionPath(String invitationId, String action) =>
      '$fleetInvitationsPath/${Uri.encodeComponent(invitationId)}/$action';

  static String notificationReadPath(String notificationId) =>
      '$notificationsPath/${Uri.encodeComponent(notificationId)}/read';

  static const accountDeletionPath = '/api/v1/driver/account/deletion';

  /// Contract v0.18.134 (`contract.json#accountDeletion.driver`): Profile >
  /// Delete my account. 202 = the account is closed now (sessions ended,
  /// offline) and erased 30 days later; a debt never blocks it. 409
  /// `deletion_open_trip` is thrown as [ApiError] (finish or cancel first).
  Future<AccountDeletionAnswer> requestAccountDeletion() async =>
      AccountDeletionAnswer.fromJson(await _api.post(accountDeletionPath));

  /// Contract v0.18.14 `deepFix1.accountChange` (decision driver-g1 "One
  /// phone at a time"): the new number gets a code; `409 phone_taken`.
  /// Returns the code session's id.
  Future<String> changePhone(String phone) async {
    final answer = await _api.post(
      '/api/v1/account/phone/change',
      body: {'phone': phone},
    );
    return '${answer['sessionId']}';
  }

  /// The code sent to the new number; the saved number.
  Future<String> verifyPhone({
    required String phone,
    required String sessionId,
    required String code,
  }) async {
    final answer = await _api.post(
      '/api/v1/account/phone/verify',
      body: {'phone': phone, 'sessionId': sessionId, 'code': code},
    );
    return '${answer['phone'] ?? phone}';
  }

  /// `POST /account/email/change`: the address gets a code. G30 (contract
  /// v0.18.76 `emailVerified.delivery`, Rule 35): [sent] only when the
  /// server says `delivery: sent` (the e-mail service accepted it);
  /// `pending_provider` or no `delivery` (an older server) = no code went
  /// out. The driver's own current address starts a check of it
  /// (`emailVerified.verifyCurrent`).
  Future<({String challengeId, bool sent})> changeEmail(String email) async {
    final answer = await _api.post(
      '/api/v1/account/email/change',
      body: {'email': email},
    );
    return (
      challengeId: '${answer['challengeId']}',
      sent: answer['delivery'] == 'sent',
    );
  }

  /// The code sent to the address; the saved address and (G30) when it
  /// was verified (null from an older server).
  Future<({String email, DateTime? verifiedAt})> verifyEmail({
    required String challengeId,
    required String code,
  }) async {
    final answer = await _api.post(
      '/api/v1/account/email/verify',
      body: {'challengeId': challengeId, 'code': code},
    );
    final at = answer['emailVerifiedAt'];
    return (
      email: '${answer['email'] ?? ''}',
      verifiedAt: at is String ? DateTime.tryParse(at)?.toUtc() : null,
    );
  }

  /// `GET /driver/profile`.
  /// Driver group 3 (G3-R2): its `outsideArea` reaches [DriverAreaWatch].
  Future<DriverAccount> profile() async =>
      _profileFrom(await _api.get(profilePath));

  /// Contract v0.18.145 (`contract.json#loadCut.homeBadges`): Home's four
  /// badge reads in one request, each part read as its own read is.
  /// Throws the [ApiError] of the request (404 on an older server).
  Future<DriverHomeBadges> homeBadges() async {
    final json = await _api.get(homeBadgesPath);
    Map<String, dynamic> part(String key) {
      final value = json[key];
      if (value is Map) return Map<String, dynamic>.from(value);
      throw FormatException('home-badges: $key missing');
    }

    final settings = json['onboardingSettings'];
    return DriverHomeBadges(
      profile: _profileFrom(part('profile')),
      unread: _notificationsFrom(part('notifications')),
      reminders: DriverReminderList.fromJson(part('reminders')),
      onboardingSettings: settings is Map
          ? OnboardingSettings.fromJson(Map<String, dynamic>.from(settings))
          : null,
    );
  }

  DriverAccount _profileFrom(Map<String, dynamic> json) {
    // iPhone check 2026-10-30: the popup is about going online; an offline
    // driver's profile (every app start, every reload) never shows it.
    final status = json['onlineStatus'];
    if (status == 'online' || status == 'on_trip') {
      DriverAreaWatch.instance.observe(json);
    }
    // v0.18.37 §61: "Going offline after this trip" comes back after a restart.
    OfflineAfterTrips.observe(json);
    // v0.18.65 §86: next trips stopped on this trip come back off too.
    NextTripsSwitch.observe(json);
    return DriverAccount.fromJson(json);
  }

  /// `POST /driver/onboarding`: the details, once (a resend while pending
  /// or on hold replaces them).
  Future<DriverAccount> submitDetails(DriverDetailsRequest request) async =>
      DriverAccount.fromJson(
        await _api.post(onboardingPath, body: request.toJson()),
      );

  /// v0.18.162 (`driverCountryFirst.step`): `PUT /driver/country`, the
  /// first-sign-in country step (before approval only).
  ///
  /// v0.18.166 (`signupV2.regionStep`): [cityId] is the Région picked on
  /// "Vos informations" (400 `invalid_city` for another country's).
  Future<DriverAccount> setCountry(String country, {String? cityId}) async =>
      DriverAccount.fromJson(
        await _api.put(
          countryPath,
          body: {'country': country, 'cityId': ?cityId},
        ),
      );

  /// Contract v0.17.0: `GET /driver/onboarding/settings`, the admin's
  /// onboarding and car rules of the driver's country. [country] only for
  /// an account that has none yet.
  Future<OnboardingSettings> onboardingSettings({
    String? country,
  }) async => OnboardingSettings.fromJson(
    await _api.get(
      country == null
          ? onboardingSettingsPath
          : '$onboardingSettingsPath?country=${Uri.encodeQueryComponent(country)}',
    ),
  );

  /// Contract v0.17.0: `GET /driver/reminders`, the Home sheet's
  /// "Important reminders".
  Future<DriverReminderList> reminders() async =>
      DriverReminderList.fromJson(await _api.get(remindersPath));

  /// `GET /driver/fleet`; null when the driver is in no fleet (404).
  Future<FleetView?> fleet() async {
    try {
      return FleetView.fromJson(await _api.get(fleetPath));
    } on ApiError catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// `POST /driver/fleet/join` (round 4b): a request the owner accepts
  /// or declines, `201 FleetInvitation` (`driver_request`, `pending`). The
  /// three fields must match one approved fleet (`fleet_join_mismatch`,
  /// one message); one open request at a time (`409 request_pending`).
  Future<FleetInvitation> joinFleet(
    String code,
    String ownerName,
    String ownerEmail,
  ) async => FleetInvitation.fromJson(
    await _api.post(
      fleetJoinPath,
      body: FleetJoinRequest(
        code: code,
        ownerName: ownerName,
        ownerEmail: ownerEmail,
      ).toJson(),
    ),
  );

  /// `POST /driver/fleet/invite { phone }` (the owner; round 4b): an
  /// invite the driver accepts, `201 FleetInvitation` (`owner_invite`).
  Future<FleetInvitation> inviteDriver(String phone) async =>
      FleetInvitation.fromJson(
        await _api.post(
          fleetInvitePath,
          body: {'phone': phone.replaceAll(RegExp(r'[\s\-()]'), '')},
        ),
      );

  /// `GET /driver/fleet/invitations`: a driver's incoming invites and own
  /// request; an owner's fleet's open requests and invites.
  Future<List<FleetInvitation>> invitations() async {
    final page = await _api.get(fleetInvitationsPath);
    final items = page['items'];
    return [
      if (items is List)
        for (final item in items)
          if (item is Map)
            FleetInvitation.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  /// `POST /driver/fleet/invitations/{id}/accept`: links the driver.
  Future<FleetInvitation> acceptInvitation(String invitationId) =>
      _invitationAction(invitationId, 'accept');

  /// `POST /driver/fleet/invitations/{id}/decline`.
  Future<FleetInvitation> declineInvitation(String invitationId) =>
      _invitationAction(invitationId, 'decline');

  /// `POST /driver/fleet/invitations/{id}/cancel`: one's own request or
  /// invite, taken back.
  Future<FleetInvitation> cancelInvitation(String invitationId) =>
      _invitationAction(invitationId, 'cancel');

  Future<FleetInvitation> _invitationAction(
    String invitationId,
    String action,
  ) async => FleetInvitation.fromJson(
    await _api.post(invitationActionPath(invitationId, action)),
  );

  /// `GET /notifications?limit&unreadOnly&group|excludeGroup&cursor`:
  /// newest first (contract v0.18.202 filters; both at once is refused
  /// here, before any request, as the server would answer 400).
  Future<List<ServerNotification>> notifications({
    int limit = 50,
    bool unreadOnly = false,
    List<NoticeGroup> group = const [],
    List<NoticeGroup> excludeGroup = const [],
    String? cursor,
  }) async => (await notificationsPage(
    limit: limit,
    unreadOnly: unreadOnly,
    group: group,
    excludeGroup: excludeGroup,
    cursor: cursor,
  )).items;

  /// One page of [notifications] with the server's `nextCursor` (null on
  /// the last page). The server hides `surge_started`; a chat row is
  /// dropped here all the same ([chatKind]).
  Future<NoticePage> notificationsPage({
    int limit = 50,
    bool unreadOnly = false,
    List<NoticeGroup> group = const [],
    List<NoticeGroup> excludeGroup = const [],
    String? cursor,
  }) async {
    if (group.isNotEmpty && excludeGroup.isNotEmpty) {
      throw ArgumentError('group and excludeGroup cannot be sent together');
    }
    final query = <String>[
      'limit=$limit',
      if (unreadOnly) 'unreadOnly=true',
      for (final g in group) 'group=${g.name}',
      for (final g in excludeGroup) 'excludeGroup=${g.name}',
      if (cursor != null && cursor.isNotEmpty)
        'cursor=${Uri.encodeQueryComponent(cursor)}',
    ];
    final page = await _api.get('$notificationsPath?${query.join('&')}');
    final next = page['nextCursor'];
    return NoticePage(
      items: _notificationsFrom(page),
      nextCursor: next is String && next.isNotEmpty ? next : null,
    );
  }

  List<ServerNotification> _notificationsFrom(Map<String, dynamic> page) {
    final items = page['items'];
    return [
      if (items is List)
        for (final item in items)
          if (item is Map && item['kind'] != chatKind)
            ServerNotification.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  /// Owner rule (v0.18.5 `chat.appStorage.noBellNotice`, "Never store
  /// messages between rider or driver in driver app"): a chat row is
  /// dropped here, at the boundary, even if an older server still sends
  /// one; it is never shown, counted from a list or cached.
  static const chatKind = 'trip_message';

  /// Contract v0.18.202: `GET /notifications/unread-counts`.
  static const unreadCountsPath = '$notificationsPath/unread-counts';

  Future<NoticeUnreadCounts> unreadCounts() async =>
      NoticeUnreadCounts.fromJson(await _api.get(unreadCountsPath));

  /// `POST /notifications/{id}/read`.
  Future<ServerNotification> markNotificationRead(
    String notificationId,
  ) async => ServerNotification.fromJson(
    await _api.post(notificationReadPath(notificationId)),
  );

  /// `POST /driver/fleet/leave`.
  Future<DriverAccount> leaveFleet() async =>
      DriverAccount.fromJson(await _api.post(fleetLeavePath));

  /// Contract v0.17.0 (owner item 7): `POST /driver/fleet/start-company
  /// { expectedVersion, company }`, "Start my own company". The account
  /// becomes a fleet with a new pending fleet and goes on hold; the
  /// documents it has stay, only the company's and the cars' are new.
  Future<DriverAccount> startCompany(
    FleetCompany company,
    int expectedVersion,
  ) async => DriverAccount.fromJson(
    await _api.post(
      startCompanyPath,
      body: {'expectedVersion': expectedVersion, 'company': company.toJson()},
    ),
  );

  /// `POST /driver/fleet/drivers/{driverId}/remove` (the owner; 204).
  Future<void> removeFleetDriver(String driverId) =>
      _api.post(removeDriverPath(driverId));

  /// `GET /driver/vehicles`: the fleet's cars (a member sees the approved
  /// ones; a driver without a fleet gets none).
  Future<List<FleetVehicle>> vehicles() async {
    final page = await _api.get(vehiclesPath);
    final items = page['items'];
    return [
      if (items is List)
        for (final item in items)
          if (item is Map)
            FleetVehicle.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  /// `POST /driver/vehicles` (fleet accounts; 201).
  Future<FleetVehicle> addVehicle(NewVehicle vehicle) async =>
      FleetVehicle.fromJson(
        await _api.post(vehiclesPath, body: vehicle.toJson()),
      );

  /// `PATCH /driver/profile { expectedVersion, vehicleId }`: the car this
  /// driver drives. `409 conflict` / `vehicle_in_use` when another driver
  /// is out with it.
  Future<DriverAccount> pickVehicle(
    String vehicleId,
    int expectedVersion,
  ) async => DriverAccount.fromJson(
    await _api.patch(
      profilePath,
      body: {'expectedVersion': expectedVersion, 'vehicleId': vehicleId},
    ),
  );

  /// `PATCH /driver/profile { language }` (contract v0.18.12): the app
  /// language saved to the account, so the server's notices and pushes
  /// come in it (G9 live 2026-11-02, as the rider's PATCH /rider/profile).
  ///
  /// [withAppLanguage]: the server knows `appLanguage`; it goes along, or
  /// the save counts as one from an older app and empties it.
  Future<DriverAccount> saveLanguage(
    String language,
    int expectedVersion, {
    bool withAppLanguage = false,
  }) async => DriverAccount.fromJson(
    await _api.patch(
      profilePath,
      body: {
        'expectedVersion': expectedVersion,
        'language': language,
        if (withAppLanguage) 'appLanguage': language,
      },
    ),
  );

  /// `PATCH /driver/profile { appLanguage }` alone (contract
  /// `noticeLanguage.appLanguage.report`): the language the app shows. No
  /// expectedVersion; the profile's version and language stay.
  Future<DriverAccount> reportAppLanguage(String language) async =>
      DriverAccount.fromJson(
        await _api.patch(profilePath, body: {'appLanguage': language}),
      );

  /// `GET /driver/documents`: the account's and its cars' documents.
  Future<List<AccountDocument>> documents() async {
    final page = await _api.get(documentsPath);
    final items = page['items'];
    return [
      if (items is List)
        for (final item in items)
          if (item is Map)
            AccountDocument.fromJson(Map<String, dynamic>.from(item)),
    ];
  }

  /// `POST /driver/documents` (multipart): `type`, `ownerId` (a vehicleId
  /// for a car document), `expiresAt?`, and the `file` part. The server
  /// refuses files over 10 MB and types other than JPEG, PNG, HEIC or PDF
  /// (`file_too_large`, `unsupported_file_type`).
  Future<AccountDocument> uploadDocument({
    required String type,
    required Uint8List bytes,
    required String fileName,
    required String mediaType,
    String? ownerId,
    DateTime? expiresAt,
    // v0.18.164: the same key for every try of one picked file.
    String? idempotencyKey,
  }) async => AccountDocument.fromJson(
    await _api.postMultipart(
      documentsPath,
      fields: {
        'type': type,
        if (ownerId != null) 'ownerId': ownerId,
        if (expiresAt != null) 'expiresAt': expiresAt.toUtc().toIso8601String(),
      },
      fileField: 'file',
      bytes: bytes,
      fileName: fileName,
      mediaType: mediaType,
      // Owner item 6: a slow upload is waited for up to 60 s.
      timeout: DocumentUploadPolicy.timeout,
      idempotencyKey: idempotencyKey,
    ),
  );
}

/// `AccountDeletion` (contract v0.18.134): `status` (`requested`) and, from
/// a v0.18.134 server, when it was asked and when the erase may run.
class AccountDeletionAnswer {
  const AccountDeletionAnswer({
    required this.status,
    this.requestedAt,
    this.eraseDueAt,
  });

  factory AccountDeletionAnswer.fromJson(Map<String, dynamic> json) =>
      AccountDeletionAnswer(
        status: '${json['status'] ?? 'requested'}',
        requestedAt: DateTime.tryParse('${json['requestedAt'] ?? ''}'),
        eraseDueAt: DateTime.tryParse('${json['eraseDueAt'] ?? ''}'),
      );

  final String status;
  final DateTime? requestedAt;
  final DateTime? eraseDueAt;
}

/// Contract v0.18.145 `DriverHomeBadges`: what `GET /driver/home-badges`
/// answers. [onboardingSettings] is null while the account has no country.
class DriverHomeBadges {
  const DriverHomeBadges({
    required this.profile,
    required this.unread,
    required this.reminders,
    required this.onboardingSettings,
  });

  final DriverAccount profile;
  final List<ServerNotification> unread;
  final DriverReminderList reminders;
  final OnboardingSettings? onboardingSettings;
}
