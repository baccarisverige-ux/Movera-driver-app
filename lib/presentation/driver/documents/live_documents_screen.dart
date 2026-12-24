import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/api/comes_back_online.dart';
import 'package:movera/core/platform/periodic_on_screen.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/account/account_error_message.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/contracts/driver_onboarding_rules.dart';
import 'package:movera/core/account/driver_account_rules.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/document_status.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/documents/info_session_screen.dart';
import 'package:movera/presentation/driver/documents/onboarding_refresh.dart';
import 'package:movera/presentation/driver/documents/upload_guide_screen.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/signup/signup_texts.dart';
import 'package:movera/widgets/owned_route_exit.dart';

/// Documents, live (contract v0.5.3 §14): the person's required documents
/// ("You"), the company's for a fleet account ("Company") and each car's
/// ("Car PLATE"), from the lists the server sends, named with the
/// admin's published texts (types the admin made included). A file
/// document opens its upload guide (owner item 4); the terms are approved
/// at sign-up; the information session opens "How to book" and shows
/// "Waiting for Movera" until Movera marks it held (item 8).
class LiveDocumentsScreen extends StatefulWidget {
  const LiveDocumentsScreen({
    super.key,
    required this.account,
    this.filePicker = const DeviceDocumentFilePicker(),
  });

  final DriverAccountSession account;
  final DocumentFilePicker filePicker;

  @override
  State<LiveDocumentsScreen> createState() => _LiveDocumentsScreenState();
}

