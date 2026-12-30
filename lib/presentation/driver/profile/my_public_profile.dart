import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/l10n/profile_l10n.dart';
import 'package:movera/core/live/live_public_profile.dart';
import 'package:movera/presentation/driver/account/account_look.dart';
import 'package:movera/presentation/driver/profile/card_solar_icons.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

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

/// The heading of a panel and the quiet words in it (wmyp1).
TextStyle _heading(BuildContext context) => MoveraPageText.style(
  16,
  color: MoveraTokens.of(context).text,
  weight: FontWeight.w600,
  line: 20.9,
  spacing: -.16,
);
TextStyle _quiet(BuildContext context) => MoveraPageText.style(
  13.36,
  color: MoveraTokens.of(context).textSecond,
  line: 17.6,
);
TextStyle _words(BuildContext context) => MoveraPageText.style(
  14.66,
  color: MoveraTokens.of(context).text,
  line: 20.2,
);
TextStyle _meta(BuildContext context) => MoveraPageText.style(
  13.03,
  color: MoveraTokens.of(context).textSecond,
  line: 18.2,
);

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

/// What he touched; null = not touched, and then not sent.
class _Choice {
  const _Choice({this.languages, this.showCity, this.showYears});

  final List<String>? languages;
  final bool? showCity;
  final bool? showYears;

  bool get isEmpty =>
      languages == null && showCity == null && showYears == null;

  _Choice with_(_Choice later) => _Choice(
    languages: later.languages ?? languages,
    showCity: later.showCity ?? showCity,
    showYears: later.showYears ?? showYears,
  );
}

class _MyPublicProfileScreenState extends State<MyPublicProfileScreen> {
  OwnPublicProfile? _profile;
  Object? _error;
  bool _saving = false;

  /// Touched and not yet answered: shown over [_profile].
  _Choice _shown = const _Choice();

  /// Touched while a save runs: goes in the next one.
  _Choice _next = const _Choice();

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

  /// What he touched, shown at once. One save runs at a time; what he
  /// touches meanwhile ([_next]) goes in the save after it. Not saved: what
  /// the server has is shown again.
  Future<void> _save(_Choice touched) async {
    setState(() {
      _shown = _shown.with_(touched);
      _next = _next.with_(touched);
    });
    if (_saving) return;
    _saving = true;
    try {
      while (mounted && !_next.isEmpty) {
        final now = _next;
        _next = const _Choice();
        final p = await widget.api.save(
          languages: now.languages,
          showCity: now.showCity,
          showYears: now.showYears,
        );
        if (!mounted) return;
        setState(() {
          _profile = p;
          _shown = _next;
        });
      }
    } catch (_) {
      _next = const _Choice();
      if (mounted) {
        setState(() => _shown = _next);
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(SnackBar(content: Text(ptr.mppSaveError)));
      }
    } finally {
      _saving = false;
    }
  }

  void _toggleLanguage(String code) {
    final now = [...?(_shown.languages ?? _profile?.languages)];
    if (now.contains(code)) {
      now.remove(code);
    } else if (now.length < maxProfileLanguages) {
      now.add(code);
    } else {
      return;
    }
    _save(_Choice(languages: now));
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return MoveraPage(
      title: ptr.mppTitle,
      children: p == null ? _waiting() : _parts(p),
    );
  }

  List<Widget> _waiting() => _error == null
      ? const [MoveraLoadingLine()]
      : [
          MoveraNotice(ptr.mppLoadError),
          MoveraButtons([
            MoveraButton.white(label: ptr.mppRetry, onTap: _load),
          ]),
        ];

