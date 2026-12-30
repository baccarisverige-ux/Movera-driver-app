import 'package:flutter/material.dart';
import 'package:movera/core/api/comes_back_online.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/auth/phone_country.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/fleet_actions.dart';
import 'package:movera/presentation/driver/account/fleet_car_row.dart';
import 'package:movera/presentation/driver/account/fleet_invitations.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:movera/presentation/driver/account/start_company_screen.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/presentation/driver/account/fleet_seller_details_screen.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:share_plus/share_plus.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// Profile › My fleet (live, contract v0.5.3 §14). A driver account
/// without a fleet answers the owners' invites here, sees his own open
/// request (Cancel) or asks to join one; a member sees the company, its
/// approved cars (picks the one he drives) and can leave; the owner sees
/// the company with its code to share, the pending requests (Accept /
/// Decline) and his invites (Cancel, and Invite driver by phone), every
/// driver (with Remove) and every car (with Add car). The profile and the
/// invitations are read again when the screen opens or the app comes back
/// (round 4b).
class MyFleetScreen extends StatefulWidget {
  const MyFleetScreen({
    super.key,
    required this.account,
    this.share,
    this.openAddCar = false,
  });

  final DriverAccountSession account;

  /// Contract v0.18.159 (fleetNeedsCar): opened from the Home line "Add
  /// your first car": Add car opens on top at once.
  final bool openAddCar;

  /// The share sheet; tests hand in a recorder.
  final Future<void> Function(String text)? share;

  @override
  State<MyFleetScreen> createState() => _MyFleetScreenState();
}

