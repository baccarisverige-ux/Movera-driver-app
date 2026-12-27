import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_icons.dart';

/// One tile of [HomeQuickPages]: the Menu's row with its icon, words, page
/// and badge.
class HomeQuickPage {
  const HomeQuickPage({
    required this.key,
    required this.icon,
    required this.label,
    required this.onOpen,
    this.badge,
    this.badgeChanges,
  });

  final String key;
  final MoveraIcon icon;
  final String label;
  final VoidCallback onOpen;

  /// The Menu's badge (unread notifications): its words now, or null.
  final String? Function()? badge;

  /// Tells when [badge] may have changed.
  final Listenable? badgeChanges;
}

/// T18 (owner approved, APPROVED-driver-quick-pages.png): the bar's right
/// icon opens a small see-through glass window right above it with the
/// Menu's four rows as white rounded tiles. A tap outside closes it.
/// Sizes are the approved picture's px / 3.069.
abstract final class HomeQuickPages {
  static const double width = 143;
  static const double fromRight = 15;

  /// Over the bar's top edge.
  static const double aboveBar = 8;
  static const double tile = 37.6;
  static const double cell = 69;

  static Future<void> show(
    BuildContext context, {
    required List<HomeQuickPage> pages,
    required double barHeight,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.transparent,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, _, _) => Stack(
        children: [
          Positioned(
            right: fromRight,
            bottom: barHeight + aboveBar,
            child: HomeQuickPagesWindow(
              pages: [
                for (final page in pages)
                  HomeQuickPage(
                    key: page.key,
                    icon: page.icon,
                    label: page.label,
                    badge: page.badge,
                    badgeChanges: page.badgeChanges,
                    // The window goes first, then the page opens.
                    onOpen: () {
                      Navigator.of(dialogContext).pop();
                      page.onOpen();
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: ScaleTransition(
          alignment: Alignment.bottomRight,
          scale: Tween<double>(begin: .96, end: 1).animate(animation),
          child: child,
        ),
      ),
    );
  }
}

class HomeQuickPagesWindow extends StatelessWidget {
  const HomeQuickPagesWindow({super.key, required this.pages});

  final List<HomeQuickPage> pages;

  static const _radius = BorderRadius.all(Radius.circular(21));

  @override
  Widget build(BuildContext context) {
    // One label size for all tiles: a word wider than its tile (fr
    // "Programmées") makes every label a little smaller.
    final shrink = pages
        .map((page) => _Label.shrinkFor(context, page.label))
        .fold(1.0, (a, b) => a < b ? a : b);
    Widget row(Iterable<HomeQuickPage> two) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final page in two) _Tile(page, shrink: shrink)],
    );
    return Material(
      type: MaterialType.transparency,
      child: ClipRRect(
        borderRadius: _radius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: DecoratedBox(
            key: const ValueKey<String>('home-quick-pages'),
            decoration: BoxDecoration(
              borderRadius: _radius,
              color: Colors.white.withValues(alpha: .38),
              border: Border.all(
                color: Colors.white.withValues(alpha: .7),
                width: .7,
              ),
            ),
            child: SizedBox(
              width: HomeQuickPages.width,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2.5, 16.5, 2.5, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < pages.length; i += 2)
                      row(pages.skip(i).take(2)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.page, {required this.shrink});

  final HomeQuickPage page;
  final double shrink;

  @override
  Widget build(BuildContext context) {
    final badge = page.badge;
    Widget tile(String? count) => Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.all(Radius.circular(10)),
            boxShadow: [
              BoxShadow(
                color: Color(0x14142033),
                offset: Offset(0, 1.5),
                blurRadius: 4,
              ),
            ],
          ),
          child: SizedBox.square(
            dimension: HomeQuickPages.tile,
            child: Center(child: MoveraPageIcon.thin(page.icon, size: 16)),
          ),
        ),
        if (count != null)
          Positioned(
            top: -5,
            right: -7,
            child: Container(
              key: ValueKey<String>('${page.key}-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFE5453A),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: Colors.white, width: 1),
              ),
              child: Text(
                count,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ),
          ),
      ],
    );
    return Semantics(
      button: true,
      label: page.label,
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey<String>(page.key),
        behavior: HitTestBehavior.opaque,
        onTap: page.onOpen,
        child: ConstrainedBox(
          constraints: const BoxConstraints.tightFor(
            width: HomeQuickPages.cell,
          ).copyWith(minHeight: HomeQuickPages.cell),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              switch ((badge, page.badgeChanges)) {
                (null, _) => tile(null),
                (final badge?, null) => tile(badge()),
                (final badge?, final changes?) => ListenableBuilder(
                  listenable: changes,
                  builder: (_, _) => tile(badge()),
                ),
              },
              const SizedBox(height: 6),
              // A long label (fr "Historique des courses") takes a second
              // line; no word is broken.
              _Label(page.label, shrink: shrink),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {required this.shrink});

  final String text;
  final double shrink;

  static const _room = HomeQuickPages.cell - 4;

  static const _style = TextStyle(
    color: Color(0xFF1B1C20),
    fontSize: 10.5,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );

  static TextScaler _scaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

  /// 1, or less when one word of [text] is wider than the tile.
  static double shrinkFor(BuildContext context, String text) {
    var widest = 0.0;
    for (final word in text.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: _style),
        textDirection: Directionality.of(context),
        textScaler: _scaler(context),
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest > _room ? _room / widest : 1.0;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _room,
    child: Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      textScaler: _scaler(context),
      style: _style.copyWith(fontSize: _style.fontSize! * shrink),
    ),
  );
}
