import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/core/live/live_public_profile.dart';
import 'package:movera/presentation/driver/profile/card_solar_icons.dart';

/// v0.18.155 driver profile (owner 2026-11-20 "Now build all";
/// contract.json#driverProfile.apps.driver): Profile › My profile. The
/// driver picks the languages he speaks, shows or hides his city and years,
/// sees the compliments and reviews riders gave him and opens "View as
/// rider". Read once when the screen opens; saved on each change.
class MyPublicProfileScreen extends StatefulWidget {
  const MyPublicProfileScreen({super.key, required this.api, this.photo});

  final PublicProfileApi api;

  /// The driver's sign-up photo as Profile already read it
  /// ([DriverAccountRepository.profilePhotoBytes]); null = initials. Passed
  /// in so "View as rider" makes no second read.
  final Uint8List? photo;

  @override
  State<MyPublicProfileScreen> createState() => _MyPublicProfileScreenState();
}

// Design A (owner 2026-11-29): black and white, thin grey lines.
const _ink = Color(0xFF111111);
const _muted = Color(0xFF6B6B6B);
const _line = Color(0xFFECECEC);
const _chipLine = Color(0xFFDADADA);

String complimentLabel(String code) => switch (code) {
  'great_service' => ptr.complimentGreatService,
  'knew_the_way' => ptr.complimentKnewTheWay,
  'friendly' => ptr.complimentFriendly,
  'clean_car' => ptr.complimentCleanCar,
  'safe_driving' => ptr.complimentSafeDriving,
  'good_music' => ptr.complimentGoodMusic,
  _ => code,
};

/// "2026-11" → "november 2026" / "November 2026" in the driver's language:
/// the month by name, as the rider's sheet shows it (DateFormat.yMMMM).
String profileMonthText(String month) {
  final parts = month.split('-');
  if (parts.length != 2) return month;
  final at = DateTime(
    int.tryParse(parts[0]) ?? 2000,
    int.tryParse(parts[1]) ?? 1,
  );
  return DriverDates.monthNameYear(at);
}

