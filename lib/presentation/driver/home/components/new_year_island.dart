part of 'digital_island.dart';

// New Year design (owner 29 Dec 2026, Rules plan/NEW-YEAR-DESIGN.md designs 1
// to 18): the white island's messages and money faces.

/// Sizes and colours of the white island's New Year faces.
abstract final class NoticeLook {
  /// Designs 2 to 18: the icon 19, the words 13.5 semi-bold in the ink.
  static const double icon = 19;
  static const double gap = HomeIslandLook.gap;
  static const TextStyle words = TextStyle(
    color: HomeIslandLook.ink,
    fontSize: 13.5,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// Designs 4, 11, 12 and 17: as today, the icon 23.4 and the words 16.6
  /// bold (semi-bold for design 11), smaller when the island is too narrow.
  static const double keptIcon = HomeIslandLook.icon;
  static TextStyle kept(BuildContext context, {bool semiBold = false}) =>
      HomeIslandLook.wordsOf(
        context,
      ).copyWith(fontWeight: semiBold ? FontWeight.w600 : FontWeight.w700);

  /// The island is 12 % longer than what it holds (designs 2, 6, 18).
  static const double longer = 1.12;

  /// Free room at each end before the 12 %: a fitted island (design 18) and
  /// a text-fit island with dots (designs 2, 3 and 6).
  static const double fittedEnds = 11.16;
  static const double textFitEnds = 19.8;

  /// Designs 2, 3 and 6: the words a little to the left of centre.
  static const double toTheLeft = 5;

  /// Designs 11, 12 and 18: the reversed islands.
  static const Color red = Color(0xFFFF5A4E);
  static const Color green = Color(0xFF17A25B);

  /// Design 6: the radar in the Go button blue. Design 29 (owner
  /// 2026-12-29) makes the "Recherche en cours" radar [radarGreen].
  static const Color goBlue = Color(0xFF3470DB);

  /// Design 29: the island radar in the green #22C55E of the "ON" text.
  static const Color radarGreen = Color(0xFF22C55E);

  /// Designs 2 and 6: three dots on the words' bottom line, a little to the
  /// right of the last letter, a little space between them.
  static const double dot = 3.4;
  static const double dotGap = 4;
  static const double dotsLead = 7.4;
  static const double dotsWidth = dotsLead + 3 * dot + 2 * dotGap;

  /// Designs 7, 8 and 13: the small line under the last letter.
  static const double lineWidth = 8;
  static const double lineThick = 2;
  static const double lineBelow = 3.3;

  /// Design 1: the rider cancelled, its icon 7.8 from the island's end.
  static const double cancelledIcon = 21;
  static const double cancelledStart = 7.8;
  static const TextStyle cancelledWords = TextStyle(
    color: HomeIslandLook.ink,
    fontSize: 8,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const Color feeGreen = Color(0xFF22A447);

  /// Dark mode G3: the styles as drawn, white island as today or dark
  /// with HomeIslandLook.darkWithApp (PROPOSAL; the fee green lifted).
  static TextStyle wordsIn(BuildContext c) =>
      words.copyWith(color: HomeIslandLook.inkOf(c));
  static TextStyle cancelledWordsIn(BuildContext c) =>
      cancelledWords.copyWith(color: HomeIslandLook.inkOf(c));
  static TextStyle feeIn(BuildContext c) => fee.copyWith(
    color: HomeIslandLook.pick(c, feeGreen, MoveraTokens.dark.islandFee),
  );
  static const TextStyle fee = TextStyle(
    color: feeGreen,
    fontSize: 11.6,
    height: 1.1,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// "Accepting…" without its "…": the island draws its own dots.
  static String withoutDots(String text) =>
      text.replaceFirst(RegExp(r'\s*(…|\.\.\.)\s*$'), '');

  /// The words a message shows.
  static String wordsOf(IslandMessage message) =>
      message.look == IslandLook.accepting
      ? withoutDots(message.title)
      : message.title;

  static bool _big(IslandMessage message) =>
      message.look == IslandLook.kept || message.width != null;

  static double _textWidth(BuildContext context, String text, TextStyle s) =>
      HomeIslandLook.widthOf(context, TextSpan(text: text, style: s));

  /// Design 18: icon, gap and words, the island fitted to them.
  static double fitted(BuildContext context, String text, {double? iconSize}) =>
      longer *
      ((iconSize ?? icon) +
          gap +
          _textWidth(context, text, words) +
          2 * fittedEnds);

  /// Designs 2 and 6: text-fit, then 12 % longer; the dots fit inside.
  static double textFit(BuildContext context, String text) =>
      longer *
      (icon +
          gap +
          _textWidth(context, withoutDots(text), words) +
          2 * textFitEnds);

  /// Design 6: the "Finding trips" island.
  static double searchingWidth(BuildContext context, String title) =>
      textFit(context, title);

  /// The island's width for [message] (before the widest it may be).
  static double widthFor(BuildContext context, IslandMessage message) {
    if (_big(message)) {
      return message.width ?? HomeIslandLook.messageWidth;
    }
    switch (message.look) {
      case IslandLook.accepting:
        return textFit(context, message.title);
      case IslandLook.accepted:
        // Design 3: exactly as wide as the accepting island; wider only
        // where its own words would not fit in it (another language).
        return math.max(
          textFit(context, tr.offerAccepting),
          icon +
              gap +
              _textWidth(context, message.title, words) +
              2 * HomeIslandLook.ends,
        );
      case IslandLook.riderCancelled:
        final detail = message.detail;
        if (detail == null) {
          return fitted(context, message.title, iconSize: cancelledIcon);
        }
        final text = math.max(
          _textWidth(context, message.title, cancelledWords),
          _textWidth(context, detail, fee),
        );
        return longer * (cancelledIcon + gap + text + 2 * fittedEnds);
      case IslandLook.fitted:
      case IslandLook.kept:
      case IslandLook.reversedRed:
      case IslandLook.reversedGreen:
        return fitted(context, message.title);
    }
  }

  /// The island's colour behind [message]: red or green when reversed.
  static Color? fillOf(IslandMessage message) => switch (message.look) {
    IslandLook.reversedRed => red,
    IslandLook.reversedGreen => green,
    _ => null,
  };
}

/// The icon of a message on the white island: the owner's round icons,
/// recoloured or reversed where a design says so.
class NoticeIcon extends StatelessWidget {
  const NoticeIcon({super.key, required this.message, required this.size});

  final IslandMessage message;
  final double size;

  /// A white circle with the island's colour inside ([fill]): the owner's
  /// icon whose circle has blue value [circleBlue] turned inside out.
  static ColorFilter reversed(Color fill, int circleBlue) {
    double row(double c) => (255 - c) / (255 - circleBlue);
    List<double> channel(double c) => [0, 0, -row(c), 0, c + 255 * row(c)];
    return ColorFilter.matrix(<double>[
      ...channel(fill.r * 255),
      ...channel(fill.g * 255),
      ...channel(fill.b * 255),
      0, 0, 0, 1, 0, //
    ]);
  }

  /// The owner's blue info icon in [color]: the circle takes the colour, the
  /// white "i" stays white (design 8).
  static ColorFilter recoloured(Color color, {int circleRed = 42}) {
    List<double> channel(double c) {
      final k = (255 - c) / (255 - circleRed);
      return [k, 0, 0, 0, c - circleRed * k];
    }

    return ColorFilter.matrix(<double>[
      ...channel(color.r * 255),
      ...channel(color.g * 255),
      ...channel(color.b * 255),
      0, 0, 0, 1, 0, //
    ]);
  }

  @override
  Widget build(BuildContext context) {
    Widget picture(String asset) => Image.asset(
      asset,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
    switch (message.look) {
      case IslandLook.accepted:
        return picture(AppAssets.islandMatched);
      case IslandLook.riderCancelled:
        return picture(AppAssets.islandRiderCancelled);
      case IslandLook.reversedRed:
        return ColorFiltered(
          key: const ValueKey<String>('island-icon-reversed'),
          colorFilter: reversed(NoticeLook.red, 47),
          child: picture(AppAssets.islandProblem),
        );
      case IslandLook.reversedGreen:
        return ColorFiltered(
          key: const ValueKey<String>('island-icon-reversed'),
          colorFilter: reversed(NoticeLook.green, 90),
          child: picture(AppAssets.islandGood),
        );
      case IslandLook.fitted:
      case IslandLook.accepting:
      case IslandLook.kept:
        final color = message.iconColor;
        final asset = HomeIslandLook.pictureOf(message);
        if (color == null) return picture(asset);
        return ColorFiltered(
          key: const ValueKey<String>('island-icon-recoloured'),
          colorFilter: recoloured(Color(color)),
          child: picture(asset),
        );
    }
  }
}

/// A message on the white island in the New Year design: the icon and a
/// few words, centred; dots, a small line or a second line where the design
/// has them.
class IslandNoticeFace extends StatefulWidget {
  const IslandNoticeFace({super.key, required this.message});

  final IslandMessage message;

  @override
  State<IslandNoticeFace> createState() => _IslandNoticeFaceState();
}

class _IslandNoticeFaceState extends State<IslandNoticeFace>
    with SingleTickerProviderStateMixin {
  /// Design 2: the dots jump one after the other until the answer comes.
  late final AnimationController _jump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  bool get _dots => widget.message.look == IslandLook.accepting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_dots || MediaQuery.disableAnimationsOf(context)) {
      _jump.stop();
    } else if (!_jump.isAnimating) {
      _jump.repeat();
    }
  }

  @override
  void dispose() {
    _jump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    if (message.look == IslandLook.riderCancelled && message.detail != null) {
      return _cancelled(message);
    }
    final big = NoticeLook._big(message);
    final reversed = NoticeLook.fillOf(message) != null;
    var style = big
        ? NoticeLook.kept(context, semiBold: message.semiBold)
        : NoticeLook.wordsIn(context);
    if (reversed) style = style.copyWith(color: Colors.white);
    final size = big
        ? NoticeLook.keptIcon
        : message.look == IslandLook.riderCancelled
        ? NoticeLook.cancelledIcon
        : NoticeLook.icon;
    final line = message.underline;
    if (big) {
      // Designs 4, 11, 12 and 17 (as today): the icon keeps its size, only
      // the words get smaller when the island is too narrow for them.
      return Semantics(
        label: message.title,
        excludeSemantics: true,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NoticeIcon(message: message, size: size),
              const SizedBox(width: NoticeLook.gap),
              Flexible(
                child: IslandWords(
                  NoticeLook.wordsOf(message),
                  style: style,
                  underline: line == null ? null : Color(line),
                  oneLineMin: 9,
                ),
              ),
            ],
          ),
        ),
      );
    }
    Widget row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NoticeIcon(message: message, size: size),
        const SizedBox(width: NoticeLook.gap),
        Flexible(
          child: IslandWords(
            NoticeLook.wordsOf(message),
            style: style,
            underline: line == null ? null : Color(line),
            dots: _dots ? _jump : null,
          ),
        ),
      ],
    );
    if (message.look == IslandLook.accepting ||
        message.look == IslandLook.accepted) {
      row = Transform.translate(
        offset: const Offset(-NoticeLook.toTheLeft, 0),
        child: row,
      );
    }
    return Semantics(
      label: message.title,
      excludeSemantics: true,
      child: Center(child: row),
    );
  }

  /// Design 1 view 4: the red icon, "Rider cancelled" and the fee in green.
  Widget _cancelled(IslandMessage message) {
    final detail = message.detail!;
    // island-approved-4-white-fr.png: the icon close to the left end, the
    // words after it, the free room on the right.
    return Semantics(
      label: '${message.title} $detail',
      excludeSemantics: true,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Transform.translate(
          offset: const Offset(
            NoticeLook.cancelledStart - HomeIslandLook.ends,
            0,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                NoticeIcon(message: message, size: NoticeLook.cancelledIcon),
                const SizedBox(width: NoticeLook.gap),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.title,
                      maxLines: 1,
                      style: NoticeLook.cancelledWordsIn(context),
                    ),
                    const SizedBox(height: 2),
                    IslandMoney(
                      detail,
                      key: const ValueKey<String>('island-cancel-fee'),
                      style: NoticeLook.feeIn(context),
                      unitStyle: NoticeLook.feeIn(
                        context,
                      ).copyWith(fontSize: 8),
                      unitDrop: 3.2,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One line of an island's words; with [underline] a small line under the
/// last letter (designs 7, 8, 13), with [dots] three dots that jump on the
/// words' bottom line (designs 2, 6).
class IslandWords extends StatelessWidget {
  const IslandWords(
    this.text, {
    super.key,
    required this.style,
    this.underline,
    this.dots,
    this.oneLineMin = _oneLine,
  });

  final String text;
  final TextStyle style;
  final Color? underline;

  /// The smallest one line before two lines (designs 11 and 12 keep one
  /// small line, as in island-hold-red-fr.png).
  final double oneLineMin;

  /// The dots' loop, 0 to 1; null: no dots.
  final Animation<double>? dots;

  /// One line never gets smaller than this while two lines can do better
  /// (as before the New Year design: always whole, never cut off).
  static const double _oneLine = 12;
  static const double _twoLines = 12 * 1.1;
  static const double _smallest = 7;

  /// One line at the normal size (the system's text size included) when it
  /// fits [room]; then a little smaller; then two lines at the largest size
  /// that fits the island.
  (int, TextStyle) _fit(BuildContext context, double room) {
    final base = DefaultTextStyle.of(context).style;
    final normal = MediaQuery.textScalerOf(
      context,
    ).scale(style.fontSize ?? NoticeLook.words.fontSize!);
    if (!room.isFinite) return (1, style.copyWith(fontSize: normal));
    bool fits(TextStyle s, int lines) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(s)),
        textDirection: Directionality.of(context),
        maxLines: lines,
      )..layout(maxWidth: math.max(0, room));
      final ok =
          !painter.didExceedMaxLines &&
          painter.height <= HomeIslandLook.height - 2;
      painter.dispose();
      return ok;
    }

    for (var size = normal; size >= oneLineMin; size -= 0.5) {
      final one = style.copyWith(fontSize: size);
      if (fits(one, 1)) return (1, one);
    }
    var two = style.copyWith(fontSize: _twoLines, height: 1.15);
    for (var size = _twoLines; size >= _smallest; size -= 0.5) {
      two = two.copyWith(fontSize: size);
      if (fits(two, 2)) break;
    }
    return (2, two);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final dots = this.dots;
      final room =
          constraints.maxWidth - (dots == null ? 0 : NoticeLook.dotsWidth);
      final (lines, fitted) = _fit(context, room);
      final words = Text(
        text,
        key: const ValueKey<String>('island-words'),
        maxLines: lines,
        softWrap: lines > 1,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        // The size already follows the system's text size.
        textScaler: TextScaler.noScaling,
        style: fitted,
      );
      final line = underline;
      if (lines > 1 || (line == null && dots == null)) return words;
      return CustomPaint(
        key: ValueKey<String>(dots != null ? 'island-dots' : 'island-line'),
        foregroundPainter: _WordsMarksPainter(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(fitted),
          scaler: TextScaler.noScaling,
          direction: Directionality.of(context),
          underline: line,
          dots: dots,
          still: MediaQuery.disableAnimationsOf(context),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            right: dots == null ? 0 : NoticeLook.dotsWidth,
          ),
          child: words,
        ),
      );
    },
  );
}

