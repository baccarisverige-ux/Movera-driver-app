import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/auth/phone_country.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/my_fleet_parts.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/fleet_actions.dart';
import 'package:movera/presentation/driver/account/fleet_car_card.dart';
import 'package:movera/presentation/driver/account/fleet_invitations.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:movera/presentation/driver/account/start_company_screen.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/presentation/driver/account/fleet_seller_details_screen.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:share_plus/share_plus.dart';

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
    with WidgetsBindingObserver {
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
    } catch (error) {
      if (!mounted) return;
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
  Widget _sellerDetailsRow(Fleet fleet) => MoveraBand(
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

  Widget _startCompanyCard() => MoveraBand(
    key: const ValueKey('fleet-start-company'),
    children: [
      FleetInfo(
        title: tr.startCompanyTitle,
        titleStyle: FleetLook.name,
        lines: [FleetLine(tr.startCompanyIntro)],
      ),
      MoveraRow(
        key: const ValueKey('fleet-start-company-open'),
        icon: MoveraIcon.addCircle,
        title: tr.startCompanyTitle,
        tone: MoveraTone.blue,
        chevron: false,
        onTap: _busyId == null ? _startCompany : null,
      ),
    ],
  );

  /// Contract v0.18.159 (fleetNeedsCar, owner 2026-11-24 mockup B): the
  /// empty Cars card, "No car yet", with the one Add car button.
  Widget _noCarCard() => Column(
    key: const ValueKey('fleet-no-car-card'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FleetInfo(
        leading: const Padding(
          padding: EdgeInsets.only(right: 15),
          child: MoveraPageIcon(MoveraIcon.taxi),
        ),
        title: tr.fleetNoCarYet,
        titleStyle: FleetLook.name,
        lines: [FleetLine(tr.fleetNoCarYetBody)],
      ),
      _addCarRow(),
    ],
  );

  /// wfle1.png: "Add car", blue, at the end of the Cars band.
  Widget _addCarRow() => MoveraRow(
    key: const ValueKey('fleet-add-car'),
    icon: MoveraIcon.addCircle,
    title: tr.fleetAddCar,
    tone: MoveraTone.blue,
    chevron: false,
    onTap: _addCar,
  );

  Future<void> _addCar() async {
    await pushSingle(
      context,
      RightToLeftTransition(AddCarScreen(account: widget.account)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final pending = _me?.pendingFleetInvitations ?? 0;
    // Driver new design (P3, wfle1.png): the shared page; the invitations
    // badge, when there are some, takes the X's place (as today's bar).
    return MoveraPage(
      title: tr.myFleet,
      onBack: () => maybePopOwned(context),
      action: pending > 0
          ? Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: InvitationBadge(pending)),
            )
          : null,
      body: _body(),
    );
  }

  /// The page's list: bands, sections and gaps as in wfle1.png.
  Widget _list(List<Widget> children) => RefreshIndicator(
    color: MoveraPageColors.ink,
    onRefresh: _refreshAll,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        top: FleetLook.top,
        bottom: 28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: children,
    ),
  );

  static const _gap = SizedBox(height: FleetLook.bandGap);

  Widget _body() {
    final me = _me;
    if (me != null && me.awaitsFleet) {
      return _awaitingFleet(me);
    }
    if (_loading && _view == null) {
      return const Column(children: [MoveraLoadingLine()]);
    }
    final view = _view;
    if (view == null) {
      return ListView(
        padding: const EdgeInsets.only(top: FleetLook.top),
        children: [
          MoveraNotice(_error ?? tr.fleetNotInOne),
          const SizedBox(height: 16),
          MoveraButtons([MoveraButton.white(label: tr.retry, onTap: _load)]),
        ],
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
      if (_error != null) ...[
        MoveraNotice(_error!),
        const SizedBox(height: 14),
      ],
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          _FleetCard(fleet: view.fleet, owner: owner),
          if (owner)
            _CodeCard(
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
          FleetSection(
            tr.fleetRequests,
            tr.fleetInvitationCount(requests.length),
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
        FleetSection(tr.fleetInvites, tr.fleetInvitationCount(invites.length)),
        MoveraBand(
          separator: MoveraSeparator.full,
          children: [
            if (invites.isEmpty)
              FleetInfo(title: tr.fleetNoInvites, titleStyle: FleetLook.line),
            for (final invitation in invites)
              FleetInvitationCard(
                invitation: invitation,
                owner: true,
                busy: _busyId == invitation.invitationId,
                onCancel: () => _decide(invitation, 'cancel'),
              ),
            for (final invitation in ranOut)
              FleetInfo(
                key: ValueKey('invitation-ran-out-${invitation.invitationId}'),
                title: tr.fleetInviteRanOut(
                  invitation.phone == null
                      ? tr.fleetADriver
                      : displayPhoneNumber(invitation.phone!),
                ),
                titleStyle: FleetLook.line,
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
        FleetSection(tr.fleetDrivers, tr.fleetMemberCount(view.drivers.length)),
        MoveraBand(
          separator: MoveraSeparator.full,
          children: [
            if (view.drivers.isEmpty)
              FleetInfo(title: tr.fleetNoDrivers, titleStyle: FleetLook.line)
            else
              for (final driver in view.drivers)
                _DriverRow(
                  driver: driver,
                  isMe: driver.driverId == me?.driverId,
                  busy: _busyId == driver.driverId,
                  onRemove: driver.driverId == me?.driverId
                      ? null
                      : () => _remove(driver),
                ),
          ],
        ),
      ],
      FleetSection(tr.fleetCars, tr.fleetCarCount(view.vehicles.length)),
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          // Contract v0.18.159 (fleetNeedsCar, mockup B): no car yet.
          if (view.vehicles.isEmpty && owner) _noCarCard(),
          // Owner item 9: no car can be picked yet; nobody goes online.
          if (!view.vehicles.any((v) => v.canBeDriven) &&
              (!owner || view.vehicles.isNotEmpty))
            FleetInfo(
              key: const ValueKey('fleet-no-approved-car'),
              title: tr.fleetNoCarsMember,
              titleStyle: FleetLook.name.copyWith(color: MoveraPageColors.red),
              lines: [
                FleetLine(
                  owner
                      ? tr.fleetNoApprovedCarOwnerHere
                      : tr.remFleetNoApprovedCarMember,
                ),
              ],
            ),
          for (final vehicle in view.vehicles)
            FleetCarCard(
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
              inBand: true,
              onPick: () => _pick(vehicle),
            ),
          if (owner && view.vehicles.isNotEmpty) _addCarRow(),
        ],
      ),
      _gap,
      if (!owner) ...[
        MoveraButtons([
          MoveraButton.white(
            key: const ValueKey('fleet-leave'),
            label: tr.fleetLeave,
            busy: _busyId == 'leave',
            onTap: () => _leave(view.fleet),
          ),
        ]),
        _gap,
        if (me?.accountType == 'driver') ...[_startCompanyCard(), _gap],
      ],
      // v0.18.226 P1b (contract.json#sellerDetails): last; read-only
      // for the owner and the members (step 2G).
      _sellerDetailsRow(view.fleet),
    ]);
  }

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
      if (_error != null) ...[
        MoveraNotice(_error!),
        const SizedBox(height: 14),
      ],
      if (incoming.isNotEmpty) ...[
        FleetSection(tr.fleetInvites, tr.fleetInvitationCount(incoming.length)),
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
        _gap,
      ],
      if (own.isNotEmpty) ...[
        FleetSection(tr.fleetYourRequest, ''),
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
        _gap,
      ] else if (reading)
        const MoveraLoadingLine()
      else ...[
        JoinFleetForm(
          account: widget.account,
          onRequested: (context, invitation) {
            _snack(tr.fleetRequestSent(invitation.fleetName));
            _refreshAll();
          },
        ),
        _gap,
      ],
      // Job 33: not under the spinner, where the join form pushed it
      // down by its whole height when the read ended.
      if (!reading) _startCompanyCard(),
    ]);
  }
}