class _MyFleetScreenState extends State<MyFleetScreen>
    with WidgetsBindingObserver, ComesBackOnline<MyFleetScreen> {
  FleetView? _view;

  /// Round 4b: a driver account's incoming invites and own request.
  List<FleetInvitation> _invitations = const [];
  bool _loading = true;
  String? _error;
  String? _busyId;

  DriverAccount? get _me => widget.account.account;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.account.addListener(_accountChanged);
    _refreshAll();
    if (widget.openAddCar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _addCar();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.account.removeListener(_accountChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the background: an invitation may have come or been
    // answered meanwhile.
    if (state == AppLifecycleState.resumed) _refreshAll();
  }

  void _accountChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_me?.awaitsFleet ?? false) {
        final invitations = await widget.account.repository.invitations();
        if (!mounted) return;
        setState(() {
          _view = null;
          _invitations = invitations;
        });
      } else {
        final view = await widget.account.repository.fleet();
        if (!mounted) return;
        setState(() {
          _view = view;
          _invitations = const [];
        });
      }
      backOnline();
    } catch (error) {
      if (!mounted) return;
      retryWhenOffline(error, _load);
      setState(
        () =>
            _error = accountErrorMessage(error, fallback: tr.fleetCouldNotLoad),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The profile (the fleet, the badge) and the fleet view or the
  /// invitations. Job 33 (owner 2026-12-22, a page whole in one answer
  /// time): with the account already known both are read side by side; the
  /// fleet view or the invitations are read again only when the new profile
  /// changed which of the two this account needs. Without a known account
  /// the profile comes first, as before.
  Future<void> _refreshAll() async {
    final profile = widget.account.refresh().then<void>(
      (_) {},
      // The fleet view below says what failed.
      onError: (Object _) {},
    );
    final before = _me?.awaitsFleet;
    if (before == null) {
      await profile;
      if (mounted) await _load();
      return;
    }
    final load = _load();
    await profile;
    await load;
    if (mounted && (_me?.awaitsFleet ?? before) != before) await _load();
  }

  /// Round 4b: accept, decline or cancel one invitation, then read
  /// everything again (an accept links the driver: the fleet shows).
  Future<void> _decide(FleetInvitation invitation, String action) async {
    if (action == 'decline' || action == 'cancel') {
      final yes = await confirmAccountAction(
        context,
        question: action == 'cancel'
            ? tr.fleetCancelInviteQ
            : tr.fleetDeclineInviteQ(
                _me?.fleet?.isOwner == true
                    ? (invitation.driverName ?? tr.fleetADriver)
                    : invitation.fleetName,
              ),
        yes: action == 'cancel' ? tr.fleetCancelInvite : tr.fleetDecline,
        red: true,
      );
      if (!yes || !mounted) return;
    }
    setState(() => _busyId = invitation.invitationId);
    try {
      final repository = widget.account.repository;
      final result = await switch (action) {
        'accept' => repository.acceptInvitation(invitation.invitationId),
        'decline' => repository.declineInvitation(invitation.invitationId),
        _ => repository.cancelInvitation(invitation.invitationId),
      };
      if (!mounted) return;
      if (action == 'accept' && result.status == 'accepted') {
        _snack(
          _me?.fleet?.isOwner == true
              ? tr.fleetDriverJoined(result.driverName ?? tr.fleetADriver)
              : tr.fleetJoined(result.fleetName),
        );
      }
      await _refreshAll();
    } catch (error) {
      if (mounted) {
        _snack(accountErrorMessage(error, fallback: tr.acctTryAgain));
        await _refreshAll();
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _invite(Fleet fleet) async {
    final invitation = await showInviteDriverSheet(
      context,
      account: widget.account,
      fleetCountry: fleet.country,
    );
    if (invitation == null || !mounted) return;
    _snack(
      tr.fleetInviteSent(
        invitation.phone == null
            ? invitation.driverName ?? ''
            : displayPhoneNumber(invitation.phone!),
      ),
    );
    await _refreshAll();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _share(Fleet fleet) async {
    final text = tr.fleetCodeShareText(
      fleet.name,
      fleet.code ?? '',
      fleet.ownerName,
      fleet.ownerEmail ?? _me?.email ?? '',
    );
    final share = widget.share;
    if (share != null) {
      await share(text);
    } else {
      await SharePlus.instance.share(ShareParams(text: text));
    }
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) _snack(tr.fleetCodeCopied);
  }

  Future<void> _pick(FleetVehicle vehicle) async {
    // One pick at a time (audit Phase 5): two would race on the version.
    if (_busyId != null) return;
    setState(() => _busyId = vehicle.vehicleId);
    try {
      if (await pickFleetCar(context, widget.account, vehicle)) await _load();
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _leave(Fleet fleet) async {
    final yes = await confirmAccountAction(
      context,
      question: tr.fleetLeaveQ(fleet.name),
      yes: tr.fleetLeave,
      red: true,
    );
    if (!yes || !mounted) return;
    setState(() => _busyId = 'leave');
    try {
      widget.account.replace(await widget.account.repository.leaveFleet());
      await _load();
    } catch (error) {
      if (mounted) {
        _snack(accountErrorMessage(error, fallback: tr.acctTryAgain));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _remove(FleetDriver driver) async {
    final yes = await confirmAccountAction(
      context,
      question: tr.fleetRemoveDriverQ(driver.fullName),
      yes: tr.fleetRemove,
      red: true,
    );
    if (!yes || !mounted) return;
    setState(() => _busyId = driver.driverId);
    try {
      await widget.account.repository.removeFleetDriver(driver.driverId);
      await _load();
    } catch (error) {
      if (mounted) {
        _snack(accountErrorMessage(error, fallback: tr.acctTryAgain));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// Owner item 7: "Start my own company"; the account comes back as a
  /// fleet waiting for Movera.
  Future<void> _startCompany() async {
    await pushSingle(
      context,
      RightToLeftTransition(StartCompanyScreen(account: widget.account)),
    );
    if (mounted) await _refreshAll();
  }

  /// v0.18.226 P1b (contract.json#sellerDetails, step 2G): the Company
  /// details row, read-only for the owner and the members.
  Widget _sellerDetailsBand() => MoveraBand(
    children: [
      MoveraRow(
        key: const ValueKey('fleet-seller-details'),
        icon: MoveraIcon.buildings2,
        title: tr.sellerTitle,
        onTap: () async {
          await pushSingle(
            context,
            RightToLeftTransition(
              FleetSellerDetailsScreen(account: widget.account),
            ),
          );
          if (mounted) await _refreshAll();
        },
      ),
    ],
  );

  /// "Start my own company": what it means, then the way there.
  List<Widget> _startCompanyParts() => [
    MoveraSection(tr.startCompanyTitle),
    MoveraBand(
      key: const ValueKey('fleet-start-company'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(15.64, 12.4, 15.64, 14.3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KeepWordsText(
                tr.startCompanyIntro,
                style: MoveraPageText.notice.copyWith(
                  color: MoveraTokens.of(context).notice,
                ),
              ),
              const SizedBox(height: 12),
              MoveraButton.white(
                key: const ValueKey('fleet-start-company-open'),
                label: tr.startCompanyTitle,
                onTap: _busyId == null ? _startCompany : null,
              ),
            ],
          ),
        ),
      ],
    ),
  ];

  /// Contract v0.18.159 (fleetNeedsCar, owner 2026-11-24 mockup B): no car
  /// yet; Add car is the row under it.
  Widget _noCar() => FleetRow(
    key: const ValueKey('fleet-no-car-card'),
    words: FleetWords(title: tr.fleetNoCarYet, below: [tr.fleetNoCarYetBody]),
  );

  Future<void> _addCar() async {
    await pushSingle(
      context,
      RightToLeftTransition(AddCarScreen(account: widget.account)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) =>
      MoveraPage(title: tr.myFleet, body: _body());

  Widget _list(List<Widget> children) => RefreshIndicator(
    color: MoveraTokens.of(context).text,
    onRefresh: _refreshAll,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        bottom: 28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: moveraSpaced(children),
    ),
  );

  /// Said by a screen reader where invitations wait for his answer.
  String? get _waitsForMe {
    final count = _me?.pendingFleetInvitations ?? 0;
    return count > 0 ? tr.fleetPendingInvitations(count) : null;
  }

  Widget _body() {
    final me = _me;
    if (me != null && me.awaitsFleet) return _awaitingFleet(me);
    if (_loading && _view == null) {
      return ListView(
        padding: EdgeInsets.zero,
        children: const [MoveraLoadingLine()],
      );
    }
    final view = _view;
    if (view == null) {
      return ListView(
        padding: EdgeInsets.zero,
        children: moveraSpaced([
          MoveraNotice(_error ?? tr.fleetNotInOne),
          MoveraButtons([MoveraButton.white(label: tr.retry, onTap: _load)]),
        ]),
      );
    }
    final owner = me?.fleet?.isOwner ?? false;
    final requests = [
      for (final i in view.invitations)
        if (i.isPending && i.isDriverRequest) i,
    ];
    final invites = [
      for (final i in view.invitations)
        if (i.isPending && i.isOwnerInvite) i,
    ];
    // Row L-INVITE-RAN-OUT-DRIVER: the owner's invitations that ran out
    // (the server sends those of the last 30 days) stay as a quiet line.
    final ranOut = [
      for (final i in view.invitations)
        if (i.status == 'expired' && i.isOwnerInvite) i,
    ];
    return _list([
      if (_error != null) ErrorNotice(_error!),
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          _CompanyRow(fleet: view.fleet, owner: owner),
          if (owner)
            _CodeRow(
              fleet: view.fleet,
              onShare: () => _share(view.fleet),
              onCopy: view.fleet.code == null
                  ? null
                  : () => _copy(view.fleet.code!),
            ),
        ],
      ),
      if (owner) ...[
        if (requests.isNotEmpty) ...[
          CountedSection(
            tr.fleetRequests,
            tr.fleetInvitationCount(requests.length),
            countLabel: _waitsForMe,
          ),
          MoveraBand(
            separator: MoveraSeparator.full,
            children: [
              for (final invitation in requests)
                FleetInvitationCard(
                  invitation: invitation,
                  owner: true,
                  busy: _busyId == invitation.invitationId,
                  onAccept: () => _decide(invitation, 'accept'),
                  onDecline: () => _decide(invitation, 'decline'),
                ),
            ],
          ),
        ],
        CountedSection(
          tr.fleetInvites,
          tr.fleetInvitationCount(invites.length),
        ),
        MoveraBand(
          separator: MoveraSeparator.full,
          children: [
            if (invites.isEmpty) _quiet(tr.fleetNoInvites),
            for (final invitation in invites)
              FleetInvitationCard(
                invitation: invitation,
                owner: true,
                busy: _busyId == invitation.invitationId,
                onCancel: () => _decide(invitation, 'cancel'),
              ),
            for (final invitation in ranOut)
              KeyedSubtree(
                key: ValueKey('invitation-ran-out-${invitation.invitationId}'),
                child: _quiet(
                  tr.fleetInviteRanOut(
                    invitation.phone == null
                        ? tr.fleetADriver
                        : displayPhoneNumber(invitation.phone!),
                  ),
                ),
              ),
            MoveraRow(
              key: const ValueKey('fleet-invite-driver'),
              icon: MoveraIcon.userPlus,
              title: tr.fleetInviteDriver,
              tone: MoveraTone.blue,
              chevron: false,
              onTap: view.fleet.isApproved
                  ? () => _invite(view.fleet)
                  : () => _snack(tr.fleetNotApprovedYet),
            ),
          ],
        ),
        CountedSection(
          tr.fleetDrivers,
          tr.fleetMemberCount(view.drivers.length),
        ),
        MoveraBand(
          separator: MoveraSeparator.full,
          children: [
            if (view.drivers.isEmpty) _quiet(tr.fleetNoDrivers),
            for (final driver in view.drivers)
              _DriverRow(
                driver: driver,
                busy: _busyId == driver.driverId,
                onRemove: driver.driverId == me?.driverId
                    ? null
                    : () => _remove(driver),
              ),
          ],
        ),
      ],
      CountedSection(tr.fleetCars, tr.fleetCarCount(view.vehicles.length)),
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          // Contract v0.18.159 (fleetNeedsCar, mockup B): no car yet.
          if (view.vehicles.isEmpty && owner) _noCar(),
          // Owner item 9: no car can be picked yet; nobody goes online.
          if (!view.vehicles.any((v) => v.canBeDriven) &&
              (!owner || view.vehicles.isNotEmpty))
            _NoApprovedCar(owner: owner),
          for (final vehicle in view.vehicles)
            FleetCarRow(
              vehicle: vehicle,
              myDriverId: me?.driverId ?? '',
              activeVehicleId: me?.vehicleId,
              pickedByName: owner
                  ? view.drivers
                        .where((d) => d.driverId == vehicle.driverId)
                        .map((d) => d.fullName)
                        .firstOrNull
                  : null,
              busy: _busyId == vehicle.vehicleId,
              owner: owner,
              onPick: () => _pick(vehicle),
            ),
          if (owner)
            MoveraRow(
              key: const ValueKey('fleet-add-car'),
              icon: MoveraIcon.addCircle,
              title: tr.fleetAddCar,
              tone: MoveraTone.blue,
              chevron: false,
              onTap: _addCar,
            ),
        ],
      ),
      if (!owner)
        MoveraButtons([
          MoveraButton.white(
            key: const ValueKey('fleet-leave'),
            label: tr.fleetLeave,
            busy: _busyId == 'leave',
            onTap: () => _leave(view.fleet),
          ),
        ]),
      if (!owner && me?.accountType == 'driver') ..._startCompanyParts(),
      // v0.18.226 P1b (contract.json#sellerDetails): read-only for the
      // owner and the members (step 2G).
      _sellerDetailsBand(),
    ]);
  }

  /// A band's only words when it is empty, or a quiet line in it.
  Widget _quiet(String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 12.4),
    child: KeepWordsText(text, style: FleetWords.smallIn(context)),
  );

  /// Round 4b: a driver account without a fleet. The owners' invites
  /// first (Accept / Decline), then his own open request (Cancel), else
  /// the join form.
  Widget _awaitingFleet(DriverAccount me) {
    final incoming = [
      for (final i in _invitations)
        if (i.isPending && i.isOwnerInvite) i,
    ];
    final own = [
      for (final i in _invitations)
        if (i.isPending && i.isDriverRequest) i,
    ];
    final reading = own.isEmpty && _loading && _invitations.isEmpty;
    return _list([
      if (reading) const MoveraLoadingLine(),
      if (_error != null) ErrorNotice(_error!),
      if (incoming.isNotEmpty) ...[
        CountedSection(
          tr.fleetInvites,
          tr.fleetInvitationCount(incoming.length),
          countLabel: _waitsForMe,
        ),
        MoveraBand(
          separator: MoveraSeparator.full,
          children: [
            for (final invitation in incoming)
              FleetInvitationCard(
                invitation: invitation,
                owner: false,
                busy: _busyId == invitation.invitationId,
                onAccept: () => _decide(invitation, 'accept'),
                onDecline: () => _decide(invitation, 'decline'),
              ),
          ],
        ),
      ],
      if (own.isNotEmpty) ...[
        MoveraSection(tr.fleetYourRequest),
        MoveraBand(
          separator: MoveraSeparator.full,
          children: [
            for (final invitation in own)
              FleetInvitationCard(
                invitation: invitation,
                owner: false,
                busy: _busyId == invitation.invitationId,
                onCancel: () => _decide(invitation, 'cancel'),
              ),
          ],
        ),
      ] else if (!reading)
        JoinFleetForm(
          account: widget.account,
          onRequested: (context, invitation) {
            _snack(tr.fleetRequestSent(invitation.fleetName));
            _refreshAll();
          },
        ),
      // Job 33: not while reading, where the join form pushed it down by its
      // whole height when the read ended.
      if (!reading) ..._startCompanyParts(),
    ]);
  }
}

(String, MoveraStatus) fleetStatusOf(String status) => switch (status) {
  // v0.10.4: contract words (statusWords vehicleReviewStatus).
  'approved' => (tr.swVehicleReviewStatusApproved, MoveraStatus.good),
  'rejected' => (tr.swVehicleReviewStatusRejected, MoveraStatus.bad),
  'blocked' => (tr.fleetStatusBlocked, MoveraStatus.bad),
  _ => (tr.swVehicleReviewStatusInReview, MoveraStatus.waiting),
};

class _CompanyRow extends StatelessWidget {
  const _CompanyRow({required this.fleet, required this.owner});

  final Fleet fleet;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final (label, status) = fleetStatusOf(fleet.status);
    return FleetRow(
      key: const ValueKey('fleet-card'),
      words: FleetWords(
        above: owner ? tr.fleetYourCompany : tr.fleetYourFleet,
        title: fleet.name,
        strong: true,
        below: [owner ? tr.fleetOrgNumber(fleet.orgNumber) : fleet.ownerName],
      ),
      end: MoveraStatusText(label, status),
    );
  }
}

/// The owner's join code with Copy and Share; before approval a line says
/// Movera has not approved the fleet yet.
class _CodeRow extends StatelessWidget {
  const _CodeRow({
    required this.fleet,
    required this.onShare,
    required this.onCopy,
  });

  final Fleet fleet;
  final VoidCallback onShare;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final code = fleet.isApproved ? fleet.code : null;
    if (code == null) {
      return FleetRow(
        words: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeepWordsText(tr.fleetCode, style: FleetWords.smallIn(context)),
            MoveraStatusText(
              tr.fleetCodeWaiting,
              MoveraStatus.waiting,
              textKey: const ValueKey('fleet-code-waiting'),
            ),
          ],
        ),
      );
    }
    return FleetRow(
      words: FleetWords(
        above: tr.fleetCode,
        title: code,
        titleKey: const ValueKey('fleet-code'),
        strong: true,
        selectable: true,
      ),
      end: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RowWord(
            key: const ValueKey('fleet-copy'),
            label: tr.fleetCopy,
            onTap: onCopy,
          ),
          const SizedBox(width: 12),
          RowWord(
            key: const ValueKey('fleet-share'),
            label: tr.fleetShare,
            onTap: onShare,
          ),
        ],
      ),
      under: KeepWordsText(
        // "e-mail" stays on one line (wfle1).
        tr.fleetCodeHint.replaceAll('-', '\u2011'),
        style: FleetWords.smallIn(context),
      ),
    );
  }
}