class _WordsMarksPainter extends CustomPainter {
  _WordsMarksPainter({
    required this.text,
    required this.style,
    required this.scaler,
    required this.direction,
    this.underline,
    this.dots,
    this.still = false,
  }) : super(repaint: dots);

  final String text;
  final TextStyle style;
  final TextScaler scaler;
  final TextDirection direction;
  final Color? underline;
  final Animation<double>? dots;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final baseline = painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final line = underline;
    if (line != null && text.isNotEmpty) {
      final chars = text.characters;
      final start = text.length - chars.last.length;
      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: text.length),
      );
      if (boxes.isNotEmpty) {
        final box = boxes.last;
        final middle = (box.left + box.right) / 2;
        final top = baseline + NoticeLook.lineBelow - NoticeLook.lineThick / 2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              middle - NoticeLook.lineWidth / 2,
              top,
              NoticeLook.lineWidth,
              NoticeLook.lineThick,
            ),
            const Radius.circular(NoticeLook.lineThick / 2),
          ),
          Paint()..color = line,
        );
      }
    }
    final loop = dots;
    if (loop != null) {
      final paint = Paint()..color = style.color ?? HomeIslandLook.ink;
      const r = NoticeLook.dot / 2;
      for (var i = 0; i < 3; i++) {
        final x =
            painter.width +
            NoticeLook.dotsLead +
            r +
            i * (NoticeLook.dot + NoticeLook.dotGap);
        canvas.drawCircle(
          Offset(x, baseline - r - lift(still ? 0 : loop.value, i)),
          r,
          paint,
        );
      }
    }
    painter.dispose();
  }

  /// How high dot [i] jumps at [t] of the loop: one after the other, then a
  /// short rest.
  static double lift(double t, int i) {
    final phase = (t - i * 0.16) % 1.0;
    if (phase >= 0.36) return 0;
    return 3 * math.sin(phase / 0.36 * math.pi);
  }

  @override
  bool shouldRepaint(_WordsMarksPainter old) =>
      old.text != text ||
      old.style != style ||
      old.underline != underline ||
      old.dots != dots ||
      old.still != still ||
      old.scaler != scaler;
}