(String, Color) fleetStatusOf(String status) => switch (status) {
  // v0.10.4: contract words (statusWords vehicleReviewStatus).
  'approved' => (tr.swVehicleReviewStatusApproved, MoveraPageColors.green),
  'rejected' => (tr.swVehicleReviewStatusRejected, MoveraPageColors.red),
  'blocked' => (tr.fleetStatusBlocked, MoveraPageColors.red),
  _ => (tr.swVehicleReviewStatusInReview, MoveraPageColors.amber),
};

/// wfle1.png: "Your company", the name, the org. no. (the owner) or the
/// owner's name (a member), the status right.
class _FleetCard extends StatelessWidget {
  const _FleetCard({required this.fleet, required this.owner});

  final Fleet fleet;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final (label, color) = fleetStatusOf(fleet.status);
    return FleetInfo(
      key: const ValueKey('fleet-card'),
      label: owner ? tr.fleetYourCompany : tr.fleetYourFleet,
      title: fleet.name,
      lines: [
        if (owner) ...[
          FleetLine(tr.fleetOrgNumber(fleet.orgNumber)),
          if (fleet.address != null) FleetLine(fleet.address!),
        ] else
          FleetLine(fleet.ownerName),
      ],
      trailing: KeepWordsText(label, style: FleetLook.action(color)),
    );
  }
}

