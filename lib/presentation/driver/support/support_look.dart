import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/support/support_chat_card.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The light look of every support chat screen (owner 2026-12-25, approved
/// pictures chat-normal-1). Sizes are the pictures' px / 3.
abstract final class SupportLook {
  static const ink = Color(0xFF161A22);

  /// His own bubble; the round letter of a person.
  static const mine = Color(0xFFE6F3FF);

  /// Movera's bubble; the pill of a system line.
  static const grey = Color(0xFFF4F5F8);
  static const meta = Color(0xFF6E7683);
  static const tick = Color(0xFF7DB9F0);
  static const ring = Color(0xFFEDF0F4);
  static const choiceLine = Color(0xFFE1E5EB);
  static const cardText = Color(0xFF3E4550);
  static const blue = Color(0xFF0573E0);
  static const dot = Color(0xFF048BFF);

  /// The writing field and its button.
  static const field = Color(0xFFF1F4F8);
  static const hint = Color(0xFF8A93A0);
  static const send = Color(0xFFD9EDFF);
  static const sendOff = Color(0xFFF1F3F6);
  static const sendOffInk = Color(0xFFA3ABB7);

  static const _shadow = Color(0x141C355E);
  static const barShadow = [
    BoxShadow(color: _shadow, offset: Offset(0, .7), blurRadius: 7.3),
  ];
  static const footShadow = [
    BoxShadow(color: _shadow, offset: Offset(0, -.7), blurRadius: 7.3),
  ];

  /// The trip card and the rows of the list.
  static const card = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.all(Radius.circular(15.3)),
    boxShadow: [
      BoxShadow(
        color: Color(0x0A1C355E),
        offset: Offset(0, 2.7),
        blurRadius: 7,
      ),
      BoxShadow(color: ring, spreadRadius: .67),
    ],
  );

  static TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = ink,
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
          color: name == null ? const Color(0xFFF0F1F5) : SupportLook.mine,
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
                  color: SupportLook.blue,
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
        Text(time, style: SupportLook.text(11, color: SupportLook.meta)),
        if (sent) ...[
          const SizedBox(width: 3.3),
          const CustomPaint(
            key: ValueKey<String>('support-sent-ticks'),
            size: Size.square(14.7),
            painter: _Ticks(),
          ),
        ],
      ],
    ),
  );
}

class _Ticks extends CustomPainter {
  const _Ticks();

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
        ..color = SupportLook.tick
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Ticks old) => false;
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
      style: SupportLook.text(12, color: SupportLook.meta),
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
          color: SupportLook.grey,
          borderRadius: BorderRadius.circular(13.3),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.7, vertical: 6),
          child: KeepWordsText(
            text,
            textKey: textKey,
            textAlign: TextAlign.center,
            style: SupportLook.text(12, color: SupportLook.meta),
          ),
        ),
      ),
    ),
  );
}
