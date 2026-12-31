import 'package:flutter/material.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/onboarding/document_upload.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';
import 'package:movera/presentation/driver/signup/signup_texts.dart';
import 'package:movera/presentation/driver/signup/signup_look.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// Contract v0.18.166 (`signupV2.profilePhoto` + `accountTypeLabels`):
/// "Votre profil" / "Din profil". The round photo is the existing document
/// `profile_photo` (camera or gallery), a normal picture: NOT the virtual
/// session (info_session untouched). Before approval the driver may take
/// another one; once approved only support changes it (owner "Peut pas").
/// "Vous êtes" opens the sheet mapped to the EXISTING accountType; `fleet`
/// shows the company fields below.
class SignupProfileScreen extends StatefulWidget {
  const SignupProfileScreen({
    super.key,
    required this.flow,
    this.openAccountType = false,
  });

  final SignupFlow flow;

  /// Opened from the checklist's "Vous êtes". The two choices are on the
  /// page itself now (picture 22), so nothing more opens.
  final bool openAccountType;

  @override
  State<SignupProfileScreen> createState() => _SignupProfileScreenState();
}

class _SignupProfileScreenState extends State<SignupProfileScreen> {
  SignupFlow get flow => widget.flow;
  SignupData get data => flow.data;
  final _name = TextEditingController();
  final _org = TextEditingController();
  final _address = TextEditingController();
  PickedDocumentFile? _photo;
  bool _sending = false;
  String? _photoMessage;
  bool _photoError = false;
  final Map<String, String> _errors = {};

  bool get _typeLocked => flow.profile?.accountType != null;

  @override
  void initState() {
    super.initState();
    data.accountType ??= flow.profile?.accountType;
    _name.text = data.companyName;
    _org.text = data.orgNumber;
    _address.text = data.companyAddress;
  }

  @override
  void dispose() {
    _name.dispose();
    _org.dispose();
    _address.dispose();
    later(flow.draft.flush());
    super.dispose();
  }

  /// "You are": the row tapped on the page (picture 22); was the sheet
  /// showAccountTypeSheet, which stays in signup_common.dart unused.
  void _setType(String kind) {
    setState(() => data.accountType = kind);
    flow.save();
  }

  Future<void> _photoSheet() async {
    if (flow.profilePhotoLocked || _sending) return;
    final choice = await showSignupList<String>(
      context,
      title: st('profilePhoto'),
      rows: [('camera', st('takePhoto')), ('gallery', st('choosePhoto'))],
      selected: null,
      keyPrefix: 'photo-source',
    );
    if (choice == null) return;
    PickedDocumentFile? picked;
    try {
      picked = choice == 'camera'
          ? await flow.picker.takePhoto()
          : await flow.picker.choosePhoto();
    } catch (error) {
      if (mounted) {
        setState(() {
          _photoError = true;
          _photoMessage = isCameraBlocked(error)
              ? st('cameraBlocked')
              : st('sendFailed');
        });
      }
      return;
    }
    if (picked == null || !mounted) return;
    await _upload(picked);
  }

