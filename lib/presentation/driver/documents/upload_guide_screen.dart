import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/contracts/driver_onboarding_rules.dart';
import 'package:movera/core/contracts/status_words.g.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/document_upload.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/onboarding/upload_guide.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/documents/guide_example_drawing.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// Owner decisions of 2026-10-29, driver group 2 items 4, 5 and 6: the
/// upload guide of one document in the driver's country, from the
/// published settings (the admin's own types and texts included): a
/// Movera-drawn example, what must be visible, "Tips for a good photo"
/// (open / close) and one Upload button (Take photo / Photo library /
/// Choose file). A blocked camera says so with "Open Settings" and
/// "Choose file"; a slow upload is waited for up to 60 s and a failed one
/// keeps the photo with "Try again". Pops with the uploaded document.
class UploadGuideScreen extends StatefulWidget {
  const UploadGuideScreen({
    super.key,
    this.account,
    required this.type,
    required this.ownerId,
    required this.isCar,
    required this.country,
    this.status,
    this.expiresAt,
    this.filePicker = const DeviceDocumentFilePicker(),
    this.openSettings = Geolocator.openAppSettings,
  });

  /// Null in the demo: the guide shows, nothing goes up.
  final DriverAccountSession? account;
  final String type;

  /// The driverId, or the car's vehicleId.
  final String ownerId;
  final bool isCar;

  /// `SE`, `FR`: the guide's country.
  final String country;

  /// The shown status now (`needed`, `rejected`, `expiring`, …).
  final String? status;
  final DateTime? expiresAt;
  final DocumentFilePicker filePicker;

  /// The phone's settings page for Movera (camera access).
  final Future<bool> Function() openSettings;

  @override
  State<UploadGuideScreen> createState() => _UploadGuideScreenState();
}

class _UploadGuideScreenState extends State<UploadGuideScreen> {
  PickedDocumentFile? _picked;

  /// Contract v0.18.164 `documents.reviewNeedsFile` (owner 2026-11-25 "Yes,
  /// fix all 3"): one Idempotency-Key per picked photo, so "Try again"
  /// after a timeout never makes a second version (the server answers the
  /// first upload again, shown as uploaded).
  String? _uploadKey;
  bool _uploading = false;
  bool _cameraBlocked = false;
  String? _error;

  /// The last upload failed; the photo is still here.
  bool _kept = false;

  UploadGuide get _guide => UploadGuides.forType(
    widget.type,
    country: widget.country,
    settings: OnboardingSettingsStore.instance.settings,
  );

