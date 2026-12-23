// v0.18.162: the country step loads with this deferred part (web budget:
// no new deferred library in the first download).
export 'package:movera/presentation/driver/account/driver_country_screen.dart';
export 'package:movera/presentation/driver/account/driver_details_screen.dart';
export 'package:movera/presentation/driver/signup/signup_entry.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/widgets/initials_avatar.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/vehicle/local_vehicle_store.dart';
import 'package:movera/presentation/driver/analytics/analytics.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/presentation/driver/profile/delete_account.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/presentation/driver/account/contact_change_screen.dart';
import 'package:movera/presentation/driver/signup/signup_entry.dart';
import 'package:movera/presentation/driver/account/fleet_invitations.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/auth/driver_sign_out.dart';
import 'package:movera/presentation/driver/my%20bank/my_bank.dart';
import 'package:movera/presentation/driver/profile/app_version_line.dart';
import 'package:movera/presentation/driver/profile/legal_document.dart';
import 'package:movera/presentation/driver/profile/my_public_profile.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_public_profile.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/presentation/driver/vehicles/vehicles.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/presentation/driver/profile/profile_solar_icons.dart';
import 'package:movera/widgets/large_text.dart';

class DriverProfile extends StatefulWidget {
  const DriverProfile({super.key});

  @override
  State<DriverProfile> createState() => _DriverProfileState();
}

class _DriverProfileState extends State<DriverProfile> {
  final _vehicles = LocalVehicleStore();
  late Future<({String vehicle, String plate})?> _identity;
  bool _logoutBusy = false;

  bool _liveRead = false;

  /// Owner 2026-11-29: the sign-up photo in the avatar (null = initials).
  Uint8List? _photo;
  String? _photoFor;

  /// The session listened to; dispose may not look it up again (the
  /// tree is gone by then).
  DriverAccountSession? _listened;