/// Design 6: the searching radar, a shiny dot with one circle around it in
/// the Go button blue; the dot grows and shrinks very slightly and a thin
/// circle comes out of it, grows and fades, softly.
class IslandRadarIcon extends StatefulWidget {
  const IslandRadarIcon({super.key, this.size = NoticeLook.icon});

  final double size;

  @override
  State<IslandRadarIcon> createState() => _IslandRadarIconState();
}

class _IslandRadarIconState extends State<IslandRadarIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey<String>('island-finding-lamp'),
    size: Size.square(widget.size),
    painter: _RadarIconPainter(_pulse),
  );
}

class _RadarIconPainter extends CustomPainter {
  _RadarIconPainter(this.pulse) : super(repaint: pulse);

  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final t = pulse.value;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    // Design 29: green, the animation exactly as before.
    const green = NoticeLook.radarGreen;
    // The soft circle: from the edge, 30 % larger, fading out.
    final wave = Curves.easeOut.transform(t);
    canvas.drawCircle(
      c,
      r * (1 + 0.3 * wave),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = green.withValues(alpha: 0.32 * (1 - wave)),
    );
    // The icon (icon-searching-radar-blue-approved.png, design 29 green):
    // a green disc, a white ring, a green dot that breathes very slightly.
    canvas.drawCircle(c, r, Paint()..color = green);
    canvas.drawCircle(c, r * 0.645, Paint()..color = Colors.white);
    final breath = 1 + 0.04 * math.sin(t * 2 * math.pi);
    canvas.drawCircle(c, r * 0.496 * breath, Paint()..color = green);
  }

  @override
  bool shouldRepaint(_RadarIconPainter old) => old.pulse != pulse;
}

