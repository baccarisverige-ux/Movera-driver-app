import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/account/driver_account_rules.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/documents/virtual_session_sheet.dart';
import 'package:movera/presentation/driver/documents/upload_guide_screen.dart';
import 'package:movera/widgets/navigation_transition.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

enum DocStatus { approved, inReview, needed }

class DriverDocuments extends StatelessWidget {
  const DriverDocuments({super.key});

  // Nothing is uploaded or checked yet, so every document is still needed.
  static List<_Doc> get _driver => [
    _Doc('terms', tr.docTermsAndConditions),
    _Doc('info_session', tr.docVirtualSession),
    _Doc('driving_license', tr.docDriversLicenseLower),
    _Doc('profile_photo', tr.docProfilePhoto),
    _Doc(
      'company_registration',
      tr.docCompanyRegistration,
      note: tr.docCompanyRegistrationNote,
    ),
    _Doc('taxi_driver_license', tr.docTaxiDriverLicense),
    _Doc('taxi_traffic_permit', tr.docTaxiTrafficPermit),
    _Doc('tax_settings', tr.docTaxSettings),
    _Doc('bank_statement', tr.docBankStatement),
  ];
  static List<_Doc> get _vehicle => [
    _Doc(
      'vehicle_registration',
      tr.docRegistrationCertificate,
      note: tr.docFrontPage,
    ),
    _Doc('insurance', tr.docInsuranceLetter),
  ];

  @override
  Widget build(BuildContext context) {
    // Round 4 (live): the server's lists and real uploads; the demo keeps
    // its sample list below.
    if (DriverRuntimeConfig.current.authRequired) {
      final session = accountSessionOf(context);
      if (session != null) return LiveDocumentsScreen(account: session);
    }
    final all = [..._driver, ..._vehicle];
    final approved = all.where((d) => d.status == DocStatus.approved).length;
    final left = all.length - approved;
    return Scaffold(
      backgroundColor: AuthPalette.of(context).page,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AuthPalette.of(context).page,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: tr.back,
          onPressed: () => maybePopOwned(context),
          icon: Icon(
            Icons.arrow_back_rounded,
            color: AuthPalette.of(context).docsInk,
          ),
        ),
        centerTitle: true,
        title: Text(
          tr.documents,
          style: TextStyle(
            color: AuthPalette.of(context).docsInk,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr.drivingInHeader,
                  style: TextStyle(
                    color: AuthPalette.of(context).docsMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                KeepWordsText(
                  tr.docStockholmTrips,
                  style: TextStyle(
                    color: AuthPalette.of(context).docsInk,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr.docEarnAnywhereSweden,
                  style: TextStyle(
                    color: AuthPalette.of(context).docsMuted,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 14),
                // No upload or review service yet: say so instead of
                // presenting the list as a real onboarding checklist.
                Container(
                  key: const ValueKey<String>('documents-sample-notice'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AuthPalette.of(context).docsTile,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    tr.docSampleListNotice,
                    style: TextStyle(
                      color: AuthPalette.of(context).docsMuted,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: KeepWordsText(
                        tr.docApprovedOfTotal(approved, all.length),
                        textKey: const ValueKey<String>('documents-progress'),
                        style: TextStyle(
                          color: AuthPalette.of(context).docsInk,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    // Wraps instead of overflowing (fr, 320 px, text x2;
                    // audit Phase 5).
                    const SizedBox(width: 8),
                    Flexible(
                      child: KeepWordsText(
                        tr.docLeftCount(left),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: AuthPalette.of(context).docsMuted,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: approved / all.length,
                    minHeight: 5,
                    color: AuthPalette.of(context).docsGreen,
                    backgroundColor: AuthPalette.of(context).docsTrack,
                  ),
                ),
              ],
            ),
          ),
          _section(context, tr.driver),
          _group(context, _driver),
          _section(context, tr.vehicle),
          _group(context, _vehicle),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 26, 22, 4),
    child: Text(
      title,
      style: TextStyle(
        color: AuthPalette.of(context).docsInk,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
    ),
  );

  Widget _status(BuildContext context, DocStatus status) {
    final (color, label) = switch (status) {
      DocStatus.approved => (
        AuthPalette.of(context).docsGreen,
        tr.swDocumentStatusApproved,
      ),
      DocStatus.inReview => (
        AuthPalette.of(context).docsAmber,
        tr.swDocumentStatusInReview,
      ),
      DocStatus.needed => (
        AuthPalette.of(context).docsRed,
        tr.swDocumentStatusNeeded,
      ),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _group(BuildContext context, List<_Doc> items) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          InkWell(
            // Owner item 4: the document's upload guide (the demo has
            // no upload); the virtual session says its state.
            onTap: items[i].type == 'terms'
                ? null
                : items[i].type == OnboardingSettings.virtualSession
                ? () => showVirtualSession(context)
                : () => pushSingle(
                    context,
                    RightToLeftTransition(
                      UploadGuideScreen(
                        type: items[i].type,
                        ownerId: '',
                        isCar: false,
                        country: DriverAccountRules.current.country,
                      ),
                    ),
                  ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 14, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        KeepWordsText(
                          items[i].title,
                          style: TextStyle(
                            color: AuthPalette.of(context).docsInk,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (items[i].note != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              items[i].note!,
                              style: TextStyle(
                                color: AuthPalette.of(context).docsMuted,
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        _status(context, items[i].status),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AuthPalette.of(context).docsChevron,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
          if (i < items.length - 1)
            Padding(
              padding: const EdgeInsets.only(left: 22),
              child: Container(
                height: 1,
                color: AuthPalette.of(context).docsLine,
              ),
            ),
        ],
      ],
    );
  }
}

class _Doc {
  const _Doc(this.type, this.title, {this.note});

  /// The contract type (`driving_license`, …).
  final String type;
  final String title;
  final String? note;
  // No upload or review service yet: every document starts as needed.
  DocStatus get status => DocStatus.needed;
}