  @override
  void initState() {
    super.initState();
    _identity = _vehicles.primaryIdentity();
    LocalVehicleStore.changes.addListener(_vehicleChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Round 4b (live): the picked fleet car, read through the server (the
    // scope is only reachable here, not in initState).
    final live = _liveSession;
    if (!_liveRead && live != null) {
      _liveRead = true;
      _identity = _readIdentity();
      // The header follows the account; a session opened without a profile
      // read yet (a restored token) reads it now.
      _listened = live..addListener(_accountChanged);
      _readPhoto();
      if (live.account == null) {
        unawaited(
          live.refresh().then((_) => _vehicleChanged(), onError: (_) {}),
        );
      }
    }
  }

  void _accountChanged() {
    if (mounted) setState(() {});
    _readPhoto();
  }

  /// Reads the sign-up photo once per photo document; initials meanwhile.
  void _readPhoto() {
    final live = _liveSession;
    if (live == null) return;
    final key = [
      for (final d in live.account?.documents ?? const <DocumentSummary>[])
        if (d.type == 'profile_photo') '${d.documentId}:${d.status}',
    ].join(',');
    if (key == _photoFor) return;
    _photoFor = key;
    if (key.isEmpty) {
      if (_photo != null && mounted) setState(() => _photo = null);
      return;
    }
    unawaited(
      live.repository.profilePhotoBytes(live.account).then((bytes) {
        if (mounted && _photoFor == key) setState(() => _photo = bytes);
      }, onError: (_) {}),
    );
  }

  Future<({String vehicle, String plate})?> _readIdentity() {
    final live = _liveSession;
    return live == null ? _vehicles.primaryIdentity() : _liveIdentity(live);
  }

  /// The car this account has picked (`Driver.vehicleId`) among the fleet's.
  Future<({String vehicle, String plate})?> _liveIdentity(
    DriverAccountSession live,
  ) async {
    final id = live.account?.vehicleId;
    if (id == null) return null;
    try {
      for (final car in await live.repository.vehicles()) {
        if (car.vehicleId == id) {
          return (vehicle: '${car.make} ${car.model}'.trim(), plate: car.plate);
        }
      }
    } catch (_) {
      // Offline: the line stays blank rather than wrong.
    }
    return null;
  }

  /// Round 4b (live): the signed-in driver's name and account status instead
  /// of the demo's sample profile.
  String get _headerName {
    final account = _liveAccount;
    if (account == null) return ptr.profSampleDriver;
    final name = account.fullName.trim();
    return name.isEmpty ? ptr.profLiveNoNameYet : name;
  }

  String get _headerStatus {
    final account = _liveAccount;
    if (account == null) return ptr.profDemoNoVerified;
    // v0.10.4: the contract word (statusWords driverAccountStatus).
    return statusWord(tr, 'driverAccountStatus', account.accountStatus) ??
        tr.swDriverAccountStatusPending;
  }

  void _vehicleChanged() {
    if (mounted && !_logoutBusy) {
      setState(() {
        _identity = _readIdentity();
      });
    }
  }

  @override
  void dispose() {
    LocalVehicleStore.changes.removeListener(_vehicleChanged);
    _listened?.removeListener(_accountChanged);
    super.dispose();
  }

  Future<void> _openPage(
    BuildContext context,
    Widget page, {
    bool refreshVehicle = false,
  }) async {
    if (_logoutBusy || !mounted) {
      return;
    }
    await pushSingle(context, RightToLeftTransition(page));
    if (mounted && refreshVehicle) {
      setState(() {
        _identity = _readIdentity();
      });
    }
  }

  // Profile redesign (owner 2026-11-28, mockup v1): white, black text,
  // cards with a 1 px #ECECEC border and 16 px corners.
  static const Color _ink = Colors.black;
  static const Color _muted = Color(0xFF6B6B6B);
  static const Color _line = Color(0xFFECECEC);
  static const Color _divider = Color(0xFFF2F2F2);
  static const Color _chevron = Color(0xFFC4C4C4);

  /// Owner 2026-11-28: the dot before an active status is Movera green.
  static const Color _activeDot = Color(0xFF2FBF5B);

  /// Round 4: the live account session, when the build requires one.
  DriverAccountSession? get _liveSession =>
      DriverRuntimeConfig.current.authRequired
      ? accountSessionOf(context)
      : null;

  DriverAccount? get _liveAccount => _liveSession?.account;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_logoutBusy,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            tooltip: tr.back,
            onPressed: _logoutBusy ? null : () => maybePopOwned(context),
            icon: const ProfileSolarIcon(ProfileSolar.back, size: 22),
          ),
          centerTitle: true,
          title: Text(
            tr.profile,
            style: const TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
          actions: [
            IconButton(
              tooltip: tr.settings,
              onPressed: _logoutBusy
                  ? null
                  : () => _openPage(context, settingsScreen()),
              icon: const ProfileSolarIcon(ProfileSolar.settings, size: 22),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 20),
              child: Row(
                children: [
                  // Owner 2026-11-29: the driver's own sign-up photo when he
                  // added one; else his initials (L-a Q1, no stock photo).
                  if (_photo case final photo?)
                    CircleAvatar(
                      key: const ValueKey('profile-header-photo'),
                      radius: 28,
                      backgroundColor: Colors.black,
                      backgroundImage: MemoryImage(photo),
                    )
                  else
                    InitialsAvatar(
                      key: const ValueKey('profile-header-initials'),
                      name: _liveAccount?.fullName ?? '',
                      radius: 28,
                      background: Colors.black,
                    ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        KeepWordsText(
                          _headerName,
                          textKey: const ValueKey('profile-header-name'),
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Container(
                              key: const ValueKey('profile-header-dot'),
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _liveAccount?.isActive == true
                                    ? _activeDot
                                    : _muted,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _headerStatus,
                                key: const ValueKey('profile-header-status'),
                                style: const TextStyle(
                                  color: Color(0xFF6B6B6B),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            FutureBuilder<({String vehicle, String plate})?>(
              future: _identity,
              builder: (context, snapshot) => _link(
                context,
                icon: ProfileSolar.car,
                title: tr.vehicles,
                // driver-81: blank while reading; "unavailable" only when the
                // read ended without a vehicle.
                // Round 4 (live): a driver account without a fleet waits
                // for the fleet's cars.
                detail: _liveAccount?.awaitsFleet == true
                    ? tr.holdWaitingFleetVehicle
                    : snapshot.data?.vehicle ??
                          (snapshot.connectionState == ConnectionState.done
                              ? tr.vehicleDataUnavailable
                              : ''),
                // Job 33: the read always ends with a line here, so its
                // place is kept meanwhile and the page below does not move.
                reserveDetail: snapshot.connectionState != ConnectionState.done,
                page: const DriverVehicles(),
                refreshVehicle: true,
              ),
            ),
            const SizedBox(height: 14),
            _group(context, [
              // Round 4b: the details may be changed while Movera still
              // checks the account (a resend replaces them).
              if (_liveAccount?.canSendDetails == true)
                _item(
                  ProfileSolar.details,
                  ptr.acctDetailsTitle,
                  // v0.18.166 (signupV2, review 2026-11-26): the new
                  // "Vos informations" + checklist, which send the address
                  // and personnummer the server now requires. The old
                  // DriverDetailsScreen stays in the code (Rule 21).
                  SignupEntry(
                    key: const ValueKey('profile-details'),
                    account: _liveSession!,
                    phone: null,
                    onHome: (context) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(ptr.acctDetailsSaved)),
                      );
                      maybePopOwned(context);
                    },
                  ),
                ),
              if (_liveSession != null) ...[
                _item(
                  ProfileSolar.phone,
                  tr.contactChangePhone,
                  ContactChangeScreen(
                    account: _liveSession!,
                    kind: ContactKind.phone,
                  ),
                ),
                _emailItem(_liveSession!),
              ],
              if (_liveSession != null)
                _item(
                  ProfileSolar.fleet,
                  tr.myFleet,
                  MyFleetScreen(account: _liveSession!),
                  badge: _liveAccount?.pendingFleetInvitations ?? 0,
                ),
              // v0.18.155 (contract.json#driverProfile.apps.driver): what
              // riders see when they tap the driver card.
              if (LiveDriverServices.instance case final live?)
                _item(
                  ProfileSolar.publicProfile,
                  ptr.mppTitle,
                  // Built here (Profile loads on first open) so the first web
                  // download stays under its gzip limit.
                  MyPublicProfileScreen(
                    api: LivePublicProfile(api: live.api),
                    // The photo this page already read: no second fetch.
                    photo: _photo,
                  ),
                ),
              _item(ProfileSolar.analytics, tr.analytics, const Analytics()),
              _item(ProfileSolar.bank, tr.myBank, const MyBank()),
              _item(
                ProfileSolar.documents,
                tr.documents,
                driverDocumentsScreen(),
              ),
            ]),
            const SizedBox(height: 14),
            _group(context, [
              _item(
                ProfileSolar.privacy,
                tr.privacyPolicyTitle,
                LegalDocumentScreen.privacy,
              ),
              _item(
                ProfileSolar.terms,
                tr.termsOfService,
                LegalDocumentScreen.terms,
              ),
              _item(ProfileSolar.help, ptr.helpCenter, supportScreen()),
              // v0.18.134 (contract.json#accountDeletion.driver): a confirm
              // step, then the request; 202 signs out and wipes the phone.
              if (_liveSession != null)
                _item(
                  ProfileSolar.delete,
                  ptr.acctDeleteTitle,
                  DeleteAccountScreen(
                    account: _liveSession!,
                    onDeleted: (context) async {
                      await signOutDriver(context);
                    },
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            _card(
              InkWell(
                key: const ValueKey('profile-logout'),
                onTap: _logoutBusy ? null : () => _confirmLogout(context),
                child: _row(
                  icon: ProfileSolar.logout,
                  title: tr.logOut,
                  // Owner 2026-11-29: "Logga ut" stays red as before.
                  titleColor: const Color(0xFFB84F3D),
                  chevron: false,
                ),
              ),
            ),
            const AppVersionLine(),
          ],
        ),
      ),
    );
  }

  /// A white card with the 1 px #ECECEC border and 16 px corners.
  Widget _card(Widget child) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
      ),
      child: Material(color: Colors.white, child: child),
    );
  }

  /// One row: the icon on a 34 px white square with a thin border, the
  /// title (and a second line), a badge and a small grey chevron.
  Widget _row({
    required ProfileSolar icon,
    required String title,
    Color titleColor = _ink,
    String? detail,
    Color? detailColor,
    FontWeight detailWeight = FontWeight.w400,
    int badge = 0,
    bool chevron = true,
    bool reserveDetail = false,
  }) {
    final showDetail = detail != null && detail.isNotEmpty;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _line),
              ),
              child: ProfileSolarIcon(icon),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KeepWordsText(
                      title,
                      style: TextStyle(
                        color: titleColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (showDetail || reserveDetail) ...[
                      const SizedBox(height: 1),
                      ExcludeSemantics(
                        excluding: !showDetail,
                        child: Text(
                          showDetail ? detail : ' ',
                          style: TextStyle(
                            color: detailColor ?? _muted,
                            fontSize: 12,
                            fontWeight: detailWeight,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (badge > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InvitationBadge(badge, small: true),
              ),
            if (chevron)
              const ProfileSolarIcon(
                ProfileSolar.chevron,
                size: 16,
                color: _chevron,
              ),
          ],
        ),
      ),
    );
  }

  Widget _link(
    BuildContext context, {
    required ProfileSolar icon,
    required String title,
    required String detail,
    required Widget page,
    bool refreshVehicle = false,
    bool reserveDetail = false,
  }) {
    return _card(
      InkWell(
        onTap: _logoutBusy
            ? null
            : () => _openPage(context, page, refreshVehicle: refreshVehicle),
        child: _row(
          icon: icon,
          title: title,
          detail: detail,
          reserveDetail: reserveDetail,
        ),
      ),
    );
  }

  Widget _group(BuildContext context, List<_ProfileItem> items) {
    return _card(
      Column(
        children: [
          for (final (index, item) in items.indexed) ...[
            if (index > 0)
              const Divider(height: 1, thickness: 1, color: _divider),
            InkWell(
              key: item.key,
              onTap: _logoutBusy ? null : () => _openPage(context, item.page),
              child: _row(
                icon: item.icon,
                title: item.title,
                detail: item.detail,
                detailColor: item.detailColor,
                detailWeight: item.detailColor == null
                    ? FontWeight.w400
                    : FontWeight.w500,
                badge: item.badge,
              ),
            ),
          ],
        ],
      ),
    );
  }

  _ProfileItem _item(
    ProfileSolar icon,
    String title,
    Widget page, {
    int badge = 0,
  }) {
    return _ProfileItem(icon, title, page, badge: badge);
  }

  /// G30 (contract v0.18.76 `emailVerified.apps.driver`, owner Q2 "Keep,
  /// show Not verified"): "E-mail" with the address and Verified / Not
  /// verified ("No e-mail" without one). A Not verified address opens the
  /// code check with it filled; otherwise the normal change.
  _ProfileItem _emailItem(DriverAccountSession session) {
    final account = session.account;
    final email = account?.email;
    final verified = account?.emailVerified == true;
    return _ProfileItem(
      ProfileSolar.email,
      tr.acctEmail,
      ContactChangeScreen(
        account: session,
        kind: ContactKind.email,
        verifyCurrent: email != null && !verified ? email : null,
      ),
      key: const ValueKey('profile-email'),
      detail: email == null
          ? ptr.contactEmailNone
          : verified
          ? ptr.contactEmailVerified(email)
          : ptr.contactEmailNotVerified(email),
      detailColor: email != null && !verified ? _notVerified : null,
    );
  }

  /// G30: the "Not verified" detail. Profile redesign (owner 2026-11-28):
  /// black (medium weight) instead of the reminders' orange.
  static const Color _notVerified = Colors.black;

  Future<void> _confirmLogout(BuildContext context) async {
    if (_logoutBusy || !mounted || ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    // Finder A3 (2026-11-07): the trip drawer reaches Profile. A log out
    // mid-trip left the trip live on the server and the rider with a
    // frozen car, so it waits until the trip has ended (no sign-out, the
    // saved trip stays).
    if (DriverRuntimeScope.maybeOf(context)?.session.activeTripId != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr.fleetOnTrip)));
      return;
    }
    setState(() => _logoutBusy = true);
    try {
      await _performLogout(context);
    } finally {
      if (mounted) setState(() => _logoutBusy = false);
    }
  }

