import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/support/support_chat_card.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/movera_support_colours.dart';

/// The light look of every support chat screen (owner 2026-12-25, approved
/// pictures chat-normal-1). Sizes are the pictures' px / 3.
abstract final class SupportLook {
  // Dark mode G5: the colours are SupportColours, light and dark. These
  // names give the LIGHT values, as before (tests read them); a screen
  // reads `SupportColours.of(context)`.
  static Color get ink => SupportColours.light.ink;

  /// His own bubble; the round letter of a person.
  static Color get mine => SupportColours.light.mine;

  /// Movera's bubble; the pill of a system line.
  static Color get grey => SupportColours.light.bubble;
  static Color get meta => SupportColours.light.meta;
  static Color get tick => SupportColours.light.tick;
  static Color get ring => SupportColours.light.ring;
  static Color get choiceLine => SupportColours.light.choiceLine;
  static Color get cardText => SupportColours.light.cardText;
  static Color get blue => SupportColours.light.blue;
  static Color get dot => SupportColours.light.dot;

  /// The writing field and its button.
  static Color get field => SupportColours.light.field;
  static Color get hint => SupportColours.light.hint;
  static Color get send => SupportColours.light.send;
  static Color get sendOff => SupportColours.light.sendOff;
  static Color get sendOffInk => SupportColours.light.sendOffInk;

  static const barShadow = [
    BoxShadow(
      color: SupportColours.shadow,
      offset: Offset(0, .7),
      blurRadius: 7.3,
    ),
  ];
  static const footShadow = [
    BoxShadow(
      color: SupportColours.shadow,
      offset: Offset(0, -.7),
      blurRadius: 7.3,
    ),
  ];

  /// The trip card and the rows of the list.
  static BoxDecoration cardOf(BuildContext context) {
    final c = SupportColours.of(context);
    return BoxDecoration(
      color: c.panel,
      borderRadius: const BorderRadius.all(Radius.circular(15.3)),
      boxShadow: [
        const BoxShadow(
          color: SupportColours.cardShadow,
          offset: Offset(0, 2.7),
          blurRadius: 7,
        ),
        BoxShadow(color: c.ring, spreadRadius: .67),
      ],
    );
  }

  static TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    required Color color,
    double? line,
    double spacing = 0,
  }) => MoveraPageText.style(
    size,
    weight: weight,
    color: color,
    line: line,
    spacing: spacing,
  );

  static const carSign = 'assets/icons/support_trip.svg';
  static const tagSign = 'assets/icons/support_topic.svg';
}

/// The round picture of who he talks to: the letter of [name], or Movera's
/// AI robot while no person has joined.
class SupportFace extends StatelessWidget {
  const SupportFace({super.key, required this.name, required this.size});

  final String? name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final name = this.name;
    return ExcludeSemantics(
      child: Container(
        key: ValueKey<String>(
          name == null ? 'support-movera-picture' : 'support-person-letter',
        ),
        width: size,
        height: size,
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: name == null
              ? SupportColours.of(context).robotGround
              : SupportColours.of(context).mine,
          shape: BoxShape.circle,
        ),
        // T17 (owner approved, boss choice A): the AI robot of the support
        // card (T16) in place of the car.
        child: name == null
            ? Image.asset(
                SupportChatCard.robotAsset,
                width: size,
                height: size,
                fit: BoxFit.cover,
              )
            : Text(
                name.characters.first.toUpperCase(),
                // A sign, not a text to read.
                textScaler: TextScaler.noScaling,
                style: SupportLook.text(
                  size * .42,
                  weight: FontWeight.w700,
                  color: SupportColours.of(context).faceLetter,
                ),
              ),
      ),
    );
  }
}

/// The time under a bubble; [sent]: two ticks, only for a message that the
/// server has.
class SupportTimeLine extends StatelessWidget {
  const SupportTimeLine(this.time, {super.key, this.sent = false});

  final String time;
  final bool sent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          time,
          style: SupportLook.text(11, color: SupportColours.of(context).meta),
        ),
        if (sent) ...[
          const SizedBox(width: 3.3),
          CustomPaint(
            key: const ValueKey<String>('support-sent-ticks'),
            size: const Size.square(14.7),
            painter: _Ticks(SupportColours.of(context).tick),
          ),
        ],
      ],
    ),
  );
}

class _Ticks extends CustomPainter {
  const _Ticks(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      Path()
        ..moveTo(2.5, 12.5)
        ..lineTo(7, 17)
        ..lineTo(15.5, 8)
        ..moveTo(11, 16)
        ..lineTo(12, 17)
        ..lineTo(21, 8),
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Ticks old) => old.colour != colour;
}

/// "Friday 25 December", in the middle over the messages of that day.
class SupportDateLine extends StatelessWidget {
  const SupportDateLine(this.day, {super.key});

  final String day;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14.7),
    child: Text(
      day,
      textAlign: TextAlign.center,
      style: SupportLook.text(12, color: SupportColours.of(context).meta),
    ),
  );
}

/// "Anna has joined the conversation", "Closed": a small grey pill.
class SupportSystemLine extends StatelessWidget {
  const SupportSystemLine(this.text, {super.key, this.textKey});

  final String text;
  final Key? textKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14.7),
    child: Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: SupportColours.of(context).bubble,
          borderRadius: BorderRadius.circular(13.3),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.7, vertical: 6),
          child: KeepWordsText(
            text,
            textKey: textKey,
            textAlign: TextAlign.center,
            style: SupportLook.text(12, color: SupportColours.of(context).meta),
          ),
        ),
      ),
    ),
  );
}
