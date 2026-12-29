import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// T18 (owner approved 27 Dec, APPROVED-driver-home.png): Home's radar is a
/// blue round button half over the flat white bar. Offline it says "Go";
/// online "ON" with a slow soft light turning around its edge; online with
/// the sheet up a red button with "OFF" and a white stop hand. Sizes are
/// the approved picture's px / 3.069.
///
/// New Year designs (owner approved 29 Dec 2026, plan/NEW-YEAR-DESIGN.md):
/// 19 (+ update) going online, 21 + 26 the red button, 29 the green
/// "ON" (it removes design 20's green dot),
/// 22 + 25 going offline with the sheet up, 27 the sound timing. The light
/// turning around the edge while online (the radar's own animation) is
/// today's, sheet up or down (owner's RULE).
abstract final class HomeGoLook {
  static const Color blue = Color(0xFF3573D5);

  /// The thin inner ring (approved picture: #DEE2E8).
  static const Color ring = Color(0xFFDEE2E8);

  static const double size = 76.9;
  static const double ringSize = 59.3;
  static const double ringStroke = 0.7;

  /// The button's middle is this far under the bar's top edge.
  static const double belowBarTop = 14;

  /// One turn of the light around the edge.
  static const Duration turn = Duration(milliseconds: 3600);

  /// Design 19: "Go" 18.5 and "ON" 17, both very slightly higher than the
  /// middle (go-online-anim10-fr.gif: 1 pt).
  static const double goFont = 18.5;
  static const double onFont = 17;
  static const double lift = 1;

  /// Design 19: on the tap "Go" rises a little and fades out softly.
  static const Duration wordOut = Duration(milliseconds: 600);
  static const double wordRise = 6;

  /// Design 19 update: the soft white light goes once around the thin
  /// circle, at the same time as the small loading circle.
  static const Duration lightOnce = Duration(milliseconds: 1800);

  /// Going online, from the tap until "ON" may show: "Go" leaves, then the
  /// light goes once around. A slower go-online call keeps the loading
  /// circle turning until it answers.
  static const Duration charge = Duration(milliseconds: 2400);

  /// Design 19: "ON" comes down softly into place.
  static const Duration wordIn = Duration(milliseconds: 550);
  static const double wordDrop = 5;

  /// The small thin white loading circle in the middle.
  static const double spinner = 15;
  static const double spinnerStroke = 1.6;

  /// Design 29 (on-green-ai11-fr.png): "ON" flat solid green #22C55E with
  /// a thin clean white outline (1.5 outside the letters), sharp, no
  /// shadow. 14, so the word is 60 px wide on the 1206 px screenshot as
  /// in the design, and very slightly above the middle (9 px = 3 pt).
  /// Design 20's green dot is removed.
  static const Color onGreen = Color(0xFF22C55E);
  static const double onOutline = 1.5;
  static const double onGreenFont = 14;
  static const double onLift = 3;

  /// Design 26 (sheet-open-red-opt6-light6-fr.png): red #D42020, dark red
  /// option 6 made 6 % lighter (replaces design 21's #EB4446).
  static const Color stopRed = Color(0xFFD42020);

  /// Design 21: the red button's thicker white inner circle.
  static const double stopRingStroke = 1.7;

  /// Design 21: the owner's white hand (cut from
  /// sheet-open-red-opt6-light6-fr.png at 3x), centred under "OFF".
  static const String stopHand = 'assets/images/go_stop_hand.png';
  static const Size stopHandSize = Size(11.3, 15.3);

  /// Design 21: "OFF" slightly up, the hand under it (middles from the
  /// button's middle), and the small line under the "O".
  static const double stopWordMiddle = -11.2;
  static const double stopHandMiddle = 9.3;
  static const double stopLineGap = 2;
  static const double stopLine = 1;

