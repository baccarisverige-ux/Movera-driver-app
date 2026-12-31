import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/driver_onboarding_rules.dart';
import 'package:movera/core/onboarding/document_upload.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/documents/document_scanner.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';
import 'package:movera/presentation/driver/signup/signup_texts.dart';
import 'package:movera/presentation/driver/signup/solar_icons.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/button_label.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/presentation/driver/signup/signup_look.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// Contract v0.18.166 (`signupV2.documentsScreen`, mockup screen 4):
/// "Vos documents" / "Dina dokument", optional. Sections "Vous" (the
/// country's person documents) and "Votre société" (company documents,
/// only for `fleet`). Each row: name, "Recto et verso" or its hint, and
/// "Ajouter" (the add flow), or "Envoyé ✓" once the server confirmed.
class SignupDocumentsScreen extends StatefulWidget {
  const SignupDocumentsScreen({super.key, required this.flow});

  final SignupFlow flow;

  @override
  State<SignupDocumentsScreen> createState() => _SignupDocumentsScreenState();
}

/// Types never sent from this screen: the photo (profile screen), the
/// terms and the checks Movera does.
const _notHere = {'profile_photo'};

class _SignupDocumentsScreenState extends State<SignupDocumentsScreen> {
  SignupFlow get flow => widget.flow;
  OnboardingSettings? _settings;
  final Set<String> _sentNow = {};

  @override
  void initState() {
    super.initState();
    later(_load());
  }

  Future<void> _load() async {
    final settings = await flow.settingsOf(flow.data.country ?? 'FR');
    if (mounted) setState(() => _settings = settings);
  }

  bool _isFile(String type) {
    final custom = _settings?.documentTypes[type];
    if (custom != null) return custom.kind == DocumentKind.file;
    return DriverOnboardingRules.kindOf(type) == DocumentKind.file;
  }

  String _name(String type) {
    final custom = _settings?.documentTypes[type]?.name?.inLanguage(
      DriverAppTexts.language,
    );
    return custom ??
        DriverOnboardingRules.documentName(
          type,
          DriverAppTexts.language,
          country: flow.data.country,
        );
  }

  String? _status(String type) {
    if (_sentNow.contains(type)) return 'in_review';
    for (final d in flow.profile?.documents ?? const <DocumentSummary>[]) {
      if (d.type == type) return d.status;
    }
    return null;
  }

  Future<void> _add(String type) async {
    final sent = await startDocumentAdd(
      context,
      flow: flow,
      type: type,
      name: _name(type),
      twoSided: _settings?.twoSidedTypes.contains(type) ?? false,
    );
    if (sent == true && mounted) {
      setState(() => _sentNow.add(type));
      later(flow.account.refresh().then((_) {}, onError: (_) {}));
    }
  }

