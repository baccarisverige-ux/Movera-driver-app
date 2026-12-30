import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/initials_avatar.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// Profile in the new design (approved picture wprof1): the driver's card,
/// low rows with thin icons, grey strips between the groups.

/// The grey card: photo or initials, name, rating and account status.
class ProfileCard extends StatelessWidget {
  const ProfileCard({
    super.key,
    required this.photo,
    required this.initialsName,
    required this.name,
    required this.status,
    required this.active,
  });

  /// The sign-up photo; null = the initials.
  final Uint8List? photo;
  final String initialsName;
  final String name;
  final String status;
  final bool active;

  static const _ground = Color(0xFF465F78);

  @override
  Widget build(BuildContext context) {
    final small = MoveraPageText.style(
      14,
      color: MoveraTokens.of(context).profileMeta,
      line: 20.2,
    );
    final initials = initialsOf(initialsName);
    final performance = DriverPerformanceConfig.current;
    return Container(
      margin: const EdgeInsets.fromLTRB(23.5, 16.3, 23.5, 6.5),
      constraints: const BoxConstraints(minHeight: 76.9),
      padding: const EdgeInsets.fromLTRB(12.4, 8, 13, 8),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surface,
        borderRadius: BorderRadius.circular(9.8),
      ),
      child: Row(
        children: [
          // The circle does not grow with the text.
          MediaQuery.withNoTextScaling(
            child: photo == null
                ? CircleAvatar(
                    key: const ValueKey('profile-header-initials'),
                    radius: 26.05,
                    backgroundColor: _ground,
                    child: initials.isEmpty
                        ? const Icon(
                            Icons.person_rounded,
                            color: Colors.white,
                            size: 26,
                          )
                        : Text(
                            initials,
                            style: MoveraPageText.style(
                              19.55,
                              weight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                  )
                : CircleAvatar(
                    key: const ValueKey('profile-header-photo'),
                    radius: 26.05,
                    backgroundColor: _ground,
                    backgroundImage: MemoryImage(photo!),
                  ),
          ),
          const SizedBox(width: 11.7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KeepWordsText(
                  name,
                  textKey: const ValueKey('profile-header-name'),
                  style: MoveraPageText.style(
                    16.9,
                    color: MoveraTokens.of(context).text,
                    weight: FontWeight.w600,
                    line: 22.8,
                    spacing: -.2,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    if (performance.showRating && performance.rating != null)
                      Text(
                        '★ ${performance.ratingLabel}',
                        key: const ValueKey('profile-header-rating'),
                        semanticsLabel: performance.isSample
                            ? tr.sampleRating(performance.ratingLabel)
                            : '${tr.rating} ${performance.ratingLabel}',
                        style: small,
                      ),
                    KeepWordsText(
                      status,
                      textKey: const ValueKey('profile-header-status'),
                      style: active
                          ? small.copyWith(
                              color: MoveraTokens.of(context).success,
                              fontWeight: FontWeight.w500,
                            )
                          : small,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The grey strip between two groups.
class ProfileStrip extends StatelessWidget {
  const ProfileStrip({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 7.8,
    child: ColoredBox(color: MoveraTokens.of(context).surface),
  );
}

/// A row of Profile. Lower than [MoveraRow.thin] (46 pt, 64 with a second
/// line), as in the picture.
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.detail,
    this.detailStrong = false,
    this.reserveDetail = false,
    this.trailing,
    this.red = false,
    this.chevron = true,
  });

  final MoveraIcon icon;
  final String title;

  /// Null = shown, does nothing now (he is logging out).
  final VoidCallback? onTap;
  final String? detail;

  /// The second line is black: something is left for him to do.
  final bool detailStrong;

  /// Job 33: keeps the place of a second line that is still being read.
  final bool reserveDetail;
  final Widget? trailing;
  final bool red;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final detail = this.detail ?? '';
    final two = detail.isNotEmpty || reserveDetail;
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: two ? 63.9 : 46),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 8),
            child: Row(
              children: [
                MoveraPageIcon(
                  icon,
                  thin: true,
                  size: 24.1,
                  color: red
                      ? MoveraTokens.of(context).reasonProblem
                      : MoveraTokens.of(context).thinIcon,
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KeepWordsText(
                        title,
                        style: MoveraPageText.row.copyWith(
                          color: red
                              ? MoveraTokens.of(context).reasonProblem
                              : MoveraTokens.of(context).text,
                        ),
                      ),
                      if (two)
                        ExcludeSemantics(
                          excluding: detail.isEmpty,
                          child: KeepWordsText(
                            detail.isEmpty ? ' ' : detail,
                            style: MoveraPageText.style(
                              13.7,
                              line: 20.2,
                              weight: detailStrong
                                  ? FontWeight.w500
                                  : FontWeight.w400,
                              color: detailStrong
                                  ? MoveraTokens.of(context).text
                                  : MoveraTokens.of(context).textSecond,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 9), trailing!],
                if (chevron) ...[
                  const SizedBox(width: 9),
                  MoveraStrokeIcon.chevron(
                    color: MoveraTokens.of(context).text,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
