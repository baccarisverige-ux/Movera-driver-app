import 'package:flutter/material.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The white top of the Radar list: back, the green dot with "Live", the
/// number of offers and, only when new trips wait, "2 new".
class RadarListHeader extends StatelessWidget {
  const RadarListHeader({
    super.key,
    required this.count,
    required this.onBack,
    this.fresh,
    this.onRefresh,
    this.banners = const [],
  });

  final int count;
  final VoidCallback onBack;

  /// The words of the refresh button; null when nothing waits.
  final String? fresh;
  final VoidCallback? onRefresh;

  /// "On your way" lines under it.
  final List<Widget> banners;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      boxShadow: [
        BoxShadow(color: MoveraPageColors.headerLine, spreadRadius: 1.3),
      ],
    ),
    child: Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 3.4),
            _titleRow(),
            _countRow(),
            ...banners,
          ],
        ),
      ),
    ),
  );

  Widget _titleRow() => Row(
    children: [
      SizedBox(
        width: 52,
        child: IconButton(
          tooltip: tr.back,
          padding: const EdgeInsets.only(left: 3, top: 3),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: onBack,
          icon: const MoveraStrokeIcon(
            MoveraStroke.back,
            size: 21.5,
            color: MoveraPageColors.ink,
          ),
        ),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const RadarLivePulse(),
              const SizedBox(width: 1),
              Flexible(
                child: Semantics(
                  header: true,
                  child: KeepWordsText(tr.rrLive, style: MoveraPageText.title),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(width: 52),
    ],
  );

  /// The number and the button, under each other when they do not fit.
  Widget _countRow() => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 9, bottom: 16),
            child: Text(
              tr.rrOffersCount(count),
              key: const ValueKey<String>('radar-live-count'),
              style: MoveraPageText.style(
                15,
                weight: FontWeight.w500,
                color: const Color(0xFF55585F),
                line: 19,
                spacing: -.2,
              ),
            ),
          ),
          if (fresh case final words?) _refresh(words),
        ],
      ),
    ),
  );

  Widget _refresh(String words) => Semantics(
    button: true,
    label: words,
    excludeSemantics: true,
    onTap: onRefresh,
    child: GestureDetector(
      key: const ValueKey<String>('radar-refresh-new'),
      behavior: HitTestBehavior.opaque,
      onTap: onRefresh,
      // 28 pt drawn, 44 pt to touch.
      child: Padding(
        padding: const EdgeInsets.only(top: 4.6, bottom: 11.4),
        child: Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 10.4, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F3F8),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MoveraPageIcon(MoveraIcon.refresh, size: 15, color: _blue),
              const SizedBox(width: 4.6),
              Flexible(
                child: Text(
                  words,
                  style: MoveraPageText.style(
                    14.67,
                    weight: FontWeight.w700,
                    color: _blue,
                    spacing: -.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// A touch darker than drawn (#0A73E0 reads 4.2:1 on the pale pill,
  /// under 4.5).
  static const _blue = Color(0xFF096AD0);
}

/// "On your way" and what the trips head toward, under the number.
class RadarListWay extends StatelessWidget {
  const RadarListWay(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: MoveraPageColors.separator)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.8, vertical: 10),
      child: Row(
        children: [
          SvgPicture.asset(
            AppAssets.offerOnYourWay,
            width: 24,
            height: 24,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KeepWordsText(tr.onYourWay, style: MoveraPageText.row),
                KeepWordsText(text, style: MoveraPageText.second),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The list while no trip is near.
class RadarListEmpty extends StatelessWidget {
  const RadarListEmpty({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.radar_rounded,
            color: MoveraPageColors.icon,
            size: 32,
          ),
          const SizedBox(height: 12),
          KeepWordsText(
            tr.rrScanningNearby,
            textAlign: TextAlign.center,
            style: MoveraPageText.heading,
          ),
          const SizedBox(height: 6),
          KeepWordsText(
            tr.rrNewTripsAppear,
            textAlign: TextAlign.center,
            style: MoveraPageText.notice,
          ),
        ],
      ),
    ),
  );
}

enum RadarListNoticeKind { matching, success, error }

/// The notice over the top of the list: what happens with a Match.
class RadarListNotice extends StatelessWidget {
  const RadarListNotice({
    super.key,
    required this.kind,
    required this.title,
    required this.message,
  });

  final RadarListNoticeKind kind;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      boxShadow: [
        BoxShadow(
          color: Color(0x4D282C38),
          offset: Offset(0, 2),
          blurRadius: 16.3,
          spreadRadius: 3.3,
        ),
      ],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: SafeArea(
        bottom: false,
        // Covers the whole top of the list, number and button too.
        child: Container(
          constraints: const BoxConstraints(minHeight: 97),
          padding: const EdgeInsets.fromLTRB(15.8, 12, 15.8, 14),
          child: Row(
            children: [
              SizedBox.square(dimension: 27.4, child: Center(child: _icon())),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    KeepWordsText(title, style: MoveraPageText.row),
                    const SizedBox(height: 2),
                    KeepWordsText(message, style: MoveraPageText.second),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _icon() => switch (kind) {
    RadarListNoticeKind.matching => const SizedBox.square(
      dimension: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2.4,
        color: MoveraPageColors.blue,
      ),
    ),
    RadarListNoticeKind.success => const MoveraPageIcon(
      MoveraIcon.checkCircle,
      color: MoveraPageColors.green,
    ),
    RadarListNoticeKind.error => const MoveraPageIcon(
      MoveraIcon.closeCircle,
      color: MoveraPageColors.red,
    ),
  };
}

/// The green dot beside "Live": its ring grows and fades, again and again;
/// still with reduced motion.
class RadarLivePulse extends StatefulWidget {
  const RadarLivePulse({super.key});

  @override
  State<RadarLivePulse> createState() => _RadarLivePulseState();
}

class _RadarLivePulseState extends State<RadarLivePulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave
        ..stop()
        ..value = 0;
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  Widget _circle(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );

  @override
  Widget build(BuildContext context) => SizedBox.square(
    key: const ValueKey<String>('radar-live-dot'),
    dimension: 20,
    child: AnimatedBuilder(
      animation: _wave,
      builder: (context, _) {
        final k = _wave.value;
        final grown = 1 - (1 - k) * (1 - k);
        return Stack(
          alignment: Alignment.center,
          children: [
            _circle(13.7, const Color(0xFFD5EBDD)),
            _circle(
              7.8 + 12 * grown,
              MoveraPageColors.green.withValues(alpha: .32 * (1 - k)),
            ),
            _circle(7.8, MoveraPageColors.green),
          ],
        );
      },
    ),
  );
}
