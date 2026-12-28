import 'package:movera/core/l10n/driver_l10n.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/island/island_waiting_signals.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';

/// What the Home island says while the driver is online and waiting for a
/// trip (R13-1): "Finding trips" with three dots, and every few seconds a
/// short message for 2.5 s. Any offer or trip, or a touch on the island,
/// puts the island back to normal at once; a touched island picks the
/// waiting messages up again once it has been left alone.
class IslandWaitingController extends ChangeNotifier {
  IslandWaitingController({
    required this.tips,
    this.firstTipAfter = const Duration(seconds: 5),
    this.tipEvery = const Duration(seconds: 7),
    this.tipFor = const Duration(milliseconds: 2500),
    this.resumeAfter = const Duration(seconds: 8),
  });

  /// The messages the app has real facts for right now.
  final List<IslandWaitingTip> Function() tips;

  /// "Finding trips" before the first message, and between two messages.
  final Duration firstTipAfter;
  final Duration tipEvery;

  /// How long a message stays (2–3 s).
  final Duration tipFor;

  /// A touched island waits this long untouched before "Finding trips".
  final Duration resumeAfter;

  bool _waiting = false;
  bool _touched = false;
  bool _swallowTap = false;
  IslandWaitingTip? _tip;
  String? _lastTipId;
  int _next = 0;
  Timer? _timer;

  /// The island shows a waiting face: "Finding trips" or a message.
  bool get showing => _waiting && !_touched;

  /// The message on the island, or null for "Finding trips".
  IslandWaitingTip? get tip => showing ? _tip : null;

  /// Called on every build with whether the driver is online on Home with
  /// no offer and no trip. Starts or stops the waiting faces without
  /// notifying: the caller is building with the new value already.
  bool sync(bool waiting) {
    if (waiting == _waiting) {
      return showing;
    }
    _waiting = waiting;
    _timer?.cancel();
    _tip = null;
    _touched = false;
    if (waiting) {
      _schedule(firstTipAfter, _showTip);
    }
    return showing;
  }

  /// The driver touched the island: normal behaviour at once. True when a
  /// waiting face was showing, so the touch's tap only closes it.
  bool touch() {
    final hid = showing;
    _swallowTap = hid;
    if (!_waiting) {
      return hid;
    }
    _timer?.cancel();
    _tip = null;
    _touched = true;
    _schedule(resumeAfter, () {
      _touched = false;
      notifyListeners();
      _schedule(firstTipAfter, _showTip);
    });
    if (hid) {
      notifyListeners();
    }
    return hid;
  }

  /// True once after a touch that closed a waiting face.
  bool takeSwallowedTap() {
    final swallow = _swallowTap;
    _swallowTap = false;
    return swallow;
  }

  void _schedule(Duration after, VoidCallback run) {
    _timer?.cancel();
    _timer = Timer(after, run);
  }

