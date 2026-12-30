import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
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

/// DESIGN 28 (owner approved 29 Dec 2026, quick-pages-folder-grey-fr.png):
/// the bar's right button opens a glass pop-up in the middle of the screen,
/// like an iPhone folder: half the screen wide, square, big round corners,
/// clear glass with a soft soap-bubble shine on its edge. Inside, the
/// Menu's four rows as light grey tiles, 2 by 2, black icons, black names.
/// The background is not darkened and not blurred; a touch anywhere closes
/// the whole pop-up. Sizes are the approved picture's, as parts of the
/// pop-up's width.
abstract final class HomeQuickPages {
  /// The pop-up's width as a part of the screen's width.
  static const double widthShare = .5;

  static const double radiusShare = .11;
  static const double tileShare = .252;

  /// Tile centres, left to right.
  static const List<double> columns = [.282, .718];

  /// Tile tops, top to bottom.
  static const List<double> rows = [.136, .554];

  /// From a tile's top to the middle of its name.
  static const double labelBelowTile = .316;
  static const double labelShare = .45;
  static const double fontShare = .064;
  static const double iconShare = .1;

  /// The pop-up on screen now, or null.
  static ModalRoute<Object?>? _open;

  /// DESIGN 28 (owner 29 Dec 2026): a trip offer that comes up closes the
  /// pop-up. Nothing happens when it is not open.
  static void closeOpen() {
    final route = _open;
    if (route == null || !route.isActive) return;
    if (route.isCurrent) {
      route.navigator?.pop();
    } else {
      route.navigator?.removeRoute(route);
    }
  }

  static Future<void> show(
    BuildContext context, {
    required List<HomeQuickPage> pages,
  }) {
    late final Future<void> shown;
    shown = showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.transparent,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, _, _) {
        _open = ModalRoute.of(dialogContext);
        void close() => Navigator.of(dialogContext).pop();
        return Center(
          child: HomeQuickPagesWindow(
            width: MediaQuery.sizeOf(dialogContext).width * widthShare,
            onClose: close,
            pages: [
              for (final page in pages)
                HomeQuickPage(
                  key: page.key,
                  icon: page.icon,
                  label: page.label,
                  badge: page.badge,
                  badgeChanges: page.badgeChanges,
                  // The pop-up goes first, then the page opens.
                  onOpen: () {
                    close();
                    page.onOpen();
                  },
                ),
            ],
          ),
        );
      },
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: .92, end: 1).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        ),
      ),
    );
    return shown.whenComplete(() {
      // A pop-up opened again in the meantime stays known.
      if (_open?.isActive != true) _open = null;
    });
  }
}

class HomeQuickPagesWindow extends StatelessWidget {
  const HomeQuickPagesWindow({
    super.key,
    required this.pages,
    required this.width,
    required this.onClose,
  });

  final List<HomeQuickPage> pages;
  final double width;

