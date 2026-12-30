import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/widgets/movera_page.dart';

/// Contract v0.18.134 (`contract.json#accountDeletion.driver`; owner button
/// 2026-11-20 "Accept, keep debt (Rec.)", Rules
/// decisions/session-2026-11-06.md): Profile > Delete my account. What
/// closes at once and what is kept, then a confirm step, then
/// `POST /driver/account/deletion`. On 202 [onDeleted] signs out and wipes
/// the phone; 409 `deletion_open_trip` says to finish or cancel the ride.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({
    super.key,
    required this.account,
    required this.onDeleted,
  });

  final DriverAccountSession account;
  final Future<void> Function(BuildContext context) onDeleted;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _start() async {
    if (_busy) return;
    final yes = await askInSheet(
      context,
      title: ptr.acctDeleteConfirmQ,
      body: ptr.acctDeleteConfirmBody,
      yes: ptr.acctDeleteConfirm,
      no: tr.stay,
      red: true,
      yesKey: const ValueKey('delete-account-confirm'),
      noKey: const ValueKey('delete-account-cancel'),
    );
    if (!yes || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.account.repository.requestAccountDeletion();
      // v0.18.199 (Fable round 2; contract biometricSignIn.smsAskedWhen "the
      // account is being deleted"): the Face ID token goes before the sign-out,
      // which would otherwise keep it (keepAfterSignOut).
      await BiometricSignIn.instance?.forget();
      if (!mounted) return;
      await widget.onDeleted(context);
    } on ApiError catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error.reason == 'deletion_open_trip'
            ? ptr.acctDeleteOpenTrip
            : ptr.acctDeleteFailed,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = ptr.acctDeleteFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MoveraPage(
      title: ptr.acctDeleteTitle,
      children: [
        BandAndButton(
          band: MoveraBand(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(15.64, 13, 15.64, 13.6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KeepWordsText(
                      ptr.acctDeleteBody,
                      style: bandSentenceOf(
                        context,
                      ).copyWith(color: MoveraTokens.of(context).textSoft),
                    ),
                    const SizedBox(height: 10.8),
                    KeepWordsText(
                      ptr.acctDeleteKept,
                      style: bandSentenceOf(
                        context,
                      ).copyWith(color: MoveraTokens.of(context).label),
                    ),
                  ],
                ),
              ),
            ],
          ),
          notice: _error == null
              ? null
              : ErrorNotice(
                  _error!,
                  textKey: const ValueKey('delete-account-error'),
                ),
          button: MoveraButton.red(
            key: const ValueKey('delete-account-button'),
            label: ptr.acctDeleteConfirm,
            height: 45.6,
            onTap: _busy ? null : _start,
          ),
        ),
      ],
    );
  }
}
