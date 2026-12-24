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
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/fleet_actions.dart';
import 'package:movera/presentation/driver/account/fleet_car_card.dart';
import 'package:movera/presentation/driver/account/fleet_invitations.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:movera/presentation/driver/account/start_company_screen.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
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
  Widget _sellerDetailsRow(Fleet fleet) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccountButton(
          key: const ValueKey('fleet-seller-details'),
          label: tr.sellerTitle,
          outlined: true,
          onPressed: () async {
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
    ),
  );

  Widget _startCompanyCard() => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Container(
      key: const ValueKey('fleet-start-company'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AccountStyle.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AccountStyle.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr.startCompanyTitle, style: AccountStyle.rowTitle()),
          const SizedBox(height: 4),
          KeepWordsText(tr.startCompanyIntro, style: AccountStyle.hint()),
          const SizedBox(height: 12),
          AccountButton(
            key: const ValueKey('fleet-start-company-open'),
            label: tr.startCompanyTitle,
            outlined: true,
            onPressed: _busyId == null ? _startCompany : null,
          ),
        ],
      ),
    ),
  );

  /// Contract v0.18.159 (fleetNeedsCar, owner 2026-11-24 mockup B): the
  /// empty Cars card, "No car yet", with the one Add car button.
  Widget _noCarCard() => Container(
    key: const ValueKey('fleet-no-car-card'),
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFF6F8F9),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE7EBED)),
    ),
    child: Column(
      children: [
        const Icon(
          Icons.directions_car_filled_rounded,
          size: 44,
          color: Color(0xFF7D898F),
        ),
        const SizedBox(height: 10),
        Text(
          tr.fleetNoCarYet,
          textAlign: TextAlign.center,
          style: AuthText.urbanist(size: 17, weight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          tr.fleetNoCarYetBody,
          textAlign: TextAlign.center,
          style: AccountStyle.hint(),
        ),
        const SizedBox(height: 14),
        AccountButton(
          key: const ValueKey('fleet-add-car'),
          label: tr.fleetAddCar,
          onPressed: _addCar,
        ),
      ],
    ),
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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AccountStyle.appBar(
        context,
        tr.myFleet,
        onBack: () => maybePopOwned(context),
        actions: [
          if (pending > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(child: InvitationBadge(pending)),
            ),
        ],
      ),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    final me = _me;
    if (me != null && me.awaitsFleet) {
      return _awaitingFleet(me);
    }
    if (_loading && _view == null) {
      return const Center(
        child: CircularProgressIndicator(color: AccountStyle.ink),
      );
    }
    final view = _view;
    if (view == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(_error ?? tr.fleetNotInOne, style: AccountStyle.body()),
          const SizedBox(height: 16),
          AccountButton(label: tr.retry, outlined: true, onPressed: _load),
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
    return RefreshIndicator(
      color: AccountStyle.ink,
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          if (_error != null) AccountErrorLine(_error!),
          _FleetCard(fleet: view.fleet, owner: owner),
          if (owner) ...[
            const SizedBox(height: 14),
            _CodeCard(
              fleet: view.fleet,
              onShare: () => _share(view.fleet),
              onCopy: view.fleet.code == null
                  ? null
                  : () => _copy(view.fleet.code!),
            ),
            if (requests.isNotEmpty) ...[
              const SizedBox(height: 22),
              _section(
                tr.fleetRequests,
                tr.fleetInvitationCount(requests.length),
              ),
              for (final invitation in requests) ...[
                FleetInvitationCard(
                  invitation: invitation,
                  owner: true,
                  busy: _busyId == invitation.invitationId,
                  onAccept: () => _decide(invitation, 'accept'),
                  onDecline: () => _decide(invitation, 'decline'),
                ),
                const SizedBox(height: 10),
              ],
            ],
            const SizedBox(height: 22),
            _section(tr.fleetInvites, tr.fleetInvitationCount(invites.length)),
            if (invites.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: KeepWordsText(
                  tr.fleetNoInvites,
                  style: AccountStyle.hint(),
                ),
              ),
            for (final invitation in invites) ...[
              FleetInvitationCard(
                invitation: invitation,
                owner: true,
                busy: _busyId == invitation.invitationId,
                onCancel: () => _decide(invitation, 'cancel'),
              ),
              const SizedBox(height: 10),
            ],
            for (final invitation in ranOut)
              Padding(
                key: ValueKey('invitation-ran-out-${invitation.invitationId}'),
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  tr.fleetInviteRanOut(
                    invitation.phone == null
                        ? tr.fleetADriver
                        : displayPhoneNumber(invitation.phone!),
                  ),
                  style: AccountStyle.hint(),
                ),
              ),
            AccountButton(
              key: const ValueKey('fleet-invite-driver'),
              label: tr.fleetInviteDriver,
              outlined: true,
              onPressed: view.fleet.isApproved
                  ? () => _invite(view.fleet)
                  : () => _snack(tr.fleetNotApprovedYet),
            ),
            const SizedBox(height: 22),
            _section(tr.fleetDrivers, tr.fleetMemberCount(view.drivers.length)),
            if (view.drivers.isEmpty)
              Text(tr.fleetNoDrivers, style: AccountStyle.hint())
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
          const SizedBox(height: 22),
          _section(tr.fleetCars, tr.fleetCarCount(view.vehicles.length)),
          // Contract v0.18.159 (fleetNeedsCar, mockup B): no car yet.
          if (view.vehicles.isEmpty && owner) _noCarCard(),
          // Owner item 9: no car can be picked yet; nobody goes online.
          if (!view.vehicles.any((v) => v.canBeDriven) &&
              (!owner || view.vehicles.isNotEmpty))
            Padding(
              key: const ValueKey('fleet-no-approved-car'),
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.fleetNoCarsMember,
                    style: AuthText.urbanist(
                      size: 14.5,
                      weight: FontWeight.w700,
                      color: AccountStyle.error,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    owner
                        ? tr.fleetNoApprovedCarOwnerHere
                        : tr.remFleetNoApprovedCarMember,
                    style: AccountStyle.hint(),
                  ),
                ],
              ),
            ),
          for (final vehicle in view.vehicles) ...[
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
              onPick: () => _pick(vehicle),
            ),
            const SizedBox(height: 10),
          ],
          if (owner && view.vehicles.isNotEmpty) ...[
            const SizedBox(height: 6),
            AccountButton(
              key: const ValueKey('fleet-add-car'),
              label: tr.fleetAddCar,
              onPressed: _addCar,
            ),
          ] else if (!owner) ...[
            const SizedBox(height: 18),
            AccountButton(
              key: const ValueKey('fleet-leave'),
              label: tr.fleetLeave,
              outlined: true,
              busy: _busyId == 'leave',
              onPressed: () => _leave(view.fleet),
            ),
            if (me?.accountType == 'driver') _startCompanyCard(),
          ],
          // v0.18.226 P1b (contract.json#sellerDetails): last; read-only
          // for the owner and the members (step 2G).
          _sellerDetailsRow(view.fleet),
        ],
      ),
    );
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
    return RefreshIndicator(
      color: AccountStyle.ink,
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          if (_error != null) AccountErrorLine(_error!),
          if (incoming.isNotEmpty) ...[
            _section(tr.fleetInvites, tr.fleetInvitationCount(incoming.length)),
            for (final invitation in incoming) ...[
              FleetInvitationCard(
                invitation: invitation,
                owner: false,
                busy: _busyId == invitation.invitationId,
                onAccept: () => _decide(invitation, 'accept'),
                onDecline: () => _decide(invitation, 'decline'),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 12),
          ],
          if (own.isNotEmpty) ...[
            _section(tr.fleetYourRequest, ''),
            for (final invitation in own) ...[
              FleetInvitationCard(
                invitation: invitation,
                owner: false,
                busy: _busyId == invitation.invitationId,
                onCancel: () => _decide(invitation, 'cancel'),
              ),
              const SizedBox(height: 10),
            ],
          ] else if (reading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: AccountStyle.ink),
              ),
            )
          else
            JoinFleetForm(
              account: widget.account,
              onRequested: (context, invitation) {
                _snack(tr.fleetRequestSent(invitation.fleetName));
                _refreshAll();
              },
            ),
          // Job 33: not under the spinner, where the join form pushed it
          // down by its whole height when the read ended.
          if (!reading) _startCompanyCard(),
        ],
      ),
    );
  }

  // Job 35: from text 1.6 the count goes under a title that does not fit
  // beside it.
  Widget _section(String title, String count) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: LabelBesideOrUnder(
      label: title.toUpperCase(),
      labelStyle: AccountStyle.section(),
      besideWidth: textWidth(context, count, AccountStyle.hint()),
      under: Text(count, style: AccountStyle.hint()),
      beside: Row(
        children: [
          Expanded(
            child: KeepWordsText(
              title.toUpperCase(),
              style: AccountStyle.section(),
            ),
          ),
          Text(count, style: AccountStyle.hint()),
        ],
      ),
    ),
  );
}