  Widget _row(String type) {
    final status = _status(type);
    final twoSided = _settings?.twoSidedTypes.contains(type) ?? false;
    final help = _settings?.documentTypes[type]?.help?.inLanguage(
      DriverAppTexts.language,
    );
    final sent = status != null && status != 'missing' && status != 'rejected';
    // Picture 23: the card icon for a front-and-back document, the page
    // icon for one page; Sent in green, Add in blue. A sent document has no
    // action (as today), so no chevron.
    return MoveraRow(
      key: ValueKey('doc-row-$type'),
      icon: twoSided ? MoveraIcon.card : MoveraIcon.documentText,
      title: _name(type),
      subtitleWidget: status == 'rejected'
          ? MoveraStatusText(st('rejected'), MoveraStatus.bad)
          : KeepWordsText(
              twoSided ? st('twoSides') : (help ?? st('onePage')),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: MoveraPageText.second.copyWith(
                color: MoveraTokens.of(context).textSecond,
              ),
            ),
      trailing: sent
          ? MoveraStatusText(
              status == 'approved' ? st('approved') : st('sent'),
              MoveraStatus.good,
            )
          : KeepWordsText(
              st('add'),
              key: ValueKey('doc-add-$type'),
              style: MoveraPageText.style(
                14.3,
                weight: FontWeight.w500,
                color: MoveraTokens.of(context).brandText,
              ),
            ),
      chevron: !sent,
      onTap: sent ? null : () => _add(type),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    final country = flow.data.country ?? 'FR';
    final mine = [
      for (final t in settings?.driverDocuments ?? const <String>[])
        if (!_notHere.contains(t) && _isFile(t)) t,
    ];
    final company = flow.data.accountType == 'fleet'
        ? [
            for (final t in settings?.fleetDocuments ?? const <String>[])
              if (!_notHere.contains(t) && _isFile(t)) t,
          ]
        : const <String>[];
    // Picture 23 (wall5, approved 24 Dec): the grey line, You and With own
    // company as sections over their bands, Done.
    return MoveraPage(
      key: const ValueKey('signup-documents-screen'),
      title: st('docsTitle'),
      closeButton: false,
      onBack: () => Navigator.of(context).maybePop(),
      children: [
        if (settings == null) const MoveraLoadingLine(),
        MoveraNotice(st('docsBody')),
        if (settings != null && mine.isEmpty && company.isEmpty)
          MoveraNotice(st('noDocuments'))
        else ...[
          if (mine.isNotEmpty) ...[
            MoveraSection(st('docsYou')),
            MoveraBand(
              separator: MoveraSeparator.text,
              children: [for (final t in mine) _row(t)],
            ),
          ],
          if (company.isNotEmpty) ...[
            MoveraSection(st(country == 'SE' ? 'withCompany' : 'withKbis')),
            MoveraBand(
              separator: MoveraSeparator.text,
              children: [for (final t in company) _row(t)],
            ),
          ],
        ],
        MoveraButtons([
          MoveraButton(
            key: const ValueKey('signup-documents-done'),
            label: st('done'),
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ]),
        const SignupSupportLink(),
      ],
    );
  }
}

/// The Ajouter flow (mockup PROPOSAL-upload-scan): the sheet "Scanner"
/// (when available) or "Choisir une photo ou un fichier", then for a recto
/// verso type Recto (1/2), Verso (2/2), Vérifier, Envoyer; for a one-page
/// type one photo, Vérifier, Envoyer. True once the server answered 201.
Future<bool?> startDocumentAdd(
  BuildContext context, {
  required SignupFlow flow,
  required String type,
  required String name,
  required bool twoSided,
}) async {
  final mode = await showMoveraSheet<String>(
    context: context,
    title: name,
    builder: (context) =>
        _AddSheet(twoSided: twoSided, scanner: flow.scanner.available),
  );
  if (mode == null || !context.mounted) return null;
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(
      settings: const RouteSettings(name: 'signup-document-add'),
      builder: (_) => DocumentAddScreen(
        flow: flow,
        type: type,
        name: name,
        twoSided: twoSided,
        mode: mode,
      ),
    ),
  );
}

/// Picture 24 (wall5): under the sheet's title (the document's name) its
/// photos, then Scanner (Recommended) when the phone has one and Choose a
/// photo or a file.
class _AddSheet extends StatelessWidget {
  const _AddSheet({required this.twoSided, required this.scanner});

  final bool twoSided;
  final bool scanner;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(15.64, 0, 15.64, 12),
          child: KeepWordsText(
            st(twoSided ? 'twoSidesPhotos' : 'onePagePhotos'),
            style: MoveraPageText.style(
              14.3,
              color: MoveraTokens.of(context).textSecond,
            ),
          ),
        ),
        MoveraBand(
          separator: MoveraSeparator.text,
          bottomLine: false,
          children: [
            if (scanner)
              MoveraRow(
                key: const ValueKey('add-option-scan'),
                icon: MoveraIcon.scanner,
                title: st('scanner'),
                subtitle: twoSided
                    ? st('scannerHint')
                    : '${st('scannerHint')} · 1 photo',
                trailing: KeepWordsText(
                  st('recommended'),
                  style: MoveraPageText.style(
                    14.3,
                    weight: FontWeight.w500,
                    color: MoveraTokens.of(context).brandText,
                  ),
                ),
                onTap: () => Navigator.of(context).pop('scan'),
              ),
            MoveraRow(
              key: const ValueKey('add-option-pick'),
              icon: MoveraIcon.gallery,
              title: st('pickFile'),
              subtitle: st('pickFileHint'),
              onTap: () => Navigator.of(context).pop('pick'),
            ),
          ],
        ),
      ],
    );
  }
}