  /// "Envoyé ✓" only after the server answered with the Document.
  Future<void> _upload(PickedDocumentFile file) async {
    setState(() {
      _photo = file;
      _sending = true;
      _photoError = false;
      _photoMessage = st('photoSending');
    });
    final key = ApiClient.randomKey();
    try {
      await flow.account.repository.uploadDocument(
        type: 'profile_photo',
        bytes: file.bytes,
        fileName: file.fileName,
        mediaType: file.mediaType,
        idempotencyKey: key,
      );
      await flow.account.refresh();
      if (!mounted) return;
      setState(() => _photoMessage = st('photoSent'));
    } catch (error) {
      if (!mounted) return;
      final locked =
          error is ApiError && error.reason == 'profile_photo_locked';
      if (locked) await flow.account.refresh().catchError((_) => flow.profile!);
      setState(() {
        _photoError = true;
        _photoMessage = locked ? st('photoLocked') : st('sendFailed');
        if (!locked) _photo = null;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _keepCompany() {
    data
      ..companyName = _name.text
      ..orgNumber = _org.text
      ..companyAddress = _address.text;
    flow.save();
  }

  void _done() {
    _errors.clear();
    if (data.accountType == 'fleet') {
      _keepCompany();
      final need = st('required');
      if (_name.text.trim().isEmpty) _errors['companyName'] = need;
      if (_org.text.trim().isEmpty) _errors['orgNumber'] = need;
      if (_address.text.trim().isEmpty) _errors['companyAddress'] = need;
    }
    if (_errors.isNotEmpty) {
      setState(() {});
      return;
    }
    Navigator.of(context).maybePop();
  }

  Widget _circle() {
    final locked = flow.profilePhotoLocked;
    final has = _photo != null || flow.profilePhotoDone;
    final image = _photo != null && _photo!.mediaType.startsWith('image/')
        ? MemoryImage(_photo!.bytes)
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
      child: Column(
        children: [
          Semantics(
            button: !locked,
            label: locked
                ? st('photoLocked')
                : has
                ? st('retakePhoto')
                : st('tapPhoto'),
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey('profile-photo-circle'),
              onTap: locked ? null : _photoSheet,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 48.5,
                    backgroundColor: AuthPalette.of(context).tile,
                    backgroundImage: image,
                    child: image == null
                        ? MoveraPageIcon(
                            has ? MoveraIcon.checkCircle : MoveraIcon.camera,
                            size: 36,
                          )
                        : null,
                  ),
                  if (locked)
                    Positioned(
                      right: -2,
                      bottom: 2,
                      child: CircleAvatar(
                        radius: 13,
                        backgroundColor: MoveraTokens.of(context).icon,
                        child: MoveraPageIcon(
                          MoveraIcon.lockKeyhole,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          KeepWordsText(
            locked
                ? st('photoLocked')
                : has
                ? st('retakePhoto')
                : st('tapPhoto'),
            textKey: const ValueKey('profile-photo-hint'),
            textAlign: TextAlign.center,
            style: MoveraPageText.style(
              15.64,
              weight: FontWeight.w600,
              color: MoveraTokens.of(context).text,
            ),
          ),
          const SizedBox(height: 2),
          KeepWordsText(
            st('profileBody'),
            textAlign: TextAlign.center,
            style: MoveraPageText.second.copyWith(
              color: MoveraTokens.of(context).textSecond,
            ),
          ),
          if (_photoMessage != null && !locked)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: MoveraStatusText(
                _photoMessage!,
                _photoError ? MoveraStatus.bad : MoveraStatus.good,
                textKey: const ValueKey('profile-photo-status'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _companyField(String key, TextEditingController c, String label) =>
      MoveraField(
        key: ValueKey('signup-$key'),
        label: label,
        controller: c,
        readOnly: _typeLocked,
        errorText: _errors[key],
        onChanged: (_) => _keepCompany(),
      );

  @override
  Widget build(BuildContext context) {
    final country = data.country ?? 'FR';
    final se = country == 'SE';
    final type = data.accountType;
    // Picture 22 (wall4, approved 24 Dec): the photo in a white band, "You
    // are" as two rows to choose right on the page (they were in a sheet),
    // the company fields under it for a company, Done.
    return MoveraPage(
      key: const ValueKey('signup-profile-screen'),
      title: st('profileTitle'),
      closeButton: false,
      onBack: () => Navigator.of(context).maybePop(),
      children: [
        MoveraBand(children: [_circle()]),
        MoveraSection(st('youAre')),
        KeyedSubtree(
          key: const ValueKey('signup-account-type'),
          child: MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              for (final kind in const ['fleet', 'driver'])
                MoveraCheckRow(
                  key: ValueKey('account-type-$kind'),
                  title: accountTypeLabel(kind, country),
                  subtitle: st('$kind${se ? 'SE' : 'FR'}Hint'),
                  selected: type == kind,
                  onTap: _typeLocked ? null : () => _setType(kind),
                ),
            ],
          ),
        ),
        if (_typeLocked) MoveraNotice(st('typeLocked')),
        if (type == 'fleet') ...[
          MoveraSection(st('company')),
          MoveraBand(
            separator: MoveraSeparator.full,
            children: [
              _companyField('companyName', _name, st('companyName')),
              _companyField(
                'orgNumber',
                _org,
                st(se ? 'orgNumberSE' : 'orgNumberFR'),
              ),
              _companyField('companyAddress', _address, st('companyAddress')),
            ],
          ),
        ],
        MoveraButtons([
          MoveraButton(
            key: const ValueKey('signup-profile-done'),
            label: st('done'),
            busy: _sending,
            onTap: _done,
          ),
        ]),
        SignupSupportLink(off: _sending),
      ],
    );
  }
}
