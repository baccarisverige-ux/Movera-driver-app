import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';

/// A driver account without a fleet asks to join one (`POST
/// /driver/fleet/join`, round 4b): the owner's code, name and e-mail must
/// all match (one message covers any mismatch, ten tries an hour), and
/// the owner then accepts or declines the request.
class JoinFleetScreen extends StatelessWidget {
  const JoinFleetScreen({super.key, required this.account, this.onRequested});

  final DriverAccountSession account;

  /// After the request went out; the default pops the screen.
  final void Function(BuildContext context, FleetInvitation invitation)?
  onRequested;

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: tr.myFleet,
      body: FormPageBody(
        children: [
          JoinFleetForm(
            account: account,
            onRequested: onRequested ?? (context, _) => maybePopOwned(context),
          ),
        ],
      ),
    );
  }
}

/// The join form itself; My fleet shows it in place for a driver without
/// a fleet and no open request.
class JoinFleetForm extends StatefulWidget {
  const JoinFleetForm({
    super.key,
    required this.account,
    required this.onRequested,
  });

  final DriverAccountSession account;
  final void Function(BuildContext context, FleetInvitation invitation)
  onRequested;

  @override
  State<JoinFleetForm> createState() => _JoinFleetFormState();
}

class _JoinFleetFormState extends State<JoinFleetForm> {
  final _code = TextEditingController();
  final _owner = TextEditingController();
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  void initState() {
    super.initState();
    for (final c in [_code, _owner, _email]) {
      c.addListener(() {
        if (_error != null) setState(() => _error = null);
      });
    }
  }

  @override
  void dispose() {
    _code.dispose();
    _owner.dispose();
    _email.dispose();
    super.dispose();
  }

  bool get _complete =>
      _code.text.trim().length >= 5 &&
      _owner.text.trim().isNotEmpty &&
      _emailPattern.hasMatch(_email.text.trim());

  Future<void> _join() async {
    if (_busy || !_complete) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final invitation = await widget.account.repository.joinFleet(
        _code.text,
        _owner.text,
        _email.text,
      );
      if (!mounted) return;
      widget.onRequested(context, invitation);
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MoveraInset(
        child: Semantics(
          header: true,
          child: KeepWordsText(
            tr.fleetJoinTitle,
            style: MoveraPageText.style(
              19.55,
              weight: FontWeight.w600,
              line: 26,
            ),
          ),
        ),
      ),
      const SizedBox(height: 4),
      MoveraInset(
        child: KeepWordsText(
          tr.fleetJoinBody,
          style: MoveraPageText.notice.copyWith(
            fontSize: 14.34,
            height: 20.2 / 14.34,
          ),
        ),
      ),
      const SizedBox(height: 14.3),
      MoveraBand(
        separator: MoveraSeparator.full,
        children: [
          MoveraField(
            key: const ValueKey('join-code'),
            label: tr.acctFleetCode,
            controller: _code,
            enabled: !_busy,
            hintText: 'MV-',
            textCapitalization: TextCapitalization.characters,
          ),
          MoveraField(
            key: const ValueKey('join-owner'),
            label: tr.acctOwnerName,
            controller: _owner,
            enabled: !_busy,
            textCapitalization: TextCapitalization.words,
          ),
          MoveraField(
            key: const ValueKey('join-email'),
            label: tr.acctOwnerEmail,
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
          ),
        ],
      ),
      if (_error != null) ...[
        const SizedBox(height: 9.5),
        ErrorNotice(_error!),
      ],
      const SizedBox(height: 18.2),
      MoveraButtons([
        KeepAboveKeyboard(
          child: ListenableBuilder(
            listenable: Listenable.merge([_code, _owner, _email]),
            builder: (context, _) => MoveraButton(
              key: const ValueKey('join-submit'),
              label: tr.fleetAskToJoin,
              busy: _busy,
              onTap: _complete ? _join : null,
            ),
          ),
        ),
      ]),
      const SizedBox(height: 9.8),
      MoveraNotice(tr.fleetAskToJoinHint, center: true),
    ],
  );
}