class _MyPublicProfileScreenState extends State<MyPublicProfileScreen> {
  OwnPublicProfile? _profile;
  Object? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final p = await widget.api.read();
      if (mounted) setState(() => _profile = p);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _save({
    List<String>? languages,
    bool? showCity,
    bool? showYears,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final p = await widget.api.save(
        languages: languages,
        showCity: showCity,
        showYears: showYears,
      );
      if (mounted) setState(() => _profile = p);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(SnackBar(content: Text(ptr.mppSaveError)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toggleLanguage(String code) {
    final now = [...?_profile?.languages];
    if (now.contains(code)) {
      now.remove(code);
    } else if (now.length < maxProfileLanguages) {
      now.add(code);
    } else {
      return;
    }
    _save(languages: now);
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(ptr.mppTitle),
        centerTitle: true,
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: _ink,
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
      ),
      body: p == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(ptr.mppLoadError),
                        TextButton(onPressed: _load, child: Text(ptr.mppRetry)),
                      ],
                    ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Text(
                  ptr.mppIntro,
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
                if (!p.profileOn) ...[
                  const SizedBox(height: 8),
                  _note(ptr.mppProfileOff),
                ],
                const SizedBox(height: 16),
                _section(
                  ptr.mppLanguages,
                  subtitle: p.languages.length >= maxProfileLanguages
                      ? ptr.mppLanguagesMax
                      : ptr.mppLanguagesHint,
                  trailing: Text(
                    ptr.mppLanguagesCount(p.languages.length),
                    key: const ValueKey('mpp-lang-count'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in profileLanguageNames.entries)
                        FilterChip(
                          key: ValueKey('mpp-lang-${e.key}'),
                          label: Text(e.value),
                          // Design A: selected = black with a check and
                          // white text; else white with a thin grey line.
                          avatar: p.languages.contains(e.key)
                              ? const CardSolarIcon(
                                  CardSolar.check,
                                  size: 16,
                                  color: Colors.white,
                                )
                              : null,
                          showCheckmark: false,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          labelStyle: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: p.languages.contains(e.key)
                                ? Colors.white
                                : _ink,
                          ),
                          backgroundColor: Colors.white,
                          disabledColor: Colors.white,
                          side: BorderSide(
                            color: p.languages.contains(e.key)
                                ? _ink
                                : _chipLine,
                          ),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          selected: p.languages.contains(e.key),
                          // At 6, the chips not picked are off.
                          onSelected:
                              _saving ||
                                  (!p.languages.contains(e.key) &&
                                      p.languages.length >= maxProfileLanguages)
                              ? null
                              : (_) => _toggleLanguage(e.key),
                          selectedColor: _ink,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _section(
                  null,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      _switch(
                        const ValueKey('mpp-show-city'),
                        ptr.mppShowCity,
                        p.showCity,
                        (v) => _save(showCity: v),
                      ),
                      const Divider(height: 1, thickness: 1, color: _line),
                      _switch(
                        const ValueKey('mpp-show-years'),
                        ptr.mppShowYears,
                        p.showYears,
                        (v) => _save(showYears: v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _section(
                  ptr.mppCompliments,
                  child: p.compliments.isEmpty
                      ? Text(
                          ptr.mppNoCompliments,
                          style: const TextStyle(color: _muted),
                        )
                      : ComplimentGrid(compliments: p.compliments),
                ),
                const SizedBox(height: 12),
                _section(
                  ptr.mppReviews,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!p.reviewsOn) _note(ptr.mppReviewsOff),
                      if (p.reviews.isEmpty)
                        Text(
                          ptr.mppNoReviews,
                          style: const TextStyle(color: _muted),
                        )
                      else
                        for (final r in p.reviews) _reviewTile(r),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const ValueKey('mpp-view-as-rider'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _ink,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52),
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => DriverProfilePreviewSheet(
                      preview: p.preview,
                      photo: widget.photo,
                    ),
                  ),
                  icon: const CardSolarIcon(CardSolar.eye, color: Colors.white),
                  label: Text(ptr.mppViewAsRider),
                ),
              ],
            ),
    );
  }

  Widget _note(String text) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF7E0),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(text, style: const TextStyle(fontSize: 13, color: _ink)),
  );

  /// One black switch row (design A).
  Widget _switch(
    Key key,
    String title,
    bool value,
    ValueChanged<bool> onChanged,
  ) => SwitchListTile(
    key: key,
    contentPadding: EdgeInsets.zero,
    title: Text(title, style: const TextStyle(fontSize: 15, color: _ink)),
    value: value,
    thumbColor: const WidgetStatePropertyAll(Colors.white),
    trackColor: WidgetStateProperty.resolveWith(
      (s) => s.contains(WidgetState.selected) ? _ink : _chipLine,
    ),
    trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    onChanged: _saving ? null : onChanged,
  );

  Widget _section(
    String? title, {
    String? subtitle,
    Widget? trailing,
    EdgeInsets padding = const EdgeInsets.all(16),
    required Widget child,
  }) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: _line),
    ),
    child: Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
            ),
          if (title != null) const SizedBox(height: 14),
          child,
        ],
      ),
    ),
  );

  Widget _reviewTile(ProfileReview r) {
    final status = switch (r.status) {
      'approved' => ptr.mppReviewApproved,
      'hidden' => ptr.mppReviewHidden,
      _ => ptr.mppReviewPending,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '“${r.text}”',
            style: const TextStyle(fontSize: 14, color: _ink),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${r.name ?? ptr.mppAnonymous} · ${r.month}',
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: r.status == 'approved'
                      ? const Color(0xFF1A7F37)
                      : _muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Design A: square bordered tiles, three a row: the Solar icon, the count
/// in bold and the label.
class ComplimentGrid extends StatelessWidget {
  const ComplimentGrid({super.key, required this.compliments});
  final List<ProfileCompliment> compliments;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = (box.maxWidth - 16) / 3;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in compliments)
            Container(
              key: ValueKey('mpp-compliment-tile-${c.code}'),
              width: side,
              constraints: BoxConstraints(minHeight: side),
              padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _line),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CardSolarIcon(complimentSolar(c.code), size: 26),
                  const SizedBox(height: 4),
                  Text(
                    '${c.count}',
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    complimentLabel(c.code),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 11.5, color: _muted),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// "View as rider" (design A, owner 2026-11-29): the same sheet as the
/// rider's driver card (rider driver_profile_sheet.dart): the driver's
/// real photo, name with a black verified badge, since month, globe and
/// pin pills, one bordered stats card, Solar compliment pills with counts,
/// milestones and the latest review. No gradient, no gold ring.
class DriverProfilePreviewSheet extends StatelessWidget {
  const DriverProfilePreviewSheet({
    super.key,
    required this.preview,
    this.photo,
  });
  final PublicProfilePreview preview;

  /// The sign-up photo Profile already read; null = the first letter.
  final Uint8List? photo;

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final tag = DriverAppTexts.language;
    final langs = p.languages
        .map((l) => profileLanguageNames[l] ?? l)
        .join(' · ');
    final photo = this.photo;
    return Container(
      key: const ValueKey('mpp-preview'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Material(
                color: Colors.white,
                shape: const CircleBorder(side: BorderSide(color: _line)),
                child: IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close_rounded, size: 20, color: _ink),
                ),
              ),
            ),
            SizedBox.square(
              key: const ValueKey('mpp-photo'),
              dimension: 100,
              child: photo != null
                  ? ClipOval(
                      child: Image.memory(
                        photo,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => _initials(p),
                      ),
                    )
                  : _initials(p),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    p.firstName,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                ),
                if (p.verified)
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: CardSolarIcon(CardSolar.verified, size: 22),
                  ),
              ],
            ),
            if (p.sinceMonth != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  ptr.mppSince(profileMonthText(p.sinceMonth!)),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: _muted),
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (langs.isNotEmpty) _pill(CardSolar.globe, langs),
                if (p.city != null) _pill(CardSolar.pin, p.city!),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              key: const ValueKey('mpp-stats-card'),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _line),
              ),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    _kpi(
                      NumberFormat.decimalPattern(tag).format(p.tripCount),
                      ptr.mppTrips,
                    ),
                    const VerticalDivider(width: 1, color: _line),
                    _kpi(
                      p.rating == null
                          ? '–'
                          : NumberFormat('0.0', tag).format(p.rating),
                      ptr.mppRating,
                      star: p.rating != null,
                    ),
                    // Contract: years 0 shows only the since month.
                    if ((p.years ?? 0) > 0) ...[
                      const VerticalDivider(width: 1, color: _line),
                      _kpi('${p.years}', ptr.mppYears),
                    ],
                  ],
                ),
              ),
            ),
            if (p.compliments.isNotEmpty) ...[
              _title(ptr.mppCompliments),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final c in p.compliments) _compliment(c)],
                ),
              ),
            ],
            if (p.milestones.isNotEmpty) ...[
              _title(ptr.mppMilestones),
              for (final m in p.milestones)
                Padding(
                  key: ValueKey('mpp-milestone-$m'),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _line),
                        ),
                        child: CardSolarIcon(
                          m == 'trips_1000' ? CardSolar.cup : CardSolar.star,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          m == 'trips_1000'
                              ? ptr.mppMilestoneTrips1000
                              : ptr.mppMilestoneTopRating,
                          style: const TextStyle(fontSize: 15, color: _ink),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (p.latestReview != null) ...[
              _title(ptr.mppLatestReview),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _line),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ExcludeSemantics(
                      child: Text(
                        '“',
                        style: TextStyle(
                          fontSize: 44,
                          height: 0.9,
                          fontWeight: FontWeight.w800,
                          color: _line,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.latestReview!.text,
                            style: const TextStyle(
                              fontSize: 16,
                              color: _ink,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${p.latestReview!.name ?? ptr.mppAnonymous} · ${profileMonthText(p.latestReview!.month)}',
                            style: const TextStyle(fontSize: 13, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _initials(PublicProfilePreview p) => CircleAvatar(
    radius: 50,
    backgroundColor: const Color(0xFFE6E6E6),
    child: Text(
      p.firstName.isEmpty ? '?' : p.firstName.characters.first,
      style: const TextStyle(
        fontSize: 38,
        fontWeight: FontWeight.w700,
        color: _ink,
      ),
    ),
  );

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: _muted,
        ),
      ),
    ),
  );

  Widget _pill(CardSolar icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: _line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CardSolarIcon(icon, size: 16),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: const TextStyle(fontSize: 14, color: _ink)),
        ),
      ],
    ),
  );

  Widget _compliment(ProfileCompliment c) => Container(
    key: ValueKey('mpp-compliment-${c.code}'),
    padding: const EdgeInsets.fromLTRB(5, 5, 6, 5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: _line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: _ink),
          child: CardSolarIcon(
            complimentSolar(c.code),
            size: 17,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            complimentLabel(c.code),
            style: const TextStyle(fontSize: 14, color: _ink),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F2),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            '${c.count}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _kpi(String value, String label, {bool star = false}) => Expanded(
    child: Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
            if (star)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(Icons.star_rounded, size: 18, color: _ink),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 13, color: _muted)),
      ],
    ),
  );
}