  /// Design 22 + 25 (go-offline-sheet-anim4-fr.gif): "OFF" fades out, the
  /// loading circle turns, then the red button disappears.
  static const Duration stopFade = Duration(milliseconds: 600);
  static const Duration stopSpin = Duration(milliseconds: 1560);
  static const Duration stopVanish = Duration(milliseconds: 300);
  static Duration get stopping => stopFade + stopSpin + stopVanish;
}

/// What the button shows.
sealed class HomeGoFace {
  const HomeGoFace();
}

/// One big word ("Go").
final class HomeGoWord extends HomeGoFace {
  const HomeGoWord(this.word);
  final String word;
}

/// One small, letter-spaced word ("ON", or a short status word).
final class HomeGoStatus extends HomeGoFace {
  const HomeGoStatus(this.word, {this.hand = false, this.on = false});
  final String word;

  /// Online with the sheet down (design 29): [word] is "ON", green with a
  /// white outline. Other status words stay white.
  final bool on;

  /// Online with the sheet up (designs 21 + 26): the red button, "OFF"
  /// with a small line under its first letter and the white stop hand.
  final bool hand;
}

/// Going online (design 19): "Go" rises and fades, a small thin white
/// loading circle turns in the middle and a soft white light goes once
/// around the thin circle, while today's go-online call runs.
final class HomeGoCharge extends HomeGoFace {
  const HomeGoCharge();
}

/// Going offline with the sheet up (designs 22 + 25): the red button,
/// "OFF" fades out, the loading circle turns, then the red button
/// disappears ([HomeGoButton.onStopVanishing], [HomeGoButton.onStopped]).
final class HomeGoStopping extends HomeGoFace {
  const HomeGoStopping();
}

class HomeGoButton extends StatefulWidget {
  const HomeGoButton({
    super.key,
    required this.face,
    required this.light,
    this.online,
    this.semanticsLabel,
    this.onOnShown,
    this.onStopVanishing,
    this.onStopped,
  });

  final HomeGoFace face;

  /// The soft light turning around the edge (online).
  final bool light;

  /// The driver's own online state, when it differs from [light] (Home
  /// covered by another screen pauses the light, he stays online). Null:
  /// the same as [light].
  final bool? online;

  bool get _online => online ?? light;
  final String? semanticsLabel;

  /// Design 27: "ON" starts to show after going online (the moment for
  /// today's online sound). Also said when the button turns online without
  /// the going-online look; Home plays the sound only after a tap on "Go".
  final VoidCallback? onOnShown;

  /// Design 27: the red button starts to disappear (the moment for
  /// today's offline sound).
  final VoidCallback? onStopVanishing;

  /// Design 25: the red button is gone (the sheet may come down now).
  final VoidCallback? onStopped;

  @override
  State<HomeGoButton> createState() => _HomeGoButtonState();
}

