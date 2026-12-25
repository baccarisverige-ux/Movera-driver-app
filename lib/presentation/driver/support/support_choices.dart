import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show BoxParentData, RenderShiftedBox;
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/support/support_trip.dart';
import 'package:movera/presentation/driver/support/support_chat_parts.dart';
import 'package:movera/presentation/driver/support/support_opening.dart';
import 'package:movera/presentation/driver/support/support_topic_words.dart';
import 'package:movera/presentation/driver/support/support_trip_card.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

/// The trip, Movera's welcome, [middle] (the choices or his choice) and,
/// after his choice, what Movera asks then. Without clocks all is there.
class SupportOpeningTop extends StatelessWidget {
  const SupportOpeningTop({
    super.key,
    required this.trip,
    required this.now,
    required this.middle,
    this.ask,
    this.answer,
    this.told = true,
    this.status = '',
    this.topic = '',
  });

  final SupportTrip? trip;
  final DateTime now;
  final Widget middle;
  final Animation<double>? ask;
  final Animation<double>? answer;
  final bool told;

  /// On the card, once the conversation has ended.
  final String status;

  /// What it is about: the card without a trip.
  final String topic;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (trip != null || status.isNotEmpty) ...[
        SupportTripCard(
          title: trip == null ? topic : tr.yourTrip,
          trip: trip,
          now: now,
          status: status,
        ),
        const SizedBox(height: 36),
      ],
      SupportMoveraRow(
        text: tr.supportWelcome,
        clock: ask,
        pictureAt: .4,
        bubbleAt: .5,
      ),
      const SizedBox(height: 15.4),
      middle,
      if (told) ...[
        const SizedBox(height: 23.3),
        SupportMoveraRow(
          text: tr.supportTellUs,
          clock: answer,
          pictureAt: .85,
          dotsAt: .95,
          bubbleAt: 1.98,
        ),
      ],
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
    required this.onChoose,
    required this.ask,
    required this.answer,
    required this.below,
  });

  /// When the first choice comes up, on the clock [ask].
  static const at = 1.15;

  /// The choices stand this much lower than his choice ends.
  static const _lower = 2.9;

  final List<String> topics;

  /// Null: the choices are there.
  final String? chosen;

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
    final face = SupportChosen(label);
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
          from: from + const Offset(0, SupportChoices._lower + _touch),
          left: 1 - supportGlide((t - .15) / .55),
          child: Transform.scale(
            scale: t > .2 ? 1 : 1 - .05 * math.sin(t / .2 * math.pi),
            child: SupportChosen(label, black: math.min(1, t / .2)),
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
          spacing: 8.7,
          runSpacing: 1.2,
          children: [
            for (final (i, topic) in widget.topics.indexed)
              SupportPop(
                clock: widget.ask,
                at: SupportChoices.at + i * .08,
                length: .4,
                scales: false,
                child: Visibility.maintain(
                  visible: topic != without,
                  child: _Choice(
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

/// 36.7 high to the eye, 44 to the finger: this much above and below.
const _touch = 3.7;

/// How a choice looks: grey, and [black] when it is his.
class SupportChosen extends StatelessWidget {
  const SupportChosen(this.label, {this.black = 1})
    : super(key: const ValueKey<String>('live-ticket-chosen'));

  final String label;
  final double black;

  @override
  Widget build(BuildContext context) => _Face(label, black: black);
}

class _Face extends StatelessWidget {
  const _Face(this.label, {required this.black});

  final String label;
  final double black;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Color.lerp(SupportBubble.grey, MoveraPageColors.ink, black),
      borderRadius: BorderRadius.circular(18.3),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36.7, minWidth: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.7, vertical: 8),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: KeepWordsText(
            label,
            textAlign: TextAlign.center,
            style: MoveraPageText.style(
              14.3,
              weight: FontWeight.w500,
              color: Color.lerp(MoveraPageColors.ink, Colors.white, black)!,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.label, required this.onTap});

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
          child: _Face(label, black: 0),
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