/// An amount with its currency raised after it ("100,06 €"): design 1.
/// [underlined]: a short green line under the currency, level with the
/// amount's bottom.
class IslandMoney extends StatelessWidget {
  const IslandMoney(
    this.label, {
    super.key,
    required this.style,
    required this.unitStyle,
    this.underlined = false,
    this.unitDrop = 0,
  });

  final String label;
  final TextStyle style;
  final TextStyle unitStyle;
  final bool underlined;

  /// How far the raised currency sits under the amount's top.
  final double unitDrop;

  /// Design 1: the green line under the currency.
  static const Color line = Color(0xFF22A447);
  static const double lineThick = 1.4;

  /// "100,06 €" → ("100,06", "€"); "+45 kr" → ("+45", "kr"); a label with
  /// no known symbol keeps all its words.
  static (String, String) split(String label) {
    final text = label.trim();
    for (final entry in Money.symbols.entries) {
      for (final symbol in {entry.value, entry.key}) {
        if (symbol.isNotEmpty && text.endsWith(symbol)) {
          return (
            text.substring(0, text.length - symbol.length).trimRight(),
            entry.value,
          );
        }
      }
    }
    return (text, '');
  }

  @override
  Widget build(BuildContext context) {
    final (amount, unit) = split(label);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(amount, maxLines: 1, softWrap: false, style: style),
        if (unit.isNotEmpty) ...[
          SizedBox(width: (style.fontSize ?? 14) * 0.25),
          Padding(
            padding: EdgeInsets.only(top: unitDrop),
            child: IslandUnit(unit, style: unitStyle, underlined: underlined),
          ),
        ],
      ],
    );
  }
}

