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
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/presentation/driver/profile/profile_row.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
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

  // Driver new design (P3, wprof1.png): the header card's avatar colour.
  static const Color _avatar = Color(0xFF465F78);

  /// Round 4: the live account session, when the build requires one.
  DriverAccountSession? get _liveSession =>
      DriverRuntimeConfig.current.authRequired
      ? accountSessionOf(context)
      : null;

  DriverAccount? get _liveAccount => _liveSession?.account;

  @override
  Widget build(BuildContext context) {
    final busy = _logoutBusy;
    VoidCallback? open(Widget page, {bool refreshVehicle = false}) => busy
        ? null
        : () => _openPage(context, page, refreshVehicle: refreshVehicle);
    ProfileRow row(_ProfileItem item) => ProfileRow(
      key: item.key,
      icon: item.icon,
      title: item.title,
      subtitle: item.detail == null
          ? null
          : _detail(item.detail!, strong: item.strongDetail),
      trailing: item.badge > 0
          ? InvitationBadge(item.badge, small: true)
          : null,
      chevron: true,
      onTap: open(item.page),
    );
    return PopScope(
      canPop: !busy,
      // Driver new design (P3, wprof1.png): the shared white page. Its
      // header (back, title, X) replaces today's app bar; the settings gear
      // is not in the approved picture (Settings stays in the main menu).
      // While a log out runs, PopScope keeps back and X on this page.
      child: MoveraPage(
        title: tr.profile,
        white: true,
        children: [
          _header(),
          FutureBuilder<({String vehicle, String plate})?>(
            future: _identity,
            builder: (context, snapshot) {
              // driver-81: blank while reading; "unavailable" only when the
              // read ended without a vehicle. Round 4 (live): a driver
              // account without a fleet waits for the fleet's cars. Job 33:
              // the line's place is kept while reading.
              final done = snapshot.connectionState == ConnectionState.done;
              final detail = _liveAccount?.awaitsFleet == true
                  ? tr.holdWaitingFleetVehicle
                  : snapshot.data?.vehicle ??
                        (done ? tr.vehicleDataUnavailable : '');
              return MoveraThinList(
                children: [
                  ProfileRow(
                    icon: MoveraIcon.taxi,
                    title: tr.vehicles,
                    subtitle: detail.isEmpty
                        ? (done ? null : _detail(' ', hidden: true))
                        : _detail(detail),
                    onTap: open(const DriverVehicles(), refreshVehicle: true),
                  ),
                ],
              );
            },
          ),
          _Line(),
          MoveraThinList(
            children: [
              // Round 4b: the details may be changed while Movera still
              // checks the account (a resend replaces them).
              if (_liveAccount?.canSendDetails == true)
                row(
                  _item(
                    MoveraIcon.userId,
                    ptr.acctDetailsTitle,
                    // v0.18.166 (signupV2): the "Vos informations" +
                    // checklist. The old DriverDetailsScreen stays (Rule 21).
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
                ),
              if (_liveSession != null) ...[
                row(
                  _item(
                    MoveraIcon.phone,
                    tr.contactChangePhone,
                    ContactChangeScreen(
                      account: _liveSession!,
                      kind: ContactKind.phone,
                    ),
                  ),
                ),
                row(_emailItem(_liveSession!)),
                row(
                  _item(
                    MoveraIcon.buildings2,
                    tr.myFleet,
                    MyFleetScreen(account: _liveSession!),
                    badge: _liveAccount?.pendingFleetInvitations ?? 0,
                  ),
                ),
              ],
              // v0.18.155 (contract.json#driverProfile.apps.driver): what
              // riders see when they tap the driver card.
              if (LiveDriverServices.instance case final live?)
                row(
                  _item(
                    MoveraIcon.userCircle,
                    ptr.mppTitle,
                    // Built here (Profile loads on first open) so the first
                    // web download stays under its gzip limit.
                    MyPublicProfileScreen(
                      api: LivePublicProfile(api: live.api),
                      // The photo this page already read: no second fetch.
                      photo: _photo,
                    ),
                  ),
                ),
              row(_item(MoveraIcon.graphUp, tr.analytics, const Analytics())),
              row(_item(MoveraIcon.card, tr.myBank, const MyBank())),
              row(
                _item(
                  MoveraIcon.documentText,
                  tr.documents,
                  driverDocumentsScreen(),
                ),
              ),
            ],
          ),
          _Line(),
          MoveraThinList(
            children: [
              row(
                _item(
                  MoveraIcon.shieldCheck,
                  tr.privacyPolicyTitle,
                  LegalDocumentScreen.privacy,
                ),
              ),
              row(
                _item(
                  MoveraIcon.clipboardText,
                  tr.termsOfService,
                  LegalDocumentScreen.terms,
                ),
              ),
              row(
                _item(
                  MoveraIcon.questionCircle,
                  ptr.helpCenter,
                  supportScreen(),
                ),
              ),
            ],
          ),
          _Line(),
          MoveraThinList(
            children: [
              // v0.18.134 (contract.json#accountDeletion.driver): a confirm
              // step, then the request; 202 signs out and wipes the phone.
              if (_liveSession != null)
                row(
                  _item(
                    MoveraIcon.trashBinTrash,
                    ptr.acctDeleteTitle,
                    DeleteAccountScreen(
                      account: _liveSession!,
                      onDeleted: (context) async {
                        await signOutDriver(context);
                      },
                    ),
                  ),
                ),
              ProfileRow(
                key: const ValueKey('profile-logout'),
                icon: MoveraIcon.logOut,
                title: tr.logOut,
                tone: MoveraTone.red,
                chevron: false,
                onTap: busy ? null : () => _confirmLogout(context),
              ),
            ],
          ),
          const AppVersionLine(),
        ],
      ),
    );
  }

  /// wprof1.png: the grey card with the photo or initials, the name, the
  /// rating (when the driver has one, as in the main menu) and the status.
  Widget _header() {
    final active = _liveAccount?.isActive == true;
    final performance = DriverPerformanceConfig.current;
    final rated = performance.rating != null && !performance.isSample;
    return Padding(
      padding: const EdgeInsets.fromLTRB(23.46, 16.29, 23.46, 6.52),
      child: Container(
        constraints: const BoxConstraints(minHeight: 76.9),
        padding: const EdgeInsets.fromLTRB(12.38, 10, 13.03, 10),
        decoration: BoxDecoration(
          color: MoveraPageColors.body,
          borderRadius: BorderRadius.circular(9.78),
        ),
        child: Row(
          children: [
            // Owner 2026-11-29: the driver's own sign-up photo when he added
            // one; else his initials (L-a Q1, no stock photo).
            if (_photo case final photo?)
              CircleAvatar(
                key: const ValueKey('profile-header-photo'),
                radius: 26.07,
                backgroundColor: _avatar,
                backgroundImage: MemoryImage(photo),
              )
            else
              InitialsAvatar(
                key: const ValueKey('profile-header-initials'),
                name: _liveAccount?.fullName ?? '',
                radius: 26.07,
                background: _avatar,
              ),
            const SizedBox(width: 11.73),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(
                    _headerName,
                    textKey: const ValueKey('profile-header-name'),
                    style: MoveraPageText.style(
                      16.94,
                      weight: FontWeight.w600,
                      line: 22.8,
                    ),
                  ),
                  Wrap(
                    spacing: 9,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (rated)
                        Semantics(
                          label: '${tr.rating} ${performance.ratingLabel}',
                          excludeSemantics: true,
                          child: Text(
                            '★ ${performance.ratingLabel}',
                            key: const ValueKey('profile-header-rating'),
                            style: MoveraPageText.style(
                              14,
                              color: _headerSecond,
                              line: 20.2,
                            ),
                          ),
                        ),
                      KeepWordsText(
                        _headerStatus,
                        textKey: const ValueKey('profile-header-status'),
                        style: MoveraPageText.style(
                          14,
                          weight: active ? FontWeight.w500 : FontWeight.w400,
                          color: active
                              ? MoveraPageColors.green
                              : _headerSecond,
                          line: 20.2,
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
    );
  }

  static const Color _headerSecond = Color(0xFF4A4D55);

  /// The second line of a row; [strong] = G30's "Not verified" (dark,
  /// medium weight). [hidden] keeps the line's place while reading.
  Widget _detail(String text, {bool strong = false, bool hidden = false}) =>
      ExcludeSemantics(
        excluding: hidden,
        child: KeepWordsText(
          text,
          style: ProfileRow.detailStyle(strong: strong),
        ),
      );

  _ProfileItem _item(
    MoveraIcon icon,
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
      MoveraIcon.letter,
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
      strongDetail: email != null && !verified,
    );
  }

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

/// wprof1.png: the grey gap (24 px) between the groups of the white page.
/// Not a shared part yet (asked of 3B in the report).
class _Line extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 7.82,
    child: ColoredBox(color: MoveraPageColors.body),
  );
}

class _ProfileItem {
  const _ProfileItem(
    this.icon,
    this.title,
    this.page, {
    this.badge = 0,
    this.key,
    this.detail,
    this.strongDetail = false,
  });
  final MoveraIcon icon;
  final String title;
  final Widget page;

  /// G30: the row's key (`profile-email`).
  final Key? key;

  /// G30: a second line under the title (the e-mail and its state).
  final String? detail;

  /// G30: the "Not verified" line is dark.
  final bool strongDetail;

  /// Round 4b: invitations waiting in My fleet.
  final int badge;
}