  List<Widget> _parts(OwnPublicProfile p) {
    final languages = _shown.languages ?? p.languages;
    final full = languages.length >= maxProfileLanguages;
    return [
      MoveraNotice(
        p.profileOn ? ptr.mppIntro : '${ptr.mppIntro}\n${ptr.mppProfileOff}',
      ),
      BandAndButton(
        gap: 16.9,
        band: ClosePanels([
          _panel(
            ptr.mppLanguages,
            subtitle: full ? ptr.mppLanguagesMax : ptr.mppLanguagesHint,
            count: ptr.mppLanguagesCount(languages.length),
            // The chips' touch area is taller than they look.
            gap: 3,
            bottom: 7.3,
            child: CloseChips([
              for (final e in profileLanguageNames.entries)
                MoveraChoiceChip(
                  key: ValueKey('mpp-lang-${e.key}'),
                  label: e.value,
                  selected: languages.contains(e.key),
                  // At 6, the chips not picked are off.
                  onTap: full && !languages.contains(e.key)
                      ? null
                      : () => _toggleLanguage(e.key),
                ),
            ]),
          ),
          MoveraBand(
            separator: MoveraSeparator.text,
            children: [
              MoveraSwitchRow(
                switchKey: const ValueKey('mpp-show-city'),
                title: ptr.mppShowCity,
                value: _shown.showCity ?? p.showCity,
                onChanged: (v) => _save(_Choice(showCity: v)),
              ),
              MoveraSwitchRow(
                switchKey: const ValueKey('mpp-show-years'),
                title: ptr.mppShowYears,
                value: _shown.showYears ?? p.showYears,
                onChanged: (v) => _save(_Choice(showYears: v)),
              ),
            ],
          ),
          _panel(
            ptr.mppCompliments,
            child: p.compliments.isEmpty
                ? KeepWordsText(ptr.mppNoCompliments, style: _quiet(context))
                : ComplimentGrid(compliments: p.compliments),
          ),
          _panel(
            ptr.mppReviews,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!p.reviewsOn) ...[
                  KeepWordsText(ptr.mppReviewsOff, style: _quiet(context)),
                  const SizedBox(height: 8.5),
                ],
                if (p.reviews.isEmpty)
                  KeepWordsText(ptr.mppNoReviews, style: _quiet(context)),
                for (final (i, review) in p.reviews.indexed) ...[
                  if (i > 0)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.5),
                      child: SizedBox(
                        height: .98,
                        child: ColoredBox(color: MoveraTokens.of(context).line),
                      ),
                    ),
                  _reviewTile(review),
                ],
              ],
            ),
          ),
        ]),
        button: MoveraButton(
          key: const ValueKey('mpp-view-as-rider'),
          label: ptr.mppViewAsRider,
          icon: MoveraIcon.eye,
          onTap: () => showMoveraSheet<void>(
            context: context,
            title: ptr.mppTitle,
            builder: (_) => DriverProfilePreviewSheet(
              preview: p.preview,
              photo: widget.photo,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _panel(
    String title, {
    String? subtitle,
    String? count,
    double gap = 8.5,
    double bottom = 13.7,
    required Widget child,
  }) => MoveraBand(
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(15.64, 12.4, 15.64, bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 12,
              children: [
                Semantics(
                  header: true,
                  child: KeepWordsText(title, style: _heading(context)),
                ),
                if (count != null)
                  KeepWordsText(
                    count,
                    textKey: const ValueKey('mpp-lang-count'),
                    style: MoveraPageText.style(
                      13.7,
                      weight: FontWeight.w500,
                      color: MoveraTokens.of(context).label,
                      line: 20.9,
                    ),
                  ),
              ],
            ),
            if (subtitle != null)
              KeepWordsText(subtitle, style: _quiet(context)),
            SizedBox(height: gap),
            child,
          ],
        ),
      ),
    ],
  );

  Widget _reviewTile(ProfileReview r) {
    final (word, color) = switch (r.status) {
      'approved' => (ptr.mppReviewApproved, MoveraTokens.of(context).success),
      'hidden' => (ptr.mppReviewHidden, MoveraTokens.of(context).textSecond),
      _ => (ptr.mppReviewPending, MoveraTokens.of(context).textSecond),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeepWordsText('“${r.text}”', style: _words(context)),
        // The status goes under the name when both do not fit on a line.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            KeepWordsText(_whoAndWhen(r), style: _meta(context)),
            KeepWordsText(
              word,
              style: _meta(context).copyWith(
                color: color,
                fontWeight: r.status == 'approved' ? FontWeight.w500 : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Sara · November 2026".
String _whoAndWhen(ProfileReview r) =>
    '${r.name ?? ptr.mppAnonymous} · ${profileMonthText(r.month)}';

/// The icon of a compliment (wmyp1).
MoveraIcon complimentIcon(String code) => switch (code) {
  'knew_the_way' => MoveraIcon.routing2,
  'friendly' => MoveraIcon.chatRoundLike,
  'clean_car' => MoveraIcon.stars,
  'safe_driving' => MoveraIcon.shieldCheck,
  'good_music' => MoveraIcon.musicNote,
  _ => MoveraIcon.star,
};

/// Three a row: the icon, the count and the label; one a row from text 1.6.
class ComplimentGrid extends StatelessWidget {
  const ComplimentGrid({
    super.key,
    required this.compliments,
    this.tileKey = 'mpp-compliment-tile',
  });

  final List<ProfileCompliment> compliments;
  final String tileKey;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Wrap(
      runSpacing: 11,
      children: [
        for (final c in compliments)
          SizedBox(
            key: ValueKey('$tileKey-${c.code}'),
            width: isLargeText(context) ? box.maxWidth : box.maxWidth / 3,
            child: MergeSemantics(
              child: Column(
                children: [
                  MoveraPageIcon(complimentIcon(c.code)),
                  const SizedBox(height: 2),
                  Text(
                    '${c.count}',
                    style: MoveraPageText.style(
                      16.3,
                      color: MoveraTokens.of(context).text,
                      weight: FontWeight.w600,
                      line: 20.2,
                    ),
                  ),
                  KeepWordsText(
                    complimentLabel(c.code),
                    textAlign: TextAlign.center,
                    style: MoveraPageText.style(
                      12.7,
                      color: MoveraTokens.of(context).notice,
                      line: 16.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// "View as rider" (approved picture wall2 no. 8), the content of the sheet:
/// the driver's photo or first letter, name with the verified badge, since
/// month and city, trips / rating / years, languages, milestones,
/// compliments and the latest review.
class DriverProfilePreviewSheet extends StatelessWidget {
  const DriverProfilePreviewSheet({
    super.key,
    required this.preview,
    this.photo,
  });
  final PublicProfilePreview preview;

  /// The sign-up photo Profile already read; null = the first letter.
  final Uint8List? photo;

  static TextStyle _grey(BuildContext context) =>
      MoveraPageText.style(14, color: const Color(0xFF666A73), line: 18.9);

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final tag = DriverAppTexts.language;
    final photo = this.photo;
    final review = p.latestReview;
    return Column(
      key: const ValueKey('mpp-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SizedBox.square(
            key: const ValueKey('mpp-photo'),
            dimension: 68.4,
            child: photo != null
                ? ClipOval(
                    child: Image.memory(
                      photo,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => _initial(p),
                    ),
                  )
                : _initial(p),
          ),
        ),
        const SizedBox(height: 6.5),
        MoveraInset(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: KeepWordsText(
                      p.firstName,
                      textAlign: TextAlign.center,
                      style: MoveraPageText.style(
                        19.55,
                        color: MoveraTokens.of(context).text,
                        weight: FontWeight.w600,
                        line: 25.4,
                      ),
                    ),
                  ),
                  if (p.verified)
                    Padding(
                      padding: EdgeInsetsDirectional.only(start: 5),
                      child: CardSolarIcon(
                        CardSolar.verified,
                        size: 18.2,
                        color: MoveraTokens.of(context).text,
                      ),
                    ),
                ],
              ),
              if (p.sinceMonth != null)
                KeepWordsText(
                  ptr.mppSince(profileMonthText(p.sinceMonth!)),
                  textAlign: TextAlign.center,
                  style: _grey(context),
                ),
              if (p.city != null)
                KeepWordsText(
                  p.city!,
                  textAlign: TextAlign.center,
                  style: _grey(context),
                ),
            ],
          ),
        ),
        const SizedBox(height: 11),
        _numbers(context, [
          (NumberFormat.decimalPattern(tag).format(p.tripCount), ptr.mppTrips),
          (
            p.rating == null ? '–' : NumberFormat('0.0', tag).format(p.rating),
            ptr.mppRating,
          ),
          // Contract: years 0 shows only the since month.
          if ((p.years ?? 0) > 0) ('${p.years}', ptr.mppYears),
        ]),
        const SizedBox(height: 13),
        if (p.languages.isNotEmpty || p.milestones.isNotEmpty) ...[
          MoveraBand(
            bottomLine: false,
            separator: MoveraSeparator.full,
            children: [
              if (p.languages.isNotEmpty)
                _KeyValue(ptr.mppLanguages, [
                  (
                    null,
                    p.languages
                        .map((l) => profileLanguageNames[l] ?? l)
                        .join(', '),
                  ),
                ]),
              if (p.milestones.isNotEmpty)
                _KeyValue(ptr.mppMilestones, [
                  for (final m in p.milestones)
                    (
                      ValueKey('mpp-milestone-$m'),
                      m == 'trips_1000'
                          ? ptr.mppMilestoneTrips1000
                          : ptr.mppMilestoneTopRating,
                    ),
                ]),
            ],
          ),
          const SizedBox(height: 13),
        ],
        if (p.compliments.isNotEmpty) ...[
          MoveraInset(
            child: ComplimentGrid(
              compliments: p.compliments,
              tileKey: 'mpp-compliment',
            ),
          ),
          const SizedBox(height: 13),
        ],
        if (review != null)
          MoveraBand(
            bottomLine: false,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(15.64, 10.4, 15.64, 10.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: KeepWordsText(
                        ptr.mppLatestReview,
                        style: _words(
                          context,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    KeepWordsText('“${review.text}”', style: _words(context)),
                    KeepWordsText(_whoAndWhen(review), style: _meta(context)),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _initial(PublicProfilePreview p) => CircleAvatar(
    backgroundColor: const Color(0xFF456079),
    child: Text(
      p.firstName.isEmpty ? '?' : p.firstName.characters.first,
      // The circle does not grow with the text.
      textScaler: TextScaler.noScaling,
      style: MoveraPageText.style(
        27.4,
        weight: FontWeight.w600,
        color: Colors.white,
      ),
    ),
  );

  /// Beside each other with a line between; from text 1.6 under each other.
  Widget _numbers(BuildContext context, List<(String, String)> items) {
    final cells = [
      for (final (value, label) in items)
        MergeSemantics(
          child: Column(
            children: [
              Text(
                value,
                style: MoveraPageText.style(
                  22.16,
                  color: MoveraTokens.of(context).text,
                  weight: FontWeight.w600,
                  line: 28,
                  spacing: -.33,
                ),
              ),
              KeepWordsText(
                label,
                textAlign: TextAlign.center,
                style: _grey(
                  context,
                ).copyWith(fontSize: 13.03, height: 17.6 / 13.03),
              ),
            ],
          ),
        ),
    ];
    return MoveraInset(
      key: const ValueKey('mpp-stats-card'),
      child: isLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cells,
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, cell) in cells.indexed) ...[
                    if (i > 0)
                      VerticalDivider(
                        width: .98,
                        thickness: .98,
                        color: MoveraTokens.of(context).line,
                      ),
                    Expanded(child: cell),
                  ],
                ],
              ),
            ),
    );
  }
}

/// "Milestones          Top rating · 1,000 trips"; the words at the end go
/// under the label when they do not fit beside it.
class _KeyValue extends StatelessWidget {
  const _KeyValue(this.label, this.values);

  final String label;
  final List<(Key?, String)> values;

  @override
  Widget build(BuildContext context) {
    final style = MoveraPageText.style(
      15,
      color: MoveraTokens.of(context).text,
      weight: FontWeight.w600,
      line: 19.55,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 9.8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [
          KeepWordsText(
            label,
            style: style.copyWith(
              fontWeight: FontWeight.w400,
              color: const Color(0xFF3A3D44),
            ),
          ),
          Wrap(
            children: [
              for (final (i, (key, value)) in values.indexed) ...[
                if (i > 0) ExcludeSemantics(child: Text(' · ', style: style)),
                KeepWordsText(value, textKey: key, style: style),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
