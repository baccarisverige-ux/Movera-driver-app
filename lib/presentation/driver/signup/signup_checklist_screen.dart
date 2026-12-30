import 'package:flutter/material.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';
import 'package:movera/presentation/driver/signup/signup_documents_screen.dart';
import 'package:movera/presentation/driver/signup/signup_info_screen.dart';
import 'package:movera/presentation/driver/signup/signup_profile_screen.dart';
import 'package:movera/presentation/driver/signup/signup_texts.dart';
import 'package:movera/presentation/driver/signup/signup_look.dart';
import 'package:movera/widgets/movera_page.dart';

/// Contract v0.18.166 (`signupV2.checklist`): "Configurons votre compte" /
/// "Nu skapar vi ditt konto". Progress over 3 items (Vos informations,
/// Photo de profil, Vous êtes); Documents are optional and not counted.
/// "Envoyer l'inscription" sends `POST /driver/onboarding` without any
/// document; "Continuer plus tard ✕" goes Home and the list comes back on
/// the next opening until the server took the registration. No car step.
class SignupChecklistScreen extends StatefulWidget {
  const SignupChecklistScreen({super.key, required this.flow});

  final SignupFlow flow;

  @override
  State<SignupChecklistScreen> createState() => _SignupChecklistScreenState();
}

class _SignupChecklistScreenState extends State<SignupChecklistScreen> {
  SignupFlow get flow => widget.flow;
  SignupData get data => flow.data;
  bool _busy = false;
  String? _error;

  int get _done => [
    data.detailsDone,
    flow.profilePhotoDone,
    data.accountTypeDone,
  ].where((done) => done).length;

  int get _documentsSent {
    final types = {
      ...?flow.settingsHeld(data.country ?? '')?.driverDocuments,
      if (data.accountType == 'fleet')
        ...?flow.settingsHeld(data.country ?? '')?.fleetDocuments,
    };
    return (flow.profile?.documents ?? const <DocumentSummary>[])
        .where(
          (d) =>
              d.type != 'profile_photo' &&
              types.contains(d.type) &&
              d.status != 'missing' &&
              d.status != 'rejected',
        )
        .length;
  }

  @override
  void initState() {
    super.initState();
    final country = data.country;
    if (country != null) {
      later(
        flow.settingsOf(country).then((_) => mounted ? setState(() {}) : null),
      );
    }
  }