(String, Color) fleetStatusOf(String status) => switch (status) {
  // v0.10.4: contract words (statusWords vehicleReviewStatus).
  'approved' => (tr.swVehicleReviewStatusApproved, AccountStyle.green),
  'rejected' => (tr.swVehicleReviewStatusRejected, AccountStyle.error),
  'blocked' => (tr.fleetStatusBlocked, AccountStyle.error),
  _ => (tr.swVehicleReviewStatusInReview, AccountStyle.amber),
};

class _FleetCard extends StatelessWidget {
  const _FleetCard({required this.fleet, required this.owner});

  final Fleet fleet;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final (label, color) = fleetStatusOf(fleet.status);
    return Container(
      key: const ValueKey('fleet-card'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: AccountStyle.field,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AccountStyle.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            (owner ? tr.fleetYourCompany : tr.fleetYourFleet).toUpperCase(),
            style: AccountStyle.section(),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: KeepWordsText(
                  fleet.name,
                  style: AuthText.urbanist(size: 20, weight: FontWeight.w800),
                ),
              ),
              StatusChip(label, color: color),
            ],
          ),
          if (owner) ...[
            const SizedBox(height: 4),
            Text(
              tr.fleetOrgNumber(fleet.orgNumber),
              style: AccountStyle.hint(),
            ),
            if (fleet.address != null)
              Text(fleet.address!, style: AccountStyle.hint()),
          ] else ...[
            const SizedBox(height: 4),
            Text(fleet.ownerName, style: AccountStyle.hint()),
          ],
        ],
      ),
    );
  }
}