/// The steps of one document: Recto (1/2) and Verso (2/2) for a recto
/// verso type, one page otherwise, then Vérifier and Envoyer.
class DocumentAddScreen extends StatefulWidget {
  const DocumentAddScreen({
    super.key,
    required this.flow,
    required this.type,
    required this.name,
    required this.twoSided,
    required this.mode,
  });

  final SignupFlow flow;
  final String type;
  final String name;
  final bool twoSided;

  /// `scan` (the system scanner) or `pick` (gallery / files).
  final String mode;

  @override
  State<DocumentAddScreen> createState() => _DocumentAddScreenState();
}

class _DocumentAddScreenState extends State<DocumentAddScreen> {
  PickedDocumentFile? _front;
  PickedDocumentFile? _back;
  bool _sending = false;
  bool _sent = false;
  String? _error;
  String? _uploadKey;

  bool get _isPdf => _front?.mediaType == 'application/pdf';

  /// Recto then verso; a PDF chosen as the recto is the whole document.
  bool get _verify =>
      _front != null && (!widget.twoSided || _isPdf || _back != null);
  bool get _backStep =>
      widget.twoSided && _front != null && !_isPdf && _back == null;

  Future<void> _take({String? source}) async {
    setState(() => _error = null);
    PickedDocumentFile? picked;
    try {
      if (widget.mode == 'scan') {
        picked = await widget.flow.scanner.scanOnePage();
      } else if (source == 'files') {
        picked = await widget.flow.picker.chooseFile();
      } else {
        picked = await widget.flow.picker.choosePhoto();
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = isCameraBlocked(error)
              ? st('cameraBlocked')
              : st('sendFailed'),
        );
      }
      return;
    }
    if (picked == null || !mounted) return;
    setState(() {
      _uploadKey = null;
      if (_front == null) {
        _front = picked;
      } else {
        _back = picked;
      }
    });
  }

  void _retake() => setState(() {
    _front = null;
    _back = null;
    _error = null;
    _uploadKey = null;
  });

  /// "Envoyé ✓" only after the server answered 201 with the Document.
  Future<void> _send() async {
    if (_sending || _front == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      var file = _front!;
      if (widget.twoSided && !_isPdf && _back != null) {
        file = await widget.flow.joiner(_front!, _back!);
      }
      _uploadKey ??= ApiClient.randomKey();
      await widget.flow.account.repository.uploadDocument(
        type: widget.type,
        bytes: file.bytes,
        fileName: file.fileName,
        mediaType: file.mediaType,
        idempotencyKey: _uploadKey,
      );
      if (!mounted) return;
      setState(() => _sent = true);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.of(context).pop(true);
    } on UnsupportedSidesError {
      if (mounted) setState(() => _error = st('sidesUnreadable'));
    } catch (_) {
      if (mounted) setState(() => _error = st('sendFailed'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _preview(PickedDocumentFile file, String label) {
    final image =
        file.mediaType.startsWith('image/') && file.mediaType != 'image/heic';
    return Padding(
      padding: const EdgeInsets.fromLTRB(19, 14, 19, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KeepWordsText(
            label,
            style: MoveraPageText.style(
              15.64,
              weight: FontWeight.w600,
              color: MoveraTokens.of(context).text,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              height: 150,
              width: 247,
              decoration: BoxDecoration(
                color: AuthPalette.of(context).tile,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AuthPalette.of(context).photoLine,
                  width: 1.3,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: image
                  ? Image.memory(file.bytes, fit: BoxFit.contain)
                  : Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const MoveraPageIcon(
                            MoveraIcon.documentText,
                            size: 40,
                          ),
                          KeepWordsText(
                            st('pdfFile'),
                            style: MoveraPageText.second.copyWith(
                              color: MoveraTokens.of(context).textSecond,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _stepView() {
    final back = _backStep;
    final step = back ? 2 : 1;
    return Scaffold(
      key: ValueKey('doc-step-$step'),
      backgroundColor: const Color(0xFF111A17),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('doc-step-close'),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    icon: const SolarIcon(Solar.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text(
                      widget.twoSided
                          ? st('stepOf', [st(back ? 'back' : 'front'), step])
                          : widget.name,
                      textAlign: TextAlign.center,
                      style: AuthText.of(context).urbanist(
                        size: 16,
                        weight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              if (widget.twoSided)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      for (var i = 1; i <= 2; i++)
                        Expanded(
                          child: Container(
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: i <= step ? Colors.white : Colors.white24,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (back)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: SignupTag('✓ ${st('frontSaved')}', green: true),
                  ),
                ),
              const Spacer(),
              AspectRatio(
                aspectRatio: 1.586,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: SolarIcon(
                    widget.mode == 'scan' ? Solar.scanner : Solar.gallery,
                    color: Colors.white54,
                    size: 44,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.twoSided
                    ? st(back ? 'placeBack' : 'placeFront')
                    : widget.name,
                textAlign: TextAlign.center,
                style: AuthText.of(context).urbanist(
                  size: 16,
                  weight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              if (widget.mode == 'scan')
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    st('autoHint'),
                    textAlign: TextAlign.center,
                    style: AuthText.of(
                      context,
                    ).urbanist(size: 13, color: Colors.white70),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: AuthText.of(
                      context,
                    ).urbanist(size: 13, color: const Color(0xFFFF8A80)),
                  ),
                ),
              const Spacer(),
              if (widget.mode == 'scan')
                _whiteButton('doc-open-scanner', st('startScan'), () => _take())
              else ...[
                _whiteButton(
                  'doc-pick-gallery',
                  st('gallery'),
                  () => _take(source: 'gallery'),
                ),
                if (!back) ...[
                  const SizedBox(height: 10),
                  _whiteButton(
                    'doc-pick-files',
                    st('files'),
                    () => _take(source: 'files'),
                    outline: true,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _whiteButton(
    String key,
    String label,
    VoidCallback onTap, {
    bool outline = false,
  }) => HeightOrMore(
    height: 52,
    child: outline
        ? OutlinedButton(
            key: ValueKey(key),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: onTap,
            child: ButtonLabel(
              label,
              style: AuthText.of(context).urbanist(
                size: 15,
                weight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          )
        : FilledButton(
            key: ValueKey(key),
            style: FilledButton.styleFrom(
              // The capture view is dark in both modes (G6): fixed.
              backgroundColor: Colors.white,
              foregroundColor: AccountStyle.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: onTap,
            child: ButtonLabel(
              label,
              style: AuthText.urbanist(size: 15, weight: FontWeight.w700),
            ),
          ),
  );

  @override
  Widget build(BuildContext context) {
    if (!_verify) return _stepView();
    final front = _front!;
    // Picture 25 (wall5, approved 24 Dec): Check in the header, the grey
    // line, the photos in a white band with Both sides are sharp, Send and
    // Retake a photo. The camera steps before it are unchanged (dark).
    return MoveraPage(
      key: const ValueKey('doc-verify'),
      title: st('check'),
      closeButton: false,
      backButton: !_sending,
      onBack: () => Navigator.of(context).pop(),
      children: [
        MoveraNotice(st('checkBody')),
        MoveraBand(
          separator: MoveraSeparator.none,
          children: [
            _preview(
              front,
              widget.twoSided && !_isPdf ? st('front') : widget.name,
            ),
            if (_back != null) _preview(_back!, st('back')),
            if (widget.twoSided && _back != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(19, 4, 19, 14),
                child: Row(
                  children: [
                    MoveraPageIcon(
                      MoveraIcon.checkCircle,
                      size: 19,
                      color: MoveraTokens.of(context).success,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: KeepWordsText(
                        st('bothSharp'),
                        style: MoveraPageText.style(
                          15,
                          color: MoveraTokens.of(context).text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (_sent)
          MoveraInset(
            child: MoveraStatusText(
              st('sentOk'),
              MoveraStatus.good,
              textKey: const ValueKey('doc-sent-ok'),
            ),
          ),
        if (_error != null)
          MoveraInset(
            child: Text(
              _error!,
              key: const ValueKey('doc-error'),
              style: MoveraPageText.style(
                13.7,
                color: MoveraTokens.of(context).danger,
              ),
            ),
          ),
        MoveraButtons([
          MoveraButton(
            key: const ValueKey('doc-send'),
            label: _sent ? st('sentOk') : st('send'),
            busy: _sending,
            onTap: _sent ? null : _send,
          ),
          MoveraButton.white(
            key: const ValueKey('doc-retake'),
            label: st('retake'),
            onTap: _sending || _sent ? null : _retake,
          ),
        ]),
      ],
    );
  }
}
