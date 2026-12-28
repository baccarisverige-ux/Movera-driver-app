import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/account/org_number.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/presentation/driver/account/fleet_actions.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';

/// Owner decision of 2026-10-29, driver group 2 item 7: "Start my own
/// company" from My fleet (`POST /driver/fleet/start-company`). The
/// account becomes a fleet (company) account and waits for Movera like a
/// new fleet; the documents it has stay (nothing is uploaded again), only
/// the company's and the cars' documents are new. Pops with the account.
class StartCompanyScreen extends StatefulWidget {
  const StartCompanyScreen({super.key, required this.account});

  final DriverAccountSession account;

  @override
  State<StartCompanyScreen> createState() => _StartCompanyScreenState();
}

class _StartCompanyScreenState extends State<StartCompanyScreen> {
  final _name = TextEditingController();
  final _orgNumber = TextEditingController();
  final _address = TextEditingController();
  bool _busy = false;
  String? _error;

  String get _country => widget.account.account?.country ?? 'SE';

  @override
  void dispose() {
    for (final c in [_name, _orgNumber, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _complete =>
      _name.text.trim().isNotEmpty &&
      OrgNumber.isValid(_orgNumber.text, _country) &&
      _address.text.trim().isNotEmpty;

  Future<void> _send() async {
    if (_busy || !_complete) return;
    final yes = await confirmAccountAction(
      context,
      question: tr.startCompanyConfirmQ,
      yes: tr.startCompanySend,
    );
    if (!yes || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = widget.account;
    final company = FleetCompany(
      name: _name.text,
      orgNumber: _orgNumber.text,
      address: _address.text,
    );
    try {
      var version = session.account?.version ?? 1;
      DriverAccount? result;
      for (var attempt = 0; attempt < 2 && result == null; attempt++) {
        try {
          result = await session.repository.startCompany(company, version);
        } catch (error) {
          final stale =
              accountErrorMessage(error, fallback: '') == tr.acctChangedReload;
          if (!stale || attempt > 0) rethrow;
          version = (await session.refresh()).version;
        }
      }
      if (!mounted || result == null) return;
      session.replace(result);
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(tr.startCompanySent)));
      popOwned<DriverAccount>(context, result);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = accountErrorMessage(
          error,
          fallback: tr.startCompanyFailed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fleet = widget.account.account?.fleet;
    final orgError =
        _orgNumber.text.trim().isNotEmpty &&
            !OrgNumber.isValid(_orgNumber.text, _country)
        ? (_country == 'FR' ? tr.acctOrgNumberFrRule : tr.acctOrgNumberSeRule)
        : null;
    return MoveraPage(
      title: tr.startCompanyTitle,
      // Nothing leaves the page while it is sent.
      backButton: !_busy,
      closeButton: !_busy,
      body: ListenableBuilder(
        listenable: Listenable.merge([_name, _orgNumber, _address]),
        builder: (context, _) => FormPageBody(
          key: const ValueKey('start-company'),
          children: [
            MoveraNotice(tr.startCompanyIntro),
            MoveraBand(
              separator: MoveraSeparator.full,
              children: [
                MoveraField(
                  key: const ValueKey('start-company-name'),
                  label: tr.acctCompanyName,
                  controller: _name,
                  enabled: !_busy,
                  textCapitalization: TextCapitalization.words,
                ),
                MoveraField(
                  key: const ValueKey('start-company-org'),
                  label: _country == 'FR'
                      ? tr.acctOrgNumberFr
                      : tr.acctOrgNumberSe,
                  controller: _orgNumber,
                  enabled: !_busy,
                  hintText: OrgNumber.hintFor(_country),
                  errorText: orgError,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9 \-]')),
                    LengthLimitingTextInputFormatter(
                      OrgNumber.maxLengthFor(_country),
                    ),
                  ],
                ),
                MoveraField(
                  key: const ValueKey('start-company-address'),
                  label: tr.acctCompanyAddress,
                  controller: _address,
                  enabled: !_busy,
                  hintText: tr.acctCompanyAddressHint,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ],
            ),
            if (fleet != null)
              MoveraNotice(tr.startCompanyLeavesFleet(fleet.name)),
            if (_error != null) ErrorNotice(_error!),
            MoveraButtons([
              KeepAboveKeyboard(
                child: MoveraButton(
                  key: const ValueKey('start-company-send'),
                  label: tr.startCompanySend,
                  busy: _busy,
                  onTap: _complete ? _send : null,
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