  Future<void> _open(Widget screen, String name) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: name),
        builder: (_) => screen,
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _send() async {
    if (_busy) return;
    if (_done < 3) {
      setState(() => _error = st('finishFirst'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final hasAddress = data.street.trim().isNotEmpty;
    final request = DriverDetailsRequest(
      firstName: data.firstName,
      lastName: data.lastName,
      dateOfBirth: data.dateOfBirth,
      email: data.email,
      country: data.country!,
      cityId: data.cityId!,
      language: data.language ?? 'en',
      accountType: data.accountType!,
      personalNumber: data.personalNumber.isEmpty ? null : data.personalNumber,
      taxiLicenseNumber: data.taxiLicenseNumber.isEmpty
          ? null
          : data.taxiLicenseNumber,
      address: hasAddress
          ? DriverAddress(
              street: data.street,
              postalCode: data.postalCode,
              city: data.city,
            )
          : null,
      company: data.accountType == 'fleet'
          ? FleetCompany(
              name: data.companyName,
              orgNumber: data.orgNumber,
              address: data.companyAddress,
            )
          : null,
    );
    try {
      final account = await flow.account.repository.submitDetails(request);
      flow.account.replace(account);
      await flow.draft.clear();
      if (!mounted) return;
      flow.onHome(context);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = signupSendError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _row({
    required String key,
    required MoveraIcon icon,
    required String title,
    String? subtitle,
    bool done = false,
    required VoidCallback onTap,
  }) {
    return MoveraRow(
      key: ValueKey('checklist-$key'),
      icon: icon,
      title: title,
      subtitle: done ? null : subtitle,
      trailing: done ? MoveraStatusText(st('added'), MoveraStatus.good) : null,
      chevron: true,
      onTap: _busy ? null : onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final country = data.country ?? 'FR';
    final sent = _documentsSent;
    // Picture 21 (wall4, approved 24 Dec): no title in the header, the
    // heading on the grey, the progress in its own band, the steps in one
    // band, the button and "Continue later" under it. The count stays the
    // three steps the server counts (contract signupV2.checklist).
    return PopScope(
      canPop: false,
      child: MoveraPage(
        key: const ValueKey('signup-checklist-screen'),
        title: '',
        backButton: false,
        closeButton: false,
        // Picture 21's own room: the progress band right under the heading,
        // a small gap before the steps (not the shared 34 pt).
        body: ListView(
          padding: EdgeInsets.only(
            top: 20,
            bottom: 28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            MoveraInset(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      st('listTitle'),
                      style: signupHeading.copyWith(
                        color: MoveraTokens.of(context).text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    st('listBody'),
                    style: MoveraPageText.notice.copyWith(
                      color: MoveraTokens.of(context).notice,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            MoveraBand(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(19, 13, 19, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              st('progress'),
                              style: MoveraPageText.style(
                                15.64,
                                weight: FontWeight.w600,
                                color: MoveraTokens.of(context).text,
                              ),
                            ),
                          ),
                          Text(
                            '$_done/3',
                            key: const ValueKey('signup-progress'),
                            style: MoveraPageText.value.copyWith(
                              color: MoveraTokens.of(context).textSecond,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: _done / 3,
                          minHeight: 4,
                          color: MoveraTokens.of(context).brand,
                          backgroundColor: MoveraTokens.of(context).track,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            MoveraBand(
              separator: MoveraSeparator.text,
              children: [
                _row(
                  key: 'details',
                  icon: MoveraIcon.user,
                  title: st('infoTitle'),
                  done: data.detailsDone,
                  onTap: () =>
                      _open(SignupInfoScreen(flow: flow), 'signup-info'),
                ),
                _row(
                  key: 'photo',
                  icon: MoveraIcon.camera,
                  title: st('profilePhoto'),
                  done: flow.profilePhotoDone,
                  onTap: () =>
                      _open(SignupProfileScreen(flow: flow), 'signup-profile'),
                ),
                _row(
                  key: 'account-type',
                  icon: MoveraIcon.buildings2,
                  title: st('youAre'),
                  subtitle: st(
                    country == 'SE' ? 'youAreHintSE' : 'youAreHintFR',
                  ),
                  done: data.accountTypeDone,
                  onTap: () => _open(
                    SignupProfileScreen(flow: flow, openAccountType: true),
                    'signup-profile',
                  ),
                ),
                _row(
                  key: 'documents',
                  icon: MoveraIcon.documentText,
                  title: st('sendDocuments'),
                  subtitle: sent > 0
                      ? st('documentsSent', [sent])
                      : st('sendDocumentsHint'),
                  onTap: () => _open(
                    SignupDocumentsScreen(flow: flow),
                    'signup-documents',
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              MoveraInset(
                child: Text(
                  _error!,
                  key: const ValueKey('signup-send-error'),
                  style: MoveraPageText.style(
                    13.7,
                    color: MoveraTokens.of(context).danger,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            MoveraButtons([
              MoveraButton(
                key: const ValueKey('signup-send'),
                label: st('sendSignup'),
                busy: _busy,
                onTap: _send,
              ),
            ]),
            MoveraTextButton(
              key: const ValueKey('signup-later'),
              label: st('later'),
              onTap: _busy
                  ? null
                  : () async {
                      await flow.draft.flush();
                      if (context.mounted) flow.onHome(context);
                    },
            ),
            SignupSupportLink(off: _busy),
          ],
        ),
      ),
    );
  }
}

/// What the driver reads when the server refuses the sign-up details.
/// Order M22: `field_required` (a field the country turned on meanwhile)
/// and `invalid_address` (a part over the server's length) say so, never
/// "check your connection".
String signupSendError(Object error) => switch (error) {
  ApiError(reason: 'field_required') => st('fieldRequired'),
  ApiError(reason: 'invalid_address') => st('badAddress'),
  _ => accountErrorMessage(error, fallback: st('saveError')),
};