/// The owner's join code, large, with Share and Copy; before approval a
/// line says Movera has not approved the fleet yet.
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
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AccountStyle.ink, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr.fleetCode.toUpperCase(), style: AccountStyle.section()),
          const SizedBox(height: 8),
          if (code == null)
            KeepWordsText(
              tr.fleetCodeWaiting,
              textKey: const ValueKey('fleet-code-waiting'),
              style: AuthText.urbanist(
                size: 16,
                weight: FontWeight.w600,
                color: AccountStyle.amber,
              ),
            )
          else ...[
            SelectableText(
              code,
              key: const ValueKey('fleet-code'),
              style: AuthText.urbanist(
                size: 36,
                weight: FontWeight.w800,
                letterSpacing: 2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 6),
            Text(tr.fleetCodeHint, style: AccountStyle.hint()),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AccountButton(
                    key: const ValueKey('fleet-share'),
                    label: tr.fleetShare,
                    onPressed: onShare,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AccountButton(
                    key: const ValueKey('fleet-copy'),
                    label: tr.fleetCopy,
                    outlined: true,
                    onPressed: onCopy,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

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
    return Container(
      key: ValueKey('fleet-driver-${driver.driverId}'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AccountStyle.line)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: online ? AccountStyle.green : AccountStyle.line,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KeepWordsText(driver.fullName, style: AccountStyle.rowTitle()),
                KeepWordsText(
                  '${online ? tr.fleetOnline : tr.fleetOffline} · '
                  '${statusWord(tr, 'driverAccountStatus', driver.accountStatus) ?? tr.swDriverAccountStatusPending}',
                  style: AccountStyle.hint(),
                ),
              ],
            ),
          ),
          if (onRemove != null)
            TextButton(
              key: ValueKey('fleet-remove-${driver.driverId}'),
              onPressed: busy ? null : onRemove,
              style: TextButton.styleFrom(foregroundColor: AccountStyle.error),
              child: Text(
                tr.fleetRemove,
                style: AuthText.urbanist(
                  size: 13.5,
                  weight: FontWeight.w700,
                  color: AccountStyle.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