/// The raised currency of an island amount, with its green line (design 1).
class IslandUnit extends StatelessWidget {
  const IslandUnit(
    this.unit, {
    super.key,
    required this.style,
    this.underlined = false,
    this.lineTop,
  });

  final String unit;
  final TextStyle style;
  final bool underlined;

  /// Where the line sits under the top of the currency.
  final double? lineTop;

  @override
  Widget build(BuildContext context) {
    final text = Text(unit, maxLines: 1, softWrap: false, style: style);
    if (!underlined) return text;
    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          text,
          SizedBox(height: lineTop ?? 0),
          Container(
            key: const ValueKey<String>('island-unit-line'),
            height: IslandMoney.lineThick,
            decoration: BoxDecoration(
              color: IslandMoney.line,
              borderRadius: BorderRadius.circular(IslandMoney.lineThick / 2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Design 1 (owner 29 Dec 2026): the island's money faces. A small grey
/// label ("LAST TRIP", "TODAY"), the big amount with its raised currency
/// and a green line under it, or "•••• €" when hidden; the eye button on the
/// right says whether the money shows.
class IslandMoneyFace extends StatelessWidget {
  const IslandMoneyFace({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.islandWidth,
    this.hidden = false,
    this.onEye,
  });

  final String label;

  /// ny-eye-fix (owner, TestFlight 118): the eye's own tap: shows the
  /// money while hidden, hides it while shown. Null: the eye only paints.
  final VoidCallback? onEye;

  /// The amount ("100,06 €"); ignored while [hidden].
  final String value;

  /// The currency shown after the hidden dots.
  final String unit;
  final double islandWidth;
  final bool hidden;

  /// Design 1 (island-approved-4-white-fr.png, 39.3 high).
  static const double width = 152;
  static const double start = 16.7;
  static const double eye = 28.3;
  static const double eyeEnd = 5.5;
  static const Color eyeFill = Color(0xFFF3F4F6);
  static const Color eyeInk = Color(0xFF5A5C64);

  /// The eye's touch area: the island's full height and this wide from its
  /// right end, so a finger on the eye never lands on the island's cycle.
  static const double eyeTouch = 44;
  static const double labelTop = 8;
  static const double amountTop = 16;
  static const TextStyle labelStyle = TextStyle(
    color: Color(0xFF8F9197),
    fontSize: 6.6,
    height: 1,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.75,
  );
  static const TextStyle amountStyle = TextStyle(
    color: Color(0xFF111111),
    fontSize: 17.5,
    height: 1,
    fontWeight: FontWeight.w700,
    letterSpacing: -1,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Dark mode G3: as drawn (see HomeIslandLook.darkWithApp). "LAST
  /// TRIP" is [labelStyle].
  static TextStyle labelIn(BuildContext c) => labelStyle.copyWith(
    color: HomeIslandLook.pick(
      c,
      labelStyle.color!,
      MoveraTokens.dark.textMuted,
    ),
  );
  static TextStyle amountIn(BuildContext c) => amountStyle.copyWith(
    color: HomeIslandLook.pick(c, amountStyle.color!, MoveraTokens.dark.text),
  );
  static TextStyle unitIn(BuildContext c) => unitStyle.copyWith(
    color: HomeIslandLook.pick(
      c,
      unitStyle.color!,
      MoveraTokens.dark.textSecond,
    ),
  );

  static const TextStyle unitStyle = TextStyle(
    color: Color(0xFF6E7178),
    fontSize: 11.5,
    height: 1,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const double hiddenDot = 5.5;
  static const double hiddenPitch = 9.4;

  /// What the face says, read out by a screen reader: "•••• €" while
  /// hidden, else the amount ("100,06 €").
  String get spoken => hidden ? (unit.isEmpty ? '••••' : '•••• $unit') : value;

  @override
  Widget build(BuildContext context) {
    final Widget money;
    if (hidden) {
      money = Row(
        key: const ValueKey<String>('island-money-hidden'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 4; i++)
            Padding(
              padding: EdgeInsets.only(
                right: i < 3 ? hiddenPitch - hiddenDot : 0,
                bottom: 3.6,
              ),
              child: Container(
                width: hiddenDot,
                height: hiddenDot,
                decoration: BoxDecoration(
                  color: amountIn(context).color,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          if (unit.isNotEmpty) ...[
            const SizedBox(width: 6.5),
            IslandUnit(
              unit,
              style: unitIn(context),
              underlined: true,
              lineTop: 1.5,
            ),
          ],
        ],
      );
    } else {
      final (amount, own) = IslandMoney.split(value);
      money = Row(
        key: const ValueKey<String>('island-money-amount'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(amount, maxLines: 1, softWrap: false, style: amountIn(context)),
          if (own.isNotEmpty) ...[
            const SizedBox(width: 4.8),
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: IslandUnit(
                own,
                style: unitIn(context),
                underlined: true,
                lineTop: 2.4,
              ),
            ),
          ],
        ],
      );
    }
    return Semantics(
      label: '$label $spoken',
      excludeSemantics: true,
      child: _laidOut(context, money),
    );
  }

  Widget _laidOut(BuildContext context, Widget money) {
    return OverflowBox(
      minWidth: islandWidth,
      maxWidth: islandWidth,
      minHeight: HomeIslandLook.height,
      maxHeight: HomeIslandLook.height,
      child: SizedBox(
        width: islandWidth,
        height: HomeIslandLook.height,
        child: Stack(
          children: [
            Positioned(
              left: start,
              top: labelTop,
              right: eye + eyeEnd + 4,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: labelIn(context),
              ),
            ),
            Positioned(
              left: start,
              top: amountTop,
              right: eye + eyeEnd + 4,
              child: Align(
                alignment: Alignment.topLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: money,
                ),
              ),
            ),
            Positioned(
              right: eyeEnd,
              top: (HomeIslandLook.height - eye) / 2,
              child: Container(
                key: const ValueKey<String>('island-eye'),
                width: eye,
                height: eye,
                decoration: BoxDecoration(
                  color: HomeIslandLook.pick(
                    context,
                    eyeFill,
                    MoveraTokens.dark.greyButton,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hidden
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: 14.5,
                  color: HomeIslandLook.pick(
                    context,
                    eyeInk,
                    MoveraTokens.dark.textSoft,
                  ),
                ),
              ),
            ),
            // Above the eye, invisible: it takes the eye's taps before the
            // island's InkWell (the eye alone was only paint).
            if (onEye != null)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: eyeTouch,
                child: GestureDetector(
                  key: const ValueKey<String>('island-eye-touch'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onEye,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