  void _showTip() {
    final all = tips();
    IslandWaitingTip? pick;
    for (var i = 0; i < all.length; i++) {
      final candidate = all[(_next + i) % all.length];
      // Never the same kind twice in a row (a lone kind still returns
      // after "Finding trips").
      if (candidate.id != _lastTipId || all.length == 1) {
        pick = candidate;
        _next = (_next + i + 1) % all.length;
        break;
      }
    }
    if (pick == null) {
      _schedule(tipEvery, _showTip);
      return;
    }
    _tip = pick;
    _lastTipId = pick.id;
    notifyListeners();
    _schedule(tipFor, () {
      _tip = null;
      notifyListeners();
      _schedule(tipEvery, _showTip);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// The owner's icon of a waiting message: green check for good news, the
/// blue information icon for the rest.
String islandTipPicture(IslandTipLook look) => switch (look) {
  IslandTipLook.good => AppAssets.islandGood,
  IslandTipLook.boost ||
  IslandTipLook.demand ||
  IslandTipLook.info ||
  IslandTipLook.promotion => AppAssets.islandInfo,
};

/// A waiting face: a waiting message with its icon, or "Finding trips"
/// with a breathing dot and three dots lighting up one after another.
class DigitalWaitingFace extends StatefulWidget {
  const DigitalWaitingFace({
    super.key,
    required String title,
    required String this.picture,
  }) : _title = title,
       dots = false;

  /// "Finding trips".
  const DigitalWaitingFace.finding({super.key})
    : _title = null,
      picture = null,
      dots = true;

  static String get findingTitle => tr.findingTrips;

  final String? _title;

  /// The words; "Finding trips" in the driver's language for [finding].
  String get title => _title ?? findingTitle;

  /// Null: the breathing dot.
  final String? picture;
  final bool dots;

  static const double _dot = 4;
  static const double _dotGap = 4.5;
  static const double _dotsWidth = 3 * _dot + 3 * _dotGap;

  /// Width the face needs: icon, gap, words and dots.
  static double widthFor(
    BuildContext context,
    String title, {
    bool dots = false,
  }) =>
      HomeIslandLook.icon +
      HomeIslandLook.gap +
      HomeIslandLook.widthOf(
        context,
        TextSpan(text: title, style: HomeIslandLook.words),
      ) +
      (dots ? _dotsWidth : 0);

  @override
  State<DigitalWaitingFace> createState() => _DigitalWaitingFaceState();
}

class _DigitalWaitingFaceState extends State<DigitalWaitingFace>
    with TickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// Owner 2026-11-26 "Make the green dot bit blinking": the "Finding
  /// trips" lamp fades 1 → 0.35 → 1 in a 1.2 s ease-in-out loop.
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  /// One loop of the three dots: each lights up in turn, then all rest.
  late final AnimationController _dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _breath.stop();
      _dots.stop();
      _blink
        ..stop()
        ..value = 0;
    } else {
      if (widget.dots && !_blink.isAnimating) {
        _blink.repeat(reverse: true);
      }
      if (!_breath.isAnimating) {
        _breath.repeat(reverse: true);
      }
      if (widget.dots && !_dots.isAnimating) {
        _dots.repeat();
      }
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    _dots.dispose();
    _blink.dispose();
    super.dispose();
  }

  Widget _lamp() => AnimatedBuilder(
    animation: Listenable.merge([_breath, _blink]),
    builder: (context, _) {
      final t = _still ? 0.5 : _breath.value;
      const color = HomeIslandLook.green;
      return Opacity(
        key: const ValueKey<String>('island-finding-lamp'),
        opacity: 1 - 0.65 * Curves.easeInOut.transform(_blink.value),
        child: Container(
          width: HomeIslandLook.icon,
          height: HomeIslandLook.icon,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.12 + 0.08 * t),
          ),
          child: const SizedBox(
            width: 9,
            height: 9,
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
        ),
      );
    },
  );

  /// How lit dot [i] is, 0–1: dot 1, then 1 and 2, then all three, then a
  /// short rest with all dim.
  double _lit(int i) {
    if (_still) {
      return 1;
    }
    final step = (_dots.value * 4).floor();
    return step > i && step < 4 ? 1 : 0.28;
  }

  Widget _dotsRow() => AnimatedBuilder(
    animation: _dots,
    builder: (context, _) => Row(
      key: const ValueKey<String>('island-finding-dots'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(left: DigitalWaitingFace._dotGap),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: _lit(i),
              child: Container(
                width: DigitalWaitingFace._dot,
                height: DigitalWaitingFace._dot,
                decoration: const BoxDecoration(
                  color: HomeIslandLook.ink,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final picture = widget.picture;
    return Semantics(
      liveRegion: true,
      label: widget.dots ? '${widget.title}…' : widget.title,
      excludeSemantics: true,
      child: HomeIslandLook.fit(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (picture == null) _lamp() else HomeIslandPicture(picture),
            const SizedBox(width: HomeIslandLook.gap),
            Text(widget.title, maxLines: 1, style: HomeIslandLook.words),
            if (widget.dots) _dotsRow(),
          ],
        ),
      ),
    );
  }
}
