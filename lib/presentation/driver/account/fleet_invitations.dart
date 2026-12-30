import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/auth/phone_country.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// Round 4b (contract v0.5.3 §14, "Joining is an invitation"): the rows
/// My fleet shows for a pending invitation, and the owner's "Invite
/// driver" sheet.

/// One pending invitation: who, what, until when; Accept / Decline when
/// it waits for this account's answer, Cancel when this account sent it.
class FleetInvitationCard extends StatelessWidget {
  const FleetInvitationCard({
    super.key,
    required this.invitation,
    required this.owner,
    required this.busy,
    this.onAccept,
    this.onDecline,
    this.onCancel,
  });

  final FleetInvitation invitation;

  /// The viewer is the fleet's owner.
  final bool owner;
  final bool busy;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final incoming = invitation.awaitsAnswerFrom(owner: owner);
    final String title;
    final String body;
    if (owner) {
      if (invitation.isDriverRequest) {
        title = invitation.driverName ?? tr.fleetADriver;
        body = tr.fleetRequestBodyOwner;
      } else {
        // Contract v0.18.5 (owner G2-D5.5 "Name after he accepts"): the
        // owner sees only the number he invited until the driver accepts,
        // never a name, even if an older server sent one.
        title = invitation.phone == null
            ? tr.fleetADriver
            : displayPhoneNumber(invitation.phone!);
        body = tr.fleetInviteWaiting;
      }
    } else {
      title = invitation.fleetName;
      body = invitation.isOwnerInvite
          ? tr.fleetInviteBodyDriver
          : tr.fleetRequestWaitsOwner;
    }
    final expires = invitation.expiresAt;
    final until = expires == null
        ? null
        : tr.fleetInviteExpires(DriverDates.dayMonth(expires.toLocal()));
    // The owner's own invitation is one line, "Waiting for answer · Valid
    // until 28 Dec" (wfle1); a whole sentence has its own line.
    final List<String> below;
    if (owner && !incoming) {
      below = [until == null ? body : '$body · $until'];
    } else {
      below = [
        if (!incoming) tr.fleetInviteWaiting,
        body,
        if (until != null) until,
      ];
    }
    return FleetRow(
      key: ValueKey('invitation-${invitation.invitationId}'),
      words: FleetWords(title: title, below: below),
      end: incoming
          ? MoveraStatusText(tr.fleetInviteNew, MoveraStatus.good)
          : RowWord(
              key: ValueKey('invitation-cancel-${invitation.invitationId}'),
              label: busy ? tr.fleetCancelling : tr.cancel,
              color: MoveraTokens.of(context).danger,
              onTap: busy ? null : onCancel,
            ),
      under: incoming
          ? _Answers(
              accept: MoveraButton(
                key: ValueKey('invitation-accept-${invitation.invitationId}'),
                label: tr.fleetAccept,
                height: 44,
                busy: busy,
                onTap: onAccept,
              ),
              decline: MoveraButton.white(
                key: ValueKey('invitation-decline-${invitation.invitationId}'),
                label: tr.fleetDecline,
                onTap: busy ? null : onDecline,
              ),
            )
          : null,
    );
  }
}

/// Accept and Decline beside each other; from text 1.6 under each other.
class _Answers extends StatelessWidget {
  const _Answers({required this.accept, required this.decline});

  final Widget accept;
  final Widget decline;

  @override
  Widget build(BuildContext context) => isLargeText(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [accept, const SizedBox(height: 9), decline],
        )
      : Row(
          children: [
            Expanded(child: accept),
            const SizedBox(width: 8.5),
            Expanded(child: decline),
          ],
        );
}

/// The count of invitations waiting for an answer, as a small red badge.
class InvitationBadge extends StatelessWidget {
  const InvitationBadge(this.count, {super.key, this.small = false});

