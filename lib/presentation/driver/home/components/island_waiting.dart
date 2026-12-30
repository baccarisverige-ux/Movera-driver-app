import 'package:movera/core/l10n/driver_l10n.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movera/core/island/island_waiting_signals.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';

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

  /// Null: the searching radar (design 6).
  final String? picture;
  final bool dots;

  /// New Year design 6: the island's width for these words, before the
  /// widest it may be ("Finding trips" text-fit and 12 % longer; a tip
  /// fitted to its words).
  static double widthFor(
    BuildContext context,
    String title, {
    bool dots = false,
  }) => dots
      ? NoticeLook.searchingWidth(context, title)
      : NoticeLook.fitted(context, title);

  @override
  State<DigitalWaitingFace> createState() => _DigitalWaitingFaceState();
}

class _DigitalWaitingFaceState extends State<DigitalWaitingFace>
    with SingleTickerProviderStateMixin {
  /// Design 6: the three dots jump one after the other, in a loop.
  late final AnimationController _dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.dots || MediaQuery.disableAnimationsOf(context)) {
      _dots.stop();
    } else if (!_dots.isAnimating) {
      _dots.repeat();
    }
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final picture = widget.picture;
    // New Year design 6 (owner 29 Dec 2026): the radar in the Go button
    // blue, the words 13.5 semi-bold, three black dots on their bottom line
    // that jump one after the other, a little to the left of centre. A tip
    // (design 18): its icon 19, the island fitted to the words.
    Widget row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (picture == null)
          const IslandRadarIcon()
        else
          Image.asset(
            picture,
            width: NoticeLook.icon,
            height: NoticeLook.icon,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
        const SizedBox(width: NoticeLook.gap),
        Flexible(
          child: IslandWords(
            widget.title,
            key: widget.dots
                ? const ValueKey<String>('island-finding-dots')
                : null,
            style: NoticeLook.wordsIn(context),
            dots: widget.dots ? _dots : null,
          ),
        ),
      ],
    );
    if (widget.dots) {
      row = Transform.translate(
        offset: const Offset(-NoticeLook.toTheLeft, 0),
        child: row,
      );
    }
    return Semantics(
      liveRegion: true,
      label: widget.dots ? '${widget.title}…' : widget.title,
      excludeSemantics: true,
      child: Center(child: row),
    );
  }
}