class _LiveDocumentsScreenState extends State<LiveDocumentsScreen>
    with WidgetsBindingObserver, ComesBackOnline<LiveDocumentsScreen> {
  List<AccountDocument> _docs = const [];
  List<FleetVehicle> _cars = const [];
  bool _loading = true;
  String? _error;

  /// R6 (owner 2026-10-30, "Update + notice"): an admin's decision shows
  /// without leaving the screen: read again every 60 s, when the app
  /// returns and when a page opened from here closes.
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    widget.account.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    // Hidden, no reads: the page reads again when the app comes back.
    _refreshTimer = periodicOnScreen(onboardingRefreshEvery, _refreshQuietly);
    _load();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.account.removeListener(_changed);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshQuietly();
  }

  /// The documents and the reminders again, without the spinner; a
  /// failed read keeps what the screen shows.
  Future<void> _refreshQuietly() async {
    if (!mounted || _loading) return;
    unawaited(refreshReminders(widget.account));
    try {
      final docs = await widget.account.repository.documents();
      if (mounted) setState(() => _docs = docs);
    } catch (_) {
      // Offline or a server fault: the next tick tries again.
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repository = widget.account.repository;
    try {
      final results = await Future.wait([
        repository.documents(),
        repository.vehicles().catchError((Object _) => <FleetVehicle>[]),
        refreshOnboardingSettings(
          widget.account,
        ).then<Object?>((s) => s, onError: (Object _) => null),
        if (widget.account.account == null)
          widget.account.refresh()
        else
          widget.account.refresh().catchError(
            (Object _) => widget.account.account!,
          ),
      ]);
      if (!mounted) return;
      setState(() {
        _docs = results[0] as List<AccountDocument>;
        _cars = results[1] as List<FleetVehicle>;
      });
      backOnline();
    } catch (error) {
      if (!mounted) return;
      retryWhenOffline(error, _load);
      setState(
        () => _error = accountErrorMessage(error, fallback: tr.docCouldNotLoad),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The document of [type] (never its renewal).
  AccountDocument? _doc(String ownerId, String type) {
    for (final doc in _docs) {
      if (doc.ownerId == ownerId && doc.type == type && !doc.isRenewal) {
        return doc;
      }
    }
    return null;
  }

  /// Contract v0.18.5 (G2-D1): the renewal waiting under the approved
  /// document of [type], if any.
  AccountDocument? _renewal(String ownerId, String type) {
    for (final doc in _docs) {
      if (doc.ownerId == ownerId && doc.type == type && doc.isRenewal) {
        return doc;
      }
    }
    return null;
  }

  /// The status to show: the uploaded document's, else the summary the
  /// server put on the owner, else missing.
  String _status(String ownerId, String type, List<DocumentSummary> summary) {
    final doc = _doc(ownerId, type);
    if (doc != null) return doc.status;
    for (final item in summary) {
      if (item.type == type && !item.isRenewal) return item.status;
    }
    return 'missing';
  }

  /// Owner item 4: a file document opens its upload guide; the info
  /// session opens "How to book" (item 8). The list is read again after.
  Future<void> _open(
    String ownerId,
    String type,
    bool isCar,
    String status,
  ) async {
    final me = widget.account.account;
    final kind = OnboardingSettingsStore.instance.kindOf(type);
    if (kind == DocumentKind.adminCheck) {
      if (type != InfoSessionScreen.type) return;
      await pushSingle(
        context,
        RightToLeftTransition(InfoSessionScreen(status: status)),
      );
      unawaited(_refreshQuietly());
      return;
    }
    final doc = _doc(ownerId, type);
    final result = await pushSingle<Object?>(
      context,
      RightToLeftTransition(
        UploadGuideScreen(
          account: widget.account,
          type: type,
          ownerId: ownerId,
          isCar: isCar,
          country: me?.country ?? DriverAccountRules.current.country,
          status: status,
          expiresAt: doc?.expiresAt,
          filePicker: widget.filePicker,
        ),
      ),
    );
    if (!mounted) return;
    if (result is! AccountDocument) {
      unawaited(_refreshQuietly());
      return;
    }
    final uploaded = result;
    setState(() {
      // v0.18.5 (G2-D1): a renewal sits next to the approved document,
      // which stays; any other upload replaces the type's document.
      _docs = [
        for (final d in _docs)
          if (!(d.ownerId == uploaded.ownerId &&
              d.type == uploaded.type &&
              (!uploaded.isRenewal || d.isRenewal)))
            d,
        uploaded,
      ];
    });
    unawaited(refreshReminders(widget.account));
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.account.account;
    final language = DriverAppTexts.language;
    // Owner decision 19: car documents are the fleet owner's (an owner who
    // drives too); a member driver sees only his own documents and picks a
    // car in My fleet / Vehicles.
    final cars = [if (me != null && seesCarDocuments(me)) ..._cars];
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AccountStyle.appBar(
        context,
        tr.documents,
        onBack: () => maybePopOwned(context),
      ),
      body: SafeArea(
        // Job 33: the reading bar lies in the list's top space, over the
        // page, so the list does not move up when the read ends.
        child: Stack(
          children: [
            RefreshIndicator(
              color: AccountStyle.ink,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: [
                  if (_error != null) ...[
                    AccountErrorLine(_error!),
                    const SizedBox(height: 10),
                    AccountButton(
                      label: tr.retry,
                      outlined: true,
                      onPressed: _load,
                    ),
                  ],
                  if (me != null) ...[
                    _section(tr.docYou),
                    if (me.requiredDocuments.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(tr.docNoneYet, style: AccountStyle.hint()),
                      )
                    else
                      DocumentCard(
                        key: const ValueKey('doc-card-you'),
                        children: [
                          for (final type in me.requiredDocuments)
                            _row(
                              me.driverId,
                              type,
                              me.documents,
                              language,
                              isCar: false,
                            ),
                        ],
                      ),
                    if (me.requiredFleetDocuments.isNotEmpty) ...[
                      _section(tr.docCompany),
                      DocumentCard(
                        key: const ValueKey('doc-card-company'),
                        children: [
                          for (final type in me.requiredFleetDocuments)
                            _row(
                              me.driverId,
                              type,
                              me.documents,
                              language,
                              isCar: false,
                            ),
                        ],
                      ),
                    ],
                    // The fleet owner's "Car PLATE" sections, the same style.
                    for (final car in cars) ...[
                      _section(tr.docCar(car.plate)),
                      DocumentCard(
                        key: ValueKey('doc-card-${car.vehicleId}'),
                        children: [
                          for (final type in car.requiredDocuments)
                            _row(
                              car.vehicleId,
                              type,
                              car.documents,
                              language,
                              isCar: true,
                            ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
            if (_loading)
              const Positioned(
                top: 0,
                left: 16,
                right: 16,
                child: LinearProgressIndicator(color: AccountStyle.ink),
              ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 22, 4, 8),
    child: Text(
      title.toUpperCase(),
      style: AuthText.urbanist(
        size: 12,
        weight: FontWeight.w500,
        letterSpacing: 0.8,
        color: DocumentRow.grey,
      ),
    ),
  );

  Widget _row(
    String ownerId,
    String type,
    List<DocumentSummary> summary,
    String language, {
    required bool isCar,
  }) {
    final settings = OnboardingSettingsStore.instance;
    final kind = settings.kindOf(type);
    final doc = _doc(ownerId, type);
    final status = shownDocumentStatus(
      kind: kind,
      stored: _status(ownerId, type, summary),
      expiresAt: doc?.expiresAt ?? _summaryExpiry(type, summary),
      warnDays: isCar
          ? settings.settings?.vehicleWarnDays
          : settings.settings?.warnDays.firstOrNull,
      now: DateTime.now(),
    );
    final expiresAt = doc?.expiresAt ?? _summaryExpiry(type, summary);
    // v0.18.166 (signupV2.profilePhoto.locked, owner 2026-11-26 "Peut
    // pas"): an approved profile photo is changed only by support; no
    // change entry here (the server answers 409 profile_photo_locked).
    final photoLocked =
        type == 'profile_photo' &&
        (status == 'approved' || status == 'expired' || status == 'expiring');
    final opens =
        !photoLocked &&
        (kind == DocumentKind.file ||
            (kind == DocumentKind.adminCheck &&
                type == InfoSessionScreen.type));
    final row = DocumentRow(
      key: ValueKey('doc-row-$ownerId-$type'),
      title: settings.nameOf(type, language),
      status: status,
      icon: documentIconOf(type),
      inCard: true,
      note: photoLocked
          ? st('photoLocked')
          : kind == DocumentKind.adminCheck
          ? (type == InfoSessionScreen.type && status != 'approved'
                ? tr.infoHowToBook
                : null)
          : status == 'rejected'
          ? doc?.reviewNote
          : expiresAt != null && status != 'needed'
          ? tr.docExpiresOnNote(DriverDates.dayMonthYear(expiresAt.toLocal()))
          // Owner 2026-11-29 (Dokument redesign): no file name here.
          : null,
      onTap: opens ? () => _open(ownerId, type, isCar, status) : null,
    );
    final renewal = _renewal(ownerId, type);
    final listed = renewal == null ? _summaryRenewal(type, summary) : null;
    final renewalStatus = renewal?.status ?? listed?.status;
    if (renewalStatus == null) return row;
    // Contract v0.18.5 (G2-D1): "New document waiting for review" under
    // the approved one; a rejected renewal says why.
    final rejected = renewalStatus == 'rejected';
    final note = renewal?.reviewNote;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          key: ValueKey('doc-renewal-$ownerId-$type'),
          padding: const EdgeInsets.fromLTRB(60, 0, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                rejected
                    ? Icons.error_outline_rounded
                    : Icons.hourglass_top_rounded,
                size: 16,
                color: rejected ? DocumentRow.red : DocumentRow.grey,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  rejected
                      ? (note == null
                            ? tr.docRenewalRejected
                            : '${tr.docRenewalRejected}: $note')
                      : tr.docRenewalWaiting,
                  style: AccountStyle.hint().copyWith(
                    color: rejected ? DocumentRow.red : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The renewal the profile's summary lists for [type] (before the
  /// document list was read).
  DocumentSummary? _summaryRenewal(String type, List<DocumentSummary> summary) {
    for (final item in summary) {
      if (item.type == type && item.isRenewal) return item;
    }
    return null;
  }

  DateTime? _summaryExpiry(String type, List<DocumentSummary> summary) {
    for (final item in summary) {
      if (item.type == type && !item.isRenewal) return item.expiresAt;
    }
    return null;
  }
}

/// Owner 2026-11-29 "Yes, build" (Dokument redesign): the Solar line icon
/// of a document type; a type without its own icon (car documents, a type
/// the admin made) shows the document icon.
String documentIconOf(String type) => switch (type) {
  'terms' => AppAssets.solarDocumentText,
  'info_session' => AppAssets.solarVideocameraRecord,
  'driving_license' => AppAssets.solarCard,
  'profile_photo' => AppAssets.solarUserCircle,
  'taxi_driver_license' => AppAssets.solarUserId,
  'company_registration' => AppAssets.solarBuildings2,
  'taxi_traffic_permit' => AppAssets.solarClipboardCheck,
  'tax_settings' => AppAssets.solarBillList,
  _ => AppAssets.solarDocumentText,
};

/// One section of the Dokument screen: a white card with a 1 px border
/// and 16 px corners, a line between its rows.
class DocumentCard extends StatelessWidget {
  const DocumentCard({super.key, required this.children});

  final List<Widget> children;

  static const border = Color(0xFFECECEC);

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Material(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, color: border),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// One document line: its name, the status (and the rejection note),
/// a progress bar while its file goes up. In a [DocumentCard] ([inCard])
/// it has its Solar icon and the status is a small label with a dot.
class DocumentRow extends StatelessWidget {
  const DocumentRow({
    super.key,
    required this.title,
    required this.status,
    this.note,
    this.uploading = false,
    this.onTap,
    this.icon,
    this.inCard = false,
  });

  final String title;
  final String status;
  final String? note;
  final bool uploading;
  final VoidCallback? onTap;

  /// The Solar asset drawn on the 34 px square (in a card).
  final String? icon;
  final bool inCard;

  // The approved mockup's colours (2026-11-29).
  static const green = Color(0xFF1F9D55);
  static const grey = Color(0xFF8A8A8A);
  static const greyDot = Color(0xFFB5B5B5);
  static const black = Color(0xFF111111);
  static const red = Color(0xFFC8372D);
  static const chevron = Color(0xFFB0B0B0);

  static (String, Color) chipOf(String status) => switch (status) {
    // v0.10.4: contract words (statusWords documentStatus).
    'approved' => (tr.swDocumentStatusApproved, AccountStyle.green),
    'in_review' => (tr.swDocumentStatusInReview, AccountStyle.amber),
    'rejected' => (tr.swDocumentStatusRejected, AccountStyle.error),
    'expired' => (tr.swDocumentStatusExpired, AccountStyle.error),
    'expiring' => (tr.swDocumentStatusExpiring, AccountStyle.amber),
    // v0.17.0 (owner item 8): the info session until Movera marks it.
    'waiting_for_movera' => (
      tr.swDocumentStatusWaitingForMovera,
      AccountStyle.amber,
    ),
    // missing (stored) and needed (required, not uploaded) show "needed".
    _ => (tr.swDocumentStatusNeeded, AccountStyle.error),
  };

  /// The small label's text and dot colours: approved green; in review
  /// and waiting grey; expiring and needed black; rejected and expired red.
  static (Color, Color) labelColorsOf(String status) => switch (status) {
    'approved' => (green, green),
    'in_review' || 'waiting_for_movera' => (grey, greyDot),
    'rejected' || 'expired' => (red, red),
    _ => (black, black),
  };

  @override
  Widget build(BuildContext context) =>
      inCard ? _carded(context) : _plain(context);

  Widget _progress() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        const Expanded(
          child: LinearProgressIndicator(
            key: ValueKey('doc-progress'),
            color: AccountStyle.ink,
            minHeight: 3,
          ),
        ),
        const SizedBox(width: 10),
        Text(tr.docUploading, style: AccountStyle.hint()),
      ],
    ),
  );

  Widget _carded(BuildContext context) {
    final (label, _) = chipOf(status);
    final (text, dot) = labelColorsOf(status);
    final shown = status == 'missing' ? 'needed' : status;
    final red = status == 'rejected';
    return InkWell(
      onTap: uploading ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Job 35 (row L-DETAILS-LABEL-BREAKS): from text 1.6, when the
            // name's words do not fit beside the status, the status goes
            // under the name.
            final under =
                isLargeText(context) &&
                keepWordsScale(
                      context,
                      title,
                      _titleStyle,
                      constraints.maxWidth -
                          (34 + 12 + 6 + 6 + 6 + 12 + 16) -
                          math.min(
                            128,
                            textWidth(context, label, _statusStyle),
                          ),
                    ) !=
                    null;
            final status = [
              Container(
                key: ValueKey('doc-dot-$shown'),
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: dot,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              // A long label (French) wraps instead of overflowing.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 128),
                child: KeepWordsText(
                  label,
                  textKey: ValueKey('doc-status-$shown'),
                  textAlign: under ? TextAlign.start : TextAlign.end,
                  style: _statusStyle.copyWith(color: text),
                ),
              ),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border.all(color: DocumentCard.border),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: SvgPicture.asset(
                        icon ?? AppAssets.solarDocumentText,
                        width: 20,
                        height: 20,
                        colorFilter: const ColorFilter.mode(
                          black,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          KeepWordsText(title, style: _titleStyle),
                          if (note != null && note!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: KeepWordsText(
                                note!,
                                style: AuthText.urbanist(
                                  size: 12.5,
                                  height: 1.35,
                                  weight: FontWeight.w400,
                                  color: red ? DocumentRow.red : grey,
                                ),
                              ),
                            ),
                          if (under)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  ...status.take(2),
                                  Flexible(child: status.last),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!under) ...[const SizedBox(width: 6), ...status],
                    const SizedBox(width: 12),
                    if (onTap != null && !uploading)
                      SvgPicture.asset(
                        AppAssets.solarAltArrowRight,
                        width: 16,
                        height: 16,
                        colorFilter: const ColorFilter.mode(
                          chevron,
                          BlendMode.srcIn,
                        ),
                      )
                    else
                      const SizedBox(width: 16),
                  ],
                ),
                if (uploading) _progress(),
              ],
            );
          },
        ),
      ),
    );
  }

  static final _titleStyle = AuthText.urbanist(
    size: 15,
    weight: FontWeight.w500,
    height: 1.3,
    color: black,
  );
  static final _statusStyle = AuthText.urbanist(
    size: 12,
    weight: FontWeight.w500,
  );

  Widget _plain(BuildContext context) {
    final (label, color) = chipOf(status);
    return InkWell(
      onTap: uploading ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AccountStyle.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AccountStyle.rowTitle()),
                      if (note != null && note!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            note!,
                            style: AuthText.urbanist(
                              size: 12.5,
                              height: 1.35,
                              color: status == 'rejected'
                                  ? AccountStyle.error
                                  : AccountStyle.muted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                StatusChip(label, color: color),
                if (onTap != null && !uploading) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AccountStyle.ink,
                    size: 22,
                  ),
                ],
              ],
            ),
            if (uploading) _progress(),
          ],
        ),
      ),
    );
  }
}

/// Owner decision 19: only the fleet owner (a fleet account, also when he
/// drives) sees and uploads car documents.
bool seesCarDocuments(DriverAccount account) =>
    account.isFleetAccount || (account.fleet?.isOwner ?? false);