  final int count;
  final bool small;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final size = small ? 18.0 : 22.0;
    return Semantics(
      label: tr.fleetPendingInvitations(count),
      child: Container(
        key: const ValueKey('invitation-badge'),
        constraints: BoxConstraints(minWidth: size, minHeight: size),
        padding: EdgeInsets.symmetric(horizontal: small ? 5 : 6),
        decoration: BoxDecoration(
          color: const Color(0xFFD03A2B),
          borderRadius: BorderRadius.circular(size),
        ),
        alignment: Alignment.center,
        child: Text(
          count > 99 ? '99+' : '$count',
          style: TextStyle(
            color: Colors.white,
            fontSize: small ? 11 : 12,
            fontWeight: FontWeight.w800,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// The owner invites a phone number (`POST /driver/fleet/invite`). The
/// field starts with the fleet country's dial code (+46 Sweden, +33
/// France); the number goes as E.164. The invitation, or null when
/// dismissed.
Future<FleetInvitation?> showInviteDriverSheet(
  BuildContext context, {
  required DriverAccountSession account,
  required String fleetCountry,
}) {
  return showMoveraSheet<FleetInvitation>(
    context: context,
    title: tr.fleetInviteDriver,
    builder: (_) =>
        _InviteDriverForm(account: account, fleetCountry: fleetCountry),
  );
}

class _InviteDriverForm extends StatefulWidget {
  const _InviteDriverForm({required this.account, required this.fleetCountry});

  final DriverAccountSession account;
  final String fleetCountry;

  @override
  State<_InviteDriverForm> createState() => _InviteDriverFormState();
}

class _InviteDriverFormState extends State<_InviteDriverForm> {
  late final PhoneCountry _country =
      PhoneCountries.byIso(widget.fleetCountry) ?? PhoneCountries.sweden;
  late final _phone = TextEditingController(text: '${_country.dialLabel} ');
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // The keyboard opens with the sheet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
    _phone.addListener(() {
      if (_error != null) setState(() => _error = null);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _phone.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// E.164 from what was typed: the dial code stays unless the owner
  /// typed another one; a national "07…" after it loses its zero.
  String? get _e164 {
    var text = _phone.text.replaceAll(RegExp(r'[\s\-()]'), '');
    if (text.startsWith('00')) text = '+${text.substring(2)}';
    if (!text.startsWith('+')) {
      final national = text.startsWith('0') ? text.substring(1) : text;
      text = '${_country.dialLabel}$national';
    }
    final body = text.substring(1);
    final dial = _country.dial;
    if (body.startsWith('${dial}0') && body.length > dial.length + 1) {
      text = '+$dial${body.substring(dial.length + 1)}';
    }
    return RegExp(r'^\+[1-9]\d{6,14}$').hasMatch(text) ? text : null;
  }

  Future<void> _send() async {
    final phone = _e164;
    if (_busy || phone == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final invitation = await widget.account.repository.inviteDriver(phone);
      if (!mounted) return;
      Navigator.of(context).pop(invitation);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = accountErrorMessage(error, fallback: tr.acctTryAgain),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _e164 != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MoveraInset(
          child: KeepWordsText(
            tr.fleetInviteDriverBody,
            style: MoveraPageText.notice.copyWith(
              fontSize: 14.7,
              height: 21 / 14.7,
              color: MoveraTokens.of(context).notice,
            ),
          ),
        ),
        const SizedBox(height: 11.5),
        MoveraBand(
          children: [
            MoveraField(
              key: const ValueKey('invite-phone'),
              label: tr.phoneNumber,
              controller: _phone,
              focusNode: _focus,
              enabled: !_busy,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ \-()]')),
                LengthLimitingTextInputFormatter(22),
              ],
              hintText: '${_country.dialLabel} ${phoneHintOf(_country)}',
              onSubmitted: (_) => _send(),
            ),
          ],
        ),
        // Under the field, not in it: there a long line is cut after four
        // lines.
        if (_error != null) ...[
          const SizedBox(height: 11.5),
          ErrorNotice(_error!, textKey: const ValueKey('invite-error')),
        ],
        const SizedBox(height: 11.5),
        MoveraInset(
          child: KeepWordsText(
            tr.fleetInviteDriverHint,
            style: MoveraPageText.style(
              13.7,
              color: MoveraTokens.of(context).textSecond,
              line: 18.2,
            ),
          ),
        ),
        const SizedBox(height: 14.7),
        MoveraButtons([
          MoveraButton(
            key: const ValueKey('invite-send'),
            label: tr.fleetSendInvite,
            busy: _busy,
            onTap: ready ? _send : null,
          ),
        ]),
      ],
    );
  }
}