  /// A touch on the glass, outside the tiles.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final w = width;
    final radius = BorderRadius.all(
      Radius.circular(w * HomeQuickPages.radiusShare),
    );
    final style = _Label.styleFor(w, MoveraTokens.of(context).textBlack);
    final room = w * HomeQuickPages.labelShare;
    // One name size for all tiles: a word wider than its room makes every
    // name a little smaller.
    final shrink = pages
        .map((page) => _Label.shrinkFor(context, page.label, style, room))
        .fold(1.0, (a, b) => a < b ? a : b);
    final tile = w * HomeQuickPages.tileShare;
    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onClose,
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            // Only behind the glass: the screen around stays sharp.
            filter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
            child: DecoratedBox(
              key: const ValueKey<String>('home-quick-pages'),
              decoration: BoxDecoration(
                borderRadius: radius,
                color: Colors.white.withValues(alpha: .16),
              ),
              child: SizedBox.square(
                dimension: w,
                child: Stack(
                  children: [
                    for (final (i, page) in pages.take(4).indexed) ...[
                      Positioned(
                        left: w * HomeQuickPages.columns[i % 2] - tile / 2,
                        top: w * HomeQuickPages.rows[i ~/ 2],
                        child: _Tile(
                          page,
                          size: tile,
                          iconSize: w * HomeQuickPages.iconShare,
                        ),
                      ),
                      Positioned(
                        left: w * HomeQuickPages.columns[i % 2] - room / 2,
                        top:
                            w *
                            (HomeQuickPages.rows[i ~/ 2] +
                                HomeQuickPages.labelBelowTile),
                        child: FractionalTranslation(
                          translation: const Offset(0, -.5),
                          child: IgnorePointer(
                            child: _Label(
                              page.label,
                              style: style,
                              room: room,
                              shrink: shrink,
                            ),
                          ),
                        ),
                      ),
                    ],
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          key: const ValueKey<String>('home-quick-pages-shine'),
                          painter: HomeQuickPagesShine(
                            radius: w * HomeQuickPages.radiusShare,
                          ),
                        ),
                      ),
                    ),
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

/// The soap-bubble shine on the glass edge: a thin soft rainbow line, a
/// white rim inside it and a small light at the top left.
class HomeQuickPagesShine extends CustomPainter {
  const HomeQuickPagesShine({required this.radius});

  final double radius;

  /// Soft bubble colours, round the edge.
  static const List<Color> rainbow = [
    Color(0x99F7B8D6), // pink
    Color(0x99FAD3A8), // peach
    Color(0x99F3EDAA), // yellow
    Color(0x99B5EBCB), // mint
    Color(0x99A9DDF3), // sky
    Color(0x99C7B9F2), // lilac
    Color(0x99F7B8D6), // pink again: the circle closes
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final edge = RRect.fromRectAndRadius(
      rect.deflate(.9),
      Radius.circular(radius - .9),
    );
    canvas.drawRRect(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..shader = const SweepGradient(
          colors: rainbow,
          transform: GradientRotation(-.6),
        ).createShader(rect),
    );
    canvas.drawRRect(
      edge.deflate(1.4),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = Colors.white.withValues(alpha: .7),
    );
    // The small light at the top left corner.
    final light = Rect.fromCircle(
      center: Offset(radius, radius),
      radius: radius - 2.6,
    );
    canvas.drawArc(
      light,
      3.5,
      .9,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: .9),
    );
  }

  @override
  bool shouldRepaint(HomeQuickPagesShine old) => old.radius != radius;
}

class _Tile extends StatelessWidget {
  const _Tile(this.page, {required this.size, required this.iconSize});

  final HomeQuickPage page;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    final badge = page.badge;
    Widget tile(String? count) => Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          key: ValueKey<String>('${page.key}-tile'),
          decoration: BoxDecoration(
            color: k.tile,
            borderRadius: BorderRadius.all(Radius.circular(size * .22)),
          ),
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: MoveraPageIcon.thin(
                page.icon,
                size: iconSize,
                color: k.textBlack,
              ),
            ),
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
                color: k.badge,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: k.surfaceRaised, width: 1),
              ),
              child: Text(
                count,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: k.onBrand,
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
        child: switch ((badge, page.badgeChanges)) {
          (null, _) => tile(null),
          (final badge?, null) => tile(badge()),
          (final badge?, final changes?) => ListenableBuilder(
            listenable: changes,
            builder: (_, _) => tile(badge()),
          ),
        },
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(
    this.text, {
    required this.style,
    required this.room,
    required this.shrink,
  });

  final String text;
  final TextStyle style;
  final double room;
  final double shrink;

  static TextStyle styleFor(double width, Color colour) => TextStyle(
    color: colour,
    fontSize: width * HomeQuickPages.fontShare,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );

  static TextScaler _scaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

  /// 1, or less when one word of [text] is wider than [room].
  static double shrinkFor(
    BuildContext context,
    String text,
    TextStyle style,
    double room,
  ) {
    var widest = 0.0;
    for (final word in text.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: _scaler(context),
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest > room ? room / widest : 1.0;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: room,
    child: Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      textScaler: _scaler(context),
      style: style.copyWith(fontSize: style.fontSize! * shrink),
    ),
  );
}