  Future<void> _performLogout(BuildContext context) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        void close(bool result) {
          if (!dialogContext.mounted ||
              ModalRoute.of(dialogContext)?.isCurrent != true) {
            return;
          }
          popOwned(dialogContext, result);
        }

        return MoveraDialogTheme(
          child: AlertDialog(
            backgroundColor: Colors.white,
            title: WholeWordsText(ptr.logOutQ),
            content: Text(ptr.profLogOutClears),
            actions: [
              TextButton(onPressed: () => close(false), child: Text(tr.stay)),
              FilledButton(
                onPressed: () => close(true),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF252E3A),
                ),
                child: Text(tr.logOut),
              ),
            ],
            // Job 35: from text 1.6 a long dialog scrolls; its buttons stay.
            scrollable: isLargeText(dialogContext),
          ),
        );
      },
    );
    if (leave == true &&
        context.mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      if (!await signOutDriver(context) && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(ptr.profCouldNotClear)));
      }
    }
  }
}

class _ProfileItem {
  const _ProfileItem(
    this.icon,
    this.title,
    this.page, {
    this.badge = 0,
    this.key,
    this.detail,
    this.detailColor,
  });
  final ProfileSolar icon;
  final String title;
  final Widget page;

  /// G30: the row's key (`profile-email`).
  final Key? key;

  /// G30: a second line under the title (the e-mail and its state).
  final String? detail;
  final Color? detailColor;

  /// Round 4b: invitations waiting in My fleet.
  final int badge;
}