class _NoApprovedCar extends StatelessWidget {
  const _NoApprovedCar({required this.owner});

  final bool owner;

  @override
  Widget build(BuildContext context) => FleetRow(
    key: const ValueKey('fleet-no-approved-car'),
    words: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MoveraStatusText(tr.fleetNoCarsMember, MoveraStatus.bad),
        KeepWordsText(
          owner
              ? tr.fleetNoApprovedCarOwnerHere
              : tr.remFleetNoApprovedCarMember,
          style: FleetWords.smallIn(context),
        ),
      ],
    ),
  );
}

class _DriverRow extends StatelessWidget {
  const _DriverRow({
    required this.driver,
    required this.busy,
    required this.onRemove,
  });

  final FleetDriver driver;
  final bool busy;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final online = driver.onlineStatus != 'offline';
    return FleetRow(
      key: ValueKey('fleet-driver-${driver.driverId}'),
      leading: SizedBox.square(
        dimension: 6.5,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: online
                ? MoveraTokens.of(context).success
                : AuthPalette.of(context).dotOff,
            shape: BoxShape.circle,
          ),
        ),
      ),
      words: FleetWords(
        title: driver.fullName,
        below: [
          '${online ? tr.fleetOnline : tr.fleetOffline} · '
              '${statusWord(tr, 'driverAccountStatus', driver.accountStatus) ?? tr.swDriverAccountStatusPending}',
        ],
      ),
      end: onRemove == null
          ? null
          : RowWord(
              key: ValueKey('fleet-remove-${driver.driverId}'),
              label: tr.fleetRemove,
              color: MoveraTokens.of(context).danger,
              onTap: busy ? null : onRemove,
            ),
    );
  }
}
