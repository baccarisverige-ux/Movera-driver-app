import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/documents/virtual_session_sheet.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// The Documents page in the new design (approved picture wdoc1, 24 Dec
/// 2026): one row of a [MoveraBand]: the type's solid Solar icon, the name,
/// a grey second line (the expiry date or why it was refused) and the
/// status word in its colour, then the chevron when it opens.

/// The solid Solar icon of a document type (wdoc1). card-2,
/// videocamera-record and clipboard-check are not in [MoveraIcon] yet (the
/// shared parts are 3B's): their files are in assets/icons/solar/bold/ and
/// they are drawn here the same way, 27.4 pt grey.
String documentSolidIconOf(String type) {
  const dir = 'assets/icons/solar/bold';
  return switch (type) {
    'driving_license' => '$dir/card-2.svg',
    'profile_photo' => '$dir/user-circle.svg',
    'info_session' => '$dir/videocamera-record.svg',
    'company_registration' => '$dir/buildings-2.svg',
    'taxi_traffic_permit' => '$dir/clipboard-check.svg',
    'tax_settings' => '$dir/bill-list.svg',
    'insurance' => '$dir/shield-check.svg',
    // Taxi driver licence, terms, registration, a type the admin made.
    _ => '$dir/document-text.svg',
  };
}

/// The status word and its colour (contract statusWords documentStatus):
/// approved green; in review, waiting for Movera and expiring amber;
/// rejected and expired red; needed grey.
(String, MoveraStatus) documentStatusWord(String status) => switch (status) {
  'approved' => (tr.swDocumentStatusApproved, MoveraStatus.good),
  'in_review' => (tr.swDocumentStatusInReview, MoveraStatus.waiting),
  'waiting_for_movera' => (
    tr.swDocumentStatusWaitingForMovera,
    MoveraStatus.waiting,
  ),
  'expiring' => (tr.swDocumentStatusExpiring, MoveraStatus.waiting),
  'rejected' => (tr.swDocumentStatusRejected, MoveraStatus.bad),
  'expired' => (tr.swDocumentStatusExpired, MoveraStatus.bad),
  // missing (stored) and needed (required, not uploaded) show "needed".
  _ => (tr.swDocumentStatusNeeded, MoveraStatus.neutral),
};

class DocumentLine extends StatelessWidget {
  const DocumentLine({
    super.key,
    required this.type,
    required this.title,
    required this.status,
    this.note,
    this.onTap,
  });

  final String type;
  final String title;
  final String status;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shown = status == 'missing' ? 'needed' : status;
    final (contractWord, tone) = documentStatusWord(status);
    final word = type == OnboardingSettings.virtualSession
        ? virtualSessionWord(shown)
        : contractWord;
    final statusStyle = MoveraPageText.style(
      13.7,
      weight: FontWeight.w500,
      color: tone.color(MoveraTokens.of(context)),
    );
    final statusText = KeepWordsText(
      word,
      textKey: ValueKey('doc-status-$shown'),
      style: statusStyle,
    );
    final hasNote = note != null && note!.isNotEmpty;
    // Beside the name only while the name keeps half of the row.
    final large =
        isLargeText(context) ||
        textWidth(context, word, statusStyle) >
            MediaQuery.sizeOf(context).width * .45;
    final second = large || hasNote
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasNote)
                KeepWordsText(
                  note!,
                  style: MoveraPageText.second.copyWith(
                    color: MoveraTokens.of(context).textSecond,
                  ),
                ),
              // From text 1.6, and when it is long, the status stands under
              // the name.
              if (large) ...[const SizedBox(height: 2), statusText],
            ],
          )
        : null;
    return MoveraRow(
      leading: SvgPicture.asset(
        documentSolidIconOf(type),
        width: 27.4,
        height: 27.4,
        colorFilter: ColorFilter.mode(
          MoveraTokens.of(context).icon,
          BlendMode.srcIn,
        ),
        excludeFromSemantics: true,
      ),
      title: title,
      subtitleWidget: second,
      trailing: large ? null : statusText,
      chevron: onTap != null,
      onTap: onTap,
    );
  }
}

/// v0.18.5 (G2-D1): the line under an approved document while its new one
/// waits ("New document waiting for review"), or why the new one was
/// refused, in red.
class DocumentRenewalLine extends StatelessWidget {
  const DocumentRenewalLine({super.key, required this.rejected, this.note});

  final bool rejected;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(58, 0, 15.64, 12),
    child: KeepWordsText(
      rejected
          ? (note == null
                ? tr.docRenewalRejected
                : '${tr.docRenewalRejected}: $note')
          : tr.docRenewalWaiting,
      style: MoveraPageText.second.copyWith(
        color: rejected ? MoveraTokens.of(context).danger : null,
      ),
    ),
  );
}