  Future<void> _chooseHow() async {
    if (widget.account == null) {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(tr.docPreviewNotAvailable)));
      return;
    }
    // New design: the shared bottom sheet, the same three choices.
    final choice = await showMoveraSheet<String>(
      context: context,
      title: tr.docChooseHow,
      builder: (sheet) => MoveraBand(
        bottomLine: false,
        separator: MoveraSeparator.text,
        children: [
          for (final (id, icon, label) in [
            ('camera', MoveraIcon.camera, tr.guidePickTakePhoto),
            ('gallery', MoveraIcon.gallery, tr.guidePickLibrary),
            ('file', MoveraIcon.documentText, tr.guidePickFile),
          ])
            MoveraRow(
              key: ValueKey('doc-pick-$id'),
              icon: icon,
              title: label,
              chevron: false,
              onTap: () => Navigator.of(sheet).pop(id),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    await _pick(choice);
  }

  Future<void> _pick(String how) async {
    PickedDocumentFile? picked;
    try {
      picked = switch (how) {
        'camera' => await widget.filePicker.takePhoto(),
        'gallery' => await widget.filePicker.choosePhoto(),
        _ => await widget.filePicker.chooseFile(),
      };
    } catch (error) {
      if (!mounted) return;
      // Owner item 5: a refused camera says so, with Settings and a file.
      if (isCameraBlocked(error)) setState(() => _cameraBlocked = true);
      return;
    }
    if (picked == null || !mounted) return;
    if (picked.bytes.length > DriverOnboardingRules.uploadMaxBytes) {
      setState(() => _error = tr.docFileTooLarge);
      return;
    }
    if (!DriverOnboardingRules.uploadMediaTypes.contains(picked.mediaType)) {
      setState(() => _error = tr.docUnsupportedFile);
      return;
    }
    setState(() {
      _picked = picked;
      _uploadKey = ApiClient.randomKey();
      _cameraBlocked = false;
    });
    await _send();
  }

  Future<void> _send() async {
    final picked = _picked;
    final account = widget.account;
    if (picked == null || account == null || _uploading) return;
    setState(() {
      _uploading = true;
      _error = null;
      _kept = false;
    });
    try {
      final doc = await account.repository.uploadDocument(
        type: widget.type,
        bytes: picked.bytes,
        fileName: picked.fileName,
        mediaType: picked.mediaType,
        ownerId: widget.isCar ? widget.ownerId : null,
        idempotencyKey: _uploadKey,
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(tr.docUploaded)));
      popOwned<AccountDocument>(context, doc);
    } catch (error) {
      if (!mounted) return;
      // Owner item 6: the photo stays; "Try again" sends it again.
      setState(() {
        _kept = true;
        _error = accountErrorMessage(error, fallback: tr.docUploadFailed);
      });
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final guide = _guide;
    final status = widget.status;
    final statusLabel = status == null
        ? null
        : statusWord(tr, 'documentStatus', status);
    // New design (approved picture wdoc1, right): the shared page; white
    // bands for the example, the status now, what must be visible and the
    // tips; the Upload button on the grey.
    return MoveraPage(
      title: guide.title,
      onBack: () => maybePopOwned(context),
      // While the file goes up there is no way back (as before).
      backButton: !_uploading,
      closeButton: !_uploading,
      // Not lazy: the Upload button is always built (short page).
      body: SingleChildScrollView(
        key: const ValueKey('upload-guide'),
        padding: EdgeInsets.only(
          top: 17.6,
          bottom: 28 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Panel(
              top: 11.4,
              children: [
                GuideExampleDrawing(
                  example: guide.example,
                  label: tr.guideExampleLabel,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 7.2),
                  child: KeepWordsText(
                    tr.guideExampleLabel,
                    textAlign: TextAlign.center,
                    style: MoveraPageText.style(
                      13.4,
                      line: 17.6,
                      color: MoveraTokens.of(context).textSecond,
                    ),
                  ),
                ),
              ],
            ),
            if (statusLabel != null || widget.expiresAt != null)
              _Panel(
                children: [
                  KeepWordsText(
                    [
                      if (statusLabel != null)
                        tr.guideCurrentStatus(statusLabel),
                      if (widget.expiresAt case final at?)
                        tr.guideExpiresOn(
                          DriverDates.dayMonthYear(at.toLocal()),
                        ),
                    ].join(' · '),
                    textKey: const ValueKey('guide-status'),
                    style: _Panel.heading(context),
                  ),
                ],
              ),
            _Panel(
              children: [
                Semantics(
                  header: true,
                  child: KeepWordsText(
                    tr.guideMustBeVisible,
                    style: _Panel.heading(context),
                  ),
                ),
                for (final (i, line) in guide.checklist.indexed)
                  Padding(
                    key: ValueKey('guide-check-$i'),
                    padding: const EdgeInsets.only(top: 7.8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 0.5),
                          child: SvgPicture.asset(
                            'assets/icons/solar/bold/check-circle.svg',
                            width: 19.5,
                            height: 19.5,
                            colorFilter: ColorFilter.mode(
                              MoveraTokens.of(context).success,
                              BlendMode.srcIn,
                            ),
                            excludeFromSemantics: true,
                          ),
                        ),
                        const SizedBox(width: 8.5),
                        Expanded(
                          child: KeepWordsText(
                            line,
                            style: MoveraPageText.style(
                              14.7,
                              line: 19.5,
                              color: MoveraTokens.of(context).text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (guide.expires)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.5),
                    child: KeepWordsText(
                      tr.guideExpiryNote(guide.warnDays),
                      style: MoveraPageText.style(
                        13.4,
                        line: 17.6,
                        color: MoveraTokens.of(context).textSecond,
                      ),
                    ),
                  ),
              ],
            ),
            Material(
              color: MoveraTokens.of(context).surfaceRaised,
              shape: Border.symmetric(
                horizontal: BorderSide(
                  color: MoveraTokens.of(context).bandLine,
                ),
              ),
              child: Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  key: const ValueKey('guide-tips'),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 15.64),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    15.64,
                    0,
                    15.64,
                    12,
                  ),
                  minTileHeight: 58.65,
                  iconColor: MoveraTokens.of(context).chevron,
                  collapsedIconColor: MoveraTokens.of(context).chevron,
                  title: KeepWordsText(
                    tr.guideTipsTitle,
                    style: MoveraPageText.row.copyWith(
                      color: MoveraTokens.of(context).text,
                    ),
                  ),
                  children: [
                    for (final tip in guide.tips)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 7),
                              child: Icon(
                                Icons.circle,
                                size: 6,
                                color: MoveraTokens.of(context).textSecond,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: KeepWordsText(
                                tip,
                                style: MoveraPageText.style(
                                  14.7,
                                  line: 19.5,
                                  color: MoveraTokens.of(context).text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_cameraBlocked) ...[
              const SizedBox(height: 14.3),
              MoveraInset(
                child: _CameraBlockedCard(
                  onSettings: () => widget.openSettings(),
                  onChooseFile: _uploading ? null : () => _pick('file'),
                ),
              ),
            ],
            if (_picked case final picked?) ...[
              const SizedBox(height: 14.3),
              MoveraInset(child: _PickedPreview(file: picked)),
            ],
            if (_uploading) ...[
              const SizedBox(height: 12),
              MoveraInset(
                child: LinearProgressIndicator(
                  key: ValueKey('doc-progress'),
                  color: MoveraTokens.of(context).brand,
                  backgroundColor: MoveraTokens.of(context).track,
                  minHeight: 3,
                ),
              ),
              const SizedBox(height: 6),
              MoveraNotice(tr.guideUploadingSlow),
            ],
            if (_kept)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: MoveraInset(
                  child: KeepWordsText(
                    tr.guideKeptPhoto,
                    textKey: const ValueKey('guide-kept'),
                    style: MoveraPageText.notice.copyWith(
                      color: MoveraTokens.of(context).notice,
                    ),
                  ),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: MoveraInset(
                  child: KeepWordsText(
                    _error!,
                    style: MoveraPageText.notice.copyWith(
                      color: MoveraTokens.of(context).danger,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 14.3),
            if (_kept)
              MoveraButtons([
                MoveraButton(
                  key: const ValueKey('guide-try-again'),
                  label: tr.guideTryAgain,
                  busy: _uploading,
                  onTap: _send,
                ),
                MoveraButton.white(
                  key: const ValueKey('guide-choose-another'),
                  label: tr.guideChooseAnother,
                  onTap: _uploading ? null : _chooseHow,
                ),
              ])
            else
              MoveraButtons([
                MoveraButton(
                  key: const ValueKey('guide-upload'),
                  label: tr.guideUpload,
                  busy: _uploading,
                  onTap: _uploading ? null : _chooseHow,
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// A white band of the guide with its words 16 pt from the edges and a
/// gap under it (wdoc1).
class _Panel extends StatelessWidget {
  const _Panel({required this.children, this.top = 12.4});

  final List<Widget> children;
  final double top;

  static TextStyle heading(BuildContext context) => MoveraPageText.style(
    16,
    weight: FontWeight.w600,
    line: 20.9,
    spacing: -.16,
    color: MoveraTokens.of(context).text,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14.3),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        border: Border.symmetric(
          horizontal: BorderSide(color: MoveraTokens.of(context).bandLine),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(15.64, top, 15.64, 13.7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class _CameraBlockedCard extends StatelessWidget {
  const _CameraBlockedCard({
    required this.onSettings,
    required this.onChooseFile,
  });

  final VoidCallback onSettings;
  final VoidCallback? onChooseFile;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('guide-camera-blocked'),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AuthPalette.of(context).amberGround,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AuthPalette.of(context).amberLine),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr.guideCameraBlockedTitle,
          style: AccountStyle.of(context).rowTitle(),
        ),
        const SizedBox(height: 4),
        Text(tr.guideCameraBlockedBody, style: AccountStyle.of(context).body()),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: AccountButton(
                key: const ValueKey('guide-open-settings'),
                label: tr.guideOpenSettings,
                onPressed: onSettings,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AccountButton(
                key: const ValueKey('guide-choose-file'),
                label: tr.guidePickFile,
                outlined: true,
                onPressed: onChooseFile,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// The chosen photo (or file name), kept while it goes up and after a
/// failed try.
class _PickedPreview extends StatelessWidget {
  const _PickedPreview({required this.file});

  final PickedDocumentFile file;

  @override
  Widget build(BuildContext context) {
    final image =
        file.mediaType == 'image/jpeg' || file.mediaType == 'image/png';
    return Container(
      key: const ValueKey('guide-picked'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AccountStyle.of(context).field,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AccountStyle.of(context).line),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 56,
              height: 56,
              child: image
                  ? Image.memory(
                      file.bytes,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.image_outlined,
                        color: AccountStyle.of(context).muted,
                      ),
                    )
                  : Icon(
                      Icons.insert_drive_file_outlined,
                      color: AccountStyle.of(context).muted,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr.guideSelectedFile(file.fileName),
              style: AuthText.of(
                context,
              ).urbanist(size: 14, weight: FontWeight.w600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