/// The owner's join code with Copy and Share, and the hint under it;
/// before approval a line says Movera has not approved the fleet yet.
class _CodeCard extends StatelessWidget {
  const _CodeCard({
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
      return FleetInfo(
        label: tr.fleetCode,
        title: tr.fleetCodeWaiting,
        titleWidget: KeepWordsText(
          tr.fleetCodeWaiting,
          textKey: const ValueKey('fleet-code-waiting'),
          style: FleetLook.name.copyWith(color: MoveraPageColors.amber),
        ),
      );
    }
    final large = isLargeText(context);
    final actions = Wrap(
      spacing: 14,
      children: [
        FleetTextAction(
          key: const ValueKey('fleet-copy'),
          label: tr.fleetCopy,
          onTap: onCopy,
        ),
        FleetTextAction(
          key: const ValueKey('fleet-share'),
          label: tr.fleetShare,
          onTap: onShare,
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FleetInfo(
          label: tr.fleetCode,
          title: code,
          titleWidget: SelectableText(
            code,
            key: const ValueKey('fleet-code'),
            style: FleetLook.title.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          // Job 35: from text 1.6 Copy and Share go under the code.
          lines: [if (large) actions],
          trailing: large ? null : actions,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(15.64, 0, 15.64, 12.38),
          child: FleetLine(tr.fleetCodeHint),
        ),
      ],
    );
  }
}

/// wfle1.png: the dot, the name, "Offline · Active", Remove right.
class _DriverRow extends StatelessWidget {
  const _DriverRow({
    required this.driver,
    required this.isMe,
    required this.busy,
    required this.onRemove,
  });

  final FleetDriver driver;
  final bool isMe;
  final bool busy;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final online = driver.onlineStatus != 'offline';
    return FleetInfo(
      key: ValueKey('fleet-driver-${driver.driverId}'),
      leading: FleetDot(online: online),
      title: driver.fullName,
      titleStyle: FleetLook.name,
      lines: [
        FleetLine(
          '${online ? tr.fleetOnline : tr.fleetOffline} · '
          '${statusWord(tr, 'driverAccountStatus', driver.accountStatus) ?? tr.swDriverAccountStatusPending}',
        ),
      ],
      trailing: onRemove == null
          ? null
          : FleetTextAction(
              key: ValueKey('fleet-remove-${driver.driverId}'),
              label: tr.fleetRemove,
              color: MoveraPageColors.red,
              onTap: busy ? null : onRemove,
            ),
    );
  }
}
