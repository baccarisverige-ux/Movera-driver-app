import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_support_colours.dart';
import 'package:flutter/rendering.dart' show BoxParentData, RenderShiftedBox;
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_look.dart';
import 'package:movera/presentation/driver/support/support_opening.dart';
import 'package:movera/presentation/driver/support/support_topic_words.dart';
import 'package:movera/presentation/driver/support/support_trip_card.dart';
import 'package:movera/widgets/large_text.dart';

/// The trip, the day, Movera's welcome, [middle] (the choices or his choice)
/// and, after his choice, what Movera asks then. Without clocks all is there.
class SupportOpeningTop extends StatelessWidget {
  const SupportOpeningTop({
    super.key,
    required this.trip,
    required this.opened,
    required this.middle,
    this.told,
    this.topic = '',
    this.ask,
    this.answer,
  });

  final SupportTrip? trip;

  /// When he opened the page.
  final DateTime opened;
  final Widget middle;

  /// When he chose; null: not yet.
  final DateTime? told;

  /// His choice, on the trip's card too.
  final String topic;
  final Animation<double>? ask;
  final Animation<double>? answer;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (trip != null)
        SupportGrows(
          child: SupportTripCard(trip: trip, topic: topic, now: opened),
        ),
      SupportDateLine(DriverDates.wholeDay(opened, opened)),
      const SizedBox(height: 3.4),
      SupportMoveraRow(
        text: tr.supportWelcome,
        time: DriverDates.time(opened),
        clock: ask,
        bubbleAt: .5,
      ),
      SupportGrows(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            middle,
            if (told case final told?)
              SupportMoveraRow(
                text: tr.supportTellUs,
                time: DriverDates.time(told),
                clock: answer,
                dotsAt: .95,
                bubbleAt: 1.98,
              ),
          ],
        ),
      ),
    ],
  );
}

/// What it is about: the choices, and his choice on its way to the right
/// while the others fade.
class SupportChoices extends StatefulWidget {
  const SupportChoices({
    super.key,
    required this.topics,
    required this.chosen,
    required this.time,
    required this.onChoose,
    required this.ask,
    required this.answer,
    required this.below,
  });

  /// When the first choice comes up, on the clock [ask].
  static const at = 1.15;

  /// Over his bubble, and over the choices less what they have to the touch.
  static const _lower = 11.3 - _touch;

  final List<String> topics;

  /// Null: the choices are there.
  final String? chosen;

  /// When he chose, under his choice.
  final String time;

  /// Null: he cannot choose now.
  final ValueChanged<String>? onChoose;
  final Animation<double> ask;
  final Animation<double> answer;

  /// Under the choices ("Try again").
  final Widget? below;

  @override
  State<SupportChoices> createState() => _SupportChoicesState();
}

class _SupportChoicesState extends State<SupportChoices> {
  final _box = GlobalKey();

  /// Where he touched his choice; null: it was chosen before this page.
  ({String topic, Offset place})? _touched;

  void _choose(String topic, BuildContext chip) {
    final box = chip.findRenderObject()! as RenderBox;
    _touched = (
      topic: topic,
      place: box.localToGlobal(
        Offset.zero,
        ancestor: _box.currentContext!.findRenderObject(),
      ),
    );
    widget.onChoose!(topic);
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.chosen;
    final from = _touched?.topic == chosen ? _touched?.place : null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (chosen == null)
          Padding(
            padding: const EdgeInsets.only(top: SupportChoices._lower),
            child: _choices(),
          )
        else if (from != null)
          Positioned(
            top: SupportChoices._lower,
            left: 0,
            right: 0,
            child: _leaving(chosen),
          ),
        if (chosen != null)
          Align(
            alignment: Alignment.centerRight,
            child: _mine(supportCategoryLabel(chosen), from),
          ),
      ],
    );
  }

  Widget _mine(String label, Offset? from) {
    final face = SupportChosen(label, time: widget.time);
    if (from == null) {
      return SupportPop(
        clock: widget.answer,
        at: 0,
        origin: Alignment.bottomRight,
        child: face,
      );
    }
    if (MediaQuery.disableAnimationsOf(context)) return face;
    return AnimatedBuilder(
      animation: widget.answer,
      builder: (context, _) {
        final t = widget.answer.value;
        return _Travel(
          from: from + const Offset(0, SupportChoices._lower + _touch - 11.3),
          left: 1 - supportGlide((t - .15) / .55),
          child: Transform.scale(
            scale: t > .2 ? 1 : 1 - .05 * math.sin(t / .2 * math.pi),
            child: SupportChosen(
              label,
              time: widget.time,
              his: math.min(1, t / .2),
              arrived: ((t - .65) / .15).clamp(0, 1),
            ),
          ),
        );
      },
    );
  }

  /// The other choices fade away.
  Widget _leaving(String chosen) => AnimatedBuilder(
    animation: widget.answer,
    builder: (context, _) {
      final gone = ((widget.answer.value - .1) / .25).clamp(0.0, 1.0);
      if (gone == 1 || MediaQuery.disableAnimationsOf(context)) {
        return const SizedBox.shrink();
      }
      return IgnorePointer(
        child: ExcludeSemantics(
          child: Opacity(
            opacity: 1 - gone,
            child: Transform.translate(
              offset: Offset(0, gone * 4.7),
              child: _choices(without: chosen),
            ),
          ),
        ),
      );
    },
  );

  /// [without]: that one has left, its place is empty.
  Widget _choices({String? without}) {
    final onChoose = widget.onChoose;
    return Column(
      key: without == null ? _box : null,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 7.3,
          children: [
            for (final (i, topic) in widget.topics.indexed)
              SupportPop(
                clock: widget.ask,
                at: SupportChoices.at + i * .08,
                length: .4,
                scales: false,
                child: Visibility.maintain(
                  visible: topic != without,
                  child: SupportChoice(
                    key: without == null
                        ? ValueKey<String>('live-ticket-choice-$topic')
                        : null,
                    label: supportCategoryLabel(topic),
                    onTap: onChoose == null
                        ? null
                        : (chip) => _choose(topic, chip),
                  ),
                ),
              ),
          ],
        ),
        if (widget.below case final below? when without == null) below,
      ],
    );
  }
}