class _HomeGoButtonState extends State<HomeGoButton>
    with TickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: HomeGoLook.turn,
  );

  /// Going online: "Go" out, then the light once around (0 to 1).
  late final AnimationController _charge = AnimationController(
    vsync: this,
    duration: HomeGoLook.charge,
  )..addStatusListener(_chargeStatus);

  /// "ON" comes down (0 to 1).
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: HomeGoLook.wordIn,
    value: 1,
  );

  /// Going offline with the sheet up (0 to 1).
  late final AnimationController _stop = AnimationController(
    vsync: this,
    duration: HomeGoLook.stopping,
  )..addListener(_stopTick);

  bool _vanishSaid = false;
  bool _stoppedSaid = false;

  /// No motion asked for, or Home is covered by another screen (its
  /// tickers are off): nothing is played, the end shows at once.
  bool get _still =>
      MediaQuery.disableAnimationsOf(context) ||
      !TickerMode.valuesOf(context).enabled;

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  /// Going online is shown: the call runs, or online already while the
  /// light ends its one turn (then "ON").
  bool get _charging => widget.face is HomeGoCharge || _charge.isAnimating;

  void _chargeStatus(AnimationStatus status) {
    if (!mounted || status != AnimationStatus.completed) return;
    if (widget.face is! HomeGoCharge && widget._online) {
      _reveal();
    }
    setState(_sync);
  }

  /// Design 19 + 27: "ON" comes down, and its sound starts.
  void _reveal() {
    if (_still) {
      _in.value = 1;
    } else {
      _in.forward(from: 0);
    }
    final shown = widget.onOnShown;
    if (shown != null) scheduleMicrotask(shown);
  }

  void _stopTick() {
    final ms = _stop.value * HomeGoLook.stopping.inMilliseconds;
    final vanishAt = (HomeGoLook.stopFade + HomeGoLook.stopSpin).inMilliseconds;
    if (!_vanishSaid && ms >= vanishAt) {
      _vanishSaid = true;
      widget.onStopVanishing?.call();
    }
    if (!_stoppedSaid && _stop.isCompleted) {
      _stoppedSaid = true;
      widget.onStopped?.call();
    }
  }

  void _beginStop() {
    _vanishSaid = false;
    _stoppedSaid = false;
    if (_still) {
      // Nothing to watch: the sound and the sheet at once, after this
      // frame (Home rebuilds on them).
      _vanishSaid = true;
      _stoppedSaid = true;
      _stop.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onStopVanishing?.call();
        widget.onStopped?.call();
      });
    } else {
      _stop.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void initState() {
    super.initState();
    if (widget.face is HomeGoCharge) _charge.forward(from: 0);
    if (widget.face is HomeGoStopping) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.face is HomeGoStopping) _beginStop();
      });
    }
  }

  @override
  void didUpdateWidget(HomeGoButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final was = oldWidget.face is HomeGoCharge;
    final now = widget.face is HomeGoCharge;
    if (!was && now) {
      _in.value = 1;
      if (_still) {
        _charge.value = 1;
      } else {
        _charge.forward(from: 0);
      }
    } else if (!was && !now && !oldWidget._online && widget._online) {
      // Online without the going-online look (Home's frame came late, or
      // the radar came back by itself): "ON" at once; Home decides if its
      // sound is due (only after a tap on "Go").
      final shown = widget.onOnShown;
      if (shown != null && !_charge.isAnimating) scheduleMicrotask(shown);
    } else if (was && !now) {
      if (!widget._online) {
        // It failed or he stopped: "Go" at once, today's message tells why.
        _charge.value = 0;
      } else if (!_charge.isAnimating) {
        // Online after the light's one turn: "ON" now.
        _reveal();
      }
      // Online before: the light ends its turn first (_chargeStatus).
    }
    final stopWas = oldWidget.face is HomeGoStopping;
    final stopNow = widget.face is HomeGoStopping;
    if (!stopWas && stopNow) _beginStop();
    if (stopWas && !stopNow) _stop.value = 0;
    _sync();
  }

  void _sync() {
    final move = widget.light && !_charging && !_still;
    if (move && !_turn.isAnimating) {
      _turn.repeat();
    } else if (!move && _turn.isAnimating) {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _charge.dispose();
    _in.dispose();
    _stop.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_charge, _in, _stop]),
      builder: (context, _) => _button(context),
    );
  }

  static const TextStyle _wordStyle = TextStyle(
    color: Colors.white,
    fontSize: HomeGoLook.goFont,
    fontWeight: FontWeight.w500,
    height: 1,
    letterSpacing: -0.3,
  );

  static const TextStyle _statusStyle = TextStyle(
    color: Colors.white,
    fontSize: HomeGoLook.onFont,
    fontWeight: FontWeight.w500,
    height: 1,
  );

  /// Today's "OFF" (11, letter-spaced), white on the red button.
  static const TextStyle _stopStyle = TextStyle(
    color: Colors.white,
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1,
    letterSpacing: 1.4,
  );

  /// Design 29: the white outline is a stroke under the green letters
  /// (its width doubled: half of it is hidden under the fill).
  static Widget _greenOn(BuildContext context, String word) {
    final inherited = DefaultTextStyle.of(context);
    final green = _statusStyle.copyWith(
      color: HomeGoLook.onGreen,
      fontSize: HomeGoLook.onGreenFont,
    );
    // The same inherited style as the fill's Text, so the letters match
    // (Text also turns bold with the phone's Bold Text).
    var base = inherited.style.merge(green);
    if (MediaQuery.boldTextOf(context)) {
      base = base.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final outline = base.copyWith(
      color: null,
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = HomeGoLook.onOutline * 2
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        // A plain RichText, out of the semantics: the word is read, found
        // and tapped once, as before; the outline is only paint.
        ExcludeSemantics(
          child: RichText(
            key: const ValueKey<String>('home-go-status-outline'),
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            textWidthBasis: inherited.textWidthBasis,
            textHeightBehavior: inherited.textHeightBehavior,
            text: TextSpan(text: word, style: outline),
          ),
        ),
        Text(
          word,
          key: const ValueKey<String>('home-go-status'),
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: green,
        ),
      ],
    );
  }

  Widget _button(BuildContext context) {
    final charging = _charging;
    final stopping = widget.face is HomeGoStopping;
    final shown = widget.face;
    final red = stopping || (!charging && shown is HomeGoStatus && shown.hand);
    final face = charging ? const HomeGoCharge() : widget.face;

    // Going online, in ms from the tap.
    final ms = _charge.value * HomeGoLook.charge.inMilliseconds;
    final outMs = HomeGoLook.wordOut.inMilliseconds.toDouble();
    // Going offline, in ms from the tap.
    final stopMs = _stop.value * HomeGoLook.stopping.inMilliseconds;
    final fadeMs = HomeGoLook.stopFade.inMilliseconds.toDouble();
    final vanishFrom = (HomeGoLook.stopFade + HomeGoLook.stopSpin)
        .inMilliseconds
        .toDouble();
    final vanish = stopping
        ? ((stopMs - vanishFrom) / HomeGoLook.stopVanish.inMilliseconds).clamp(
            0.0,
            1.0,
          )
        : 0.0;

    final List<Widget> inside;
    switch (face) {
      case HomeGoCharge():
        // "Go" rises a little and fades out softly.
        final out = _still
            ? 1.0
            : Curves.easeInOut.transform((ms / outMs).clamp(0.0, 1.0));
        // The loading circle and the light come as "Go" leaves.
        final spinIn = _still
            ? 1.0
            : Curves.easeOut.transform(
                ((ms - outMs * 0.75) / (outMs * 0.5)).clamp(0.0, 1.0),
              );
        final turn = _still
            ? 1.0
            : ((ms - outMs) / HomeGoLook.lightOnce.inMilliseconds).clamp(
                0.0,
                1.0,
              );
        inside = [
          // The going-online look (the call runs, or the light ends its
          // turn).
          const SizedBox.shrink(key: ValueKey<String>('home-go-charge')),
          const SizedBox.shrink(key: ValueKey<String>('home-go-blank')),
          if (out < 1)
            Transform.translate(
              offset: Offset(0, -HomeGoLook.lift - HomeGoLook.wordRise * out),
              child: Opacity(
                opacity: 1 - out,
                child: Text(
                  _lastWord ?? '',
                  key: const ValueKey<String>('home-go-word-out'),
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: _wordStyle,
                ),
              ),
            ),
          if (!_still && turn > 0 && turn < 1)
            IgnorePointer(
              child: CustomPaint(
                key: const ValueKey<String>('home-go-ring-light'),
                size: const Size.square(HomeGoLook.size),
                painter: HomeGoRingLightPainter(turn: turn),
              ),
            ),
          Opacity(opacity: spinIn, child: _spinner()),
        ];
      case HomeGoStopping():
        final fade = _still ? 1.0 : (stopMs / fadeMs).clamp(0.0, 1.0);
        inside = [
          if (fade < 1)
            Opacity(
              opacity: 1 - Curves.easeOut.transform(fade),
              child: _stopFace(context, _lastStopWord),
            ),
          Opacity(
            opacity: _still ? 1 : Curves.easeIn.transform(fade),
            child: _spinner(),
          ),
        ];
      case HomeGoWord(:final word):
        _lastWord = word;
        inside = [
          Transform.translate(
            offset: const Offset(0, -HomeGoLook.lift),
            child: Text(
              word,
              key: const ValueKey<String>('home-go-word'),
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: _wordStyle,
            ),
          ),
        ];
      case HomeGoStatus(:final word, :final hand, :final on):
        if (hand) _lastStopWord = word;
        final come = Curves.easeOut.transform(_in.value);
        final status = hand
            ? _stopFace(context, word)
            : on
            ? Transform.translate(
                offset: const Offset(0, -HomeGoLook.onLift),
                child: _greenOn(context, word),
              )
            : Transform.translate(
                offset: const Offset(0, -HomeGoLook.lift),
                child: Text(
                  word,
                  key: const ValueKey<String>('home-go-status'),
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: _statusStyle,
                ),
              );
        inside = [
          Transform.translate(
            offset: Offset(0, -HomeGoLook.wordDrop * (1 - come)),
            child: Opacity(opacity: come, child: status),
          ),
        ];
    }

    final button = SizedBox.square(
      key: const ValueKey<String>('home-go-button'),
      dimension: HomeGoLook.size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          DecoratedBox(
            key: const ValueKey<String>('home-go-blue'),
            decoration: BoxDecoration(
              color: red ? HomeGoLook.stopRed : HomeGoLook.blue,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x38142033),
                  offset: Offset(0, 5),
                  blurRadius: 13,
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
          IgnorePointer(
            child: SizedBox.square(
              dimension: HomeGoLook.ringSize,
              child: DecoratedBox(
                key: const ValueKey<String>('home-go-ring'),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.fromBorderSide(
                    red
                        ? const BorderSide(
                            color: Colors.white,
                            width: HomeGoLook.stopRingStroke,
                          )
                        : const BorderSide(
                            color: HomeGoLook.ring,
                            width: HomeGoLook.ringStroke,
                          ),
                  ),
                ),
              ),
            ),
          ),
          // The radar's own light while online: today's, sheet up or down.
          if (widget.light && !charging && !stopping)
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _turn,
                builder: (context, _) => CustomPaint(
                  key: const ValueKey<String>('home-go-light'),
                  size: const Size.square(HomeGoLook.size),
                  // Design 30: the button's own colour, red or blue.
                  painter: HomeGoLightPainter(
                    turn: _turn.value,
                    color: red ? HomeGoLook.stopRed : HomeGoLook.blue,
                  ),
                ),
              ),
            ),
          ...inside,
        ],
      ),
    );

    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      excludeSemantics: widget.semanticsLabel != null,
      child: SizedBox.square(
        dimension: HomeGoLook.size,
        // Design 25: when the loading ends the red button disappears.
        child: Opacity(
          key: const ValueKey<String>('home-go-vanish'),
          opacity: 1 - Curves.easeIn.transform(vanish),
          child: button,
        ),
      ),
    );
  }

  /// The word the button said before going online ("Go"), so it can rise
  /// and fade out.
  String? _lastWord;

  /// The red button's word ("OFF"), so it can fade out going offline.
  String? _lastStopWord;

  Widget _spinner() => SizedBox.square(
    key: const ValueKey<String>('home-go-spinner'),
    dimension: HomeGoLook.spinner,
    child: CircularProgressIndicator(
      strokeWidth: HomeGoLook.spinnerStroke,
      color: Colors.white,
      backgroundColor: Colors.white.withValues(alpha: 0.22),
      // Reduce motion: a still quarter instead of the turning circle.
      value: _reduceMotion ? 0.25 : null,
    ),
  );

  /// Designs 21 + 26: "OFF" slightly up with a small line under its first
  /// letter, the white hand centred under it.
  Widget _stopFace(BuildContext context, String? word) {
    final text = word ?? '';
    final first = text.isEmpty ? '' : text.characters.first;
    final firstWidth = (TextPainter(
      text: TextSpan(text: first, style: _stopStyle),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout()).width;
    // The letter spacing follows the letter; the line covers the letter.
    final line = math.max(0.0, firstWidth - _stopStyle.letterSpacing!);
    return SizedBox.square(
      dimension: HomeGoLook.ringSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Transform.translate(
            // The word's middle (its line hangs under it).
            offset: const Offset(
              0,
              HomeGoLook.stopWordMiddle +
                  (HomeGoLook.stopLineGap + HomeGoLook.stopLine) / 2,
            ),
            child: Padding(
              // The trailing letter spacing, so the letters stay centred.
              padding: EdgeInsets.only(left: _stopStyle.letterSpacing!),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text,
                    key: const ValueKey<String>('home-go-status'),
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: _stopStyle,
                  ),
                  const SizedBox(height: HomeGoLook.stopLineGap),
                  Container(
                    key: const ValueKey<String>('home-go-off-line'),
                    width: line,
                    height: HomeGoLook.stopLine,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, HomeGoLook.stopHandMiddle),
            child: Image.asset(
              HomeGoLook.stopHand,
              key: const ValueKey<String>('home-go-hand'),
              width: HomeGoLook.stopHandSize.width,
              height: HomeGoLook.stopHandSize.height,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// The light around the edge: a thin soft arc that fades behind its lead,
/// today's radar sweep made lighter.
///
/// New Year design 30 (owner approved 29 Dec 2026, radar-red-blue.mp4):
/// today's animation exactly (size, speed, opacity, timing); only its
/// colour follows the button: the red of the STOP button with the sheet
/// up (design 26), the button's blue with the sheet down.
class HomeGoLightPainter extends CustomPainter {
  const HomeGoLightPainter({required this.turn, required this.color});

  /// The lead, as a fraction of a turn from twelve o'clock.
  final double turn;

  /// The button's colour: [HomeGoLook.stopRed] or [HomeGoLook.blue].
  final Color color;

  static const double tail = math.pi * 0.55;
  static const double stroke = 3.2;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    // Just outside the blue edge, as on the approved picture.
    final radius = size.shortestSide / 2 + stroke / 2 - 0.4;
    final lead = -math.pi / 2 + (turn % 1) * 2 * math.pi;
    final rect = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(lead - tail);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2)
      ..shader = SweepGradient(
        endAngle: tail,
        colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.85)],
      ).createShader(rect);
    canvas.drawArc(rect, 0, tail, false, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(HomeGoLightPainter old) =>
      old.turn != turn || old.color != color;
}

/// Design 19 update: the soft white light going once around the button's
/// own thin circle while it goes online, clockwise from twelve o'clock,
/// a short bright lead with a fading tail; it fades in and out at the ends.
class HomeGoRingLightPainter extends CustomPainter {
  const HomeGoRingLightPainter({required this.turn});

  /// 0 to 1: the lead, as a fraction of the one turn.
  final double turn;

  static const double tail = math.pi * 0.45;
  static const double stroke = 1.6;

  @override
  void paint(Canvas canvas, Size size) {
    final t = turn.clamp(0.0, 1.0);
    // Soft at both ends of the one turn.
    final strength = math.min(1.0, math.min(t / 0.12, (1 - t) / 0.12));
    if (strength <= 0) return;
    final center = size.center(Offset.zero);
    final radius = HomeGoLook.ringSize / 2 - HomeGoLook.ringStroke / 2;
    final lead = -math.pi / 2 + t * 2 * math.pi;
    final rect = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(lead - tail);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.6)
      ..shader = SweepGradient(
        endAngle: tail,
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: 0.9 * strength),
        ],
      ).createShader(rect);
    canvas.drawArc(rect, 0, tail, false, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(HomeGoRingLightPainter old) => old.turn != turn;
}