/// 37.3 high to the eye, 44 to the finger: this much above and below.
const _touch = 3.65;

/// His choice, on the right as his message. [his]: how much it has become
/// one; [arrived]: its time comes when it stands there.
class SupportChosen extends StatelessWidget {
  const SupportChosen(
    this.label, {
    required this.time,
    this.his = 1,
    this.arrived = 1,
    this.sent = false,
  }) : super(key: const ValueKey<String>('live-ticket-chosen'));

  final String label;
  final String time;
  final double his;
  final double arrived;

  /// The server has it.
  final bool sent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 11.3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _Face(label, his: his),
        Opacity(
          opacity: arrived,
          child: SupportTimeLine(time, sent: sent),
        ),
      ],
    ),
  );
}

/// White with a thin line; [his]: his light blue bubble.
class _Face extends StatelessWidget {
  const _Face(this.label, {required this.his});

  final String label;
  final double his;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Color.lerp(
        SupportColours.of(context).panel,
        SupportColours.of(context).mine,
        his,
      ),
      border: Border.all(
        color: Color.lerp(
          SupportColours.of(context).choiceLine,
          SupportColours.of(context).mine,
          his,
        )!,
      ),
      borderRadius: BorderRadius.lerp(
        BorderRadius.circular(18.7),
        SupportBubble.corners(mine: true),
        his,
      ),
    ),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: 37.3 + 8.7 * his, minWidth: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.7, vertical: 8),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: KeepWordsText(
            label,
            textAlign: his < 1 ? TextAlign.center : TextAlign.start,
            style: TextStyle.lerp(
              SupportLook.text(
                14.7,
                weight: FontWeight.w500,
                spacing: -.2,
                color: SupportColours.of(context).ink,
              ),
              SupportBubble.words(context),
              his,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A choice as a white pill: a topic, Yes, No.
class SupportChoice extends StatelessWidget {
  const SupportChoice({super.key, required this.label, required this.onTap});

  final String label;
  final void Function(BuildContext chip)? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap == null ? null : () => onTap!(context),
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: _touch),
          child: _Face(label, his: 0),
        ),
      ),
    ),
  );
}

/// [child] on its way: [left] of the way back to [from] (measured in the
/// room it stands at the right of).
class _Travel extends SingleChildRenderObjectWidget {
  const _Travel({required this.from, required this.left, super.child});

  final Offset from;
  final double left;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTravel(from, left);

  @override
  void updateRenderObject(BuildContext context, _RenderTravel object) => object
    ..from = from
    ..left = left
    ..markNeedsLayout();
}

class _RenderTravel extends RenderShiftedBox {
  _RenderTravel(this.from, this.left) : super(null);

  Offset from;
  double left;

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.loosen(), parentUsesSize: true);
    final room = constraints.maxWidth;
    size = constraints.constrain(Size(room, child.size.height));
    final home = Offset(room - child.size.width, 0);
    (child.parentData! as BoxParentData).offset = home + (from - home) * left;
  }
}
