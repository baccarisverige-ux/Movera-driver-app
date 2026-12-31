import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The Solar icons of the driver pages: solid ("bold", 27 pt grey) on the
/// grey pages, thin ("linear", 24 pt dark) on the white ones (main menu,
/// Support, Profile). By 480 Design, CC BY 4.0, from npm
/// `@iconify-json/solar` 1.2.17 (credit in docs/DEPENDENCIES.md); [taxi],
/// [logOut] and [bank] are Movera's own drawings.
///
/// They are files in `assets/icons/solar/`, not Dart strings: main.dart.js
/// does not grow. A new icon = its svg in `bold/` and/or `linear/` and one
/// line here.
enum MoveraIcon {
  accessibility('accessibility'),
  addCircle('add-circle'),
  alarm('alarm'),
  armchair('armchair'),
  bag5('bag-5', thin: true),
  bank('bank', bold: false, thin: true),
  banknote('banknote'),
  banknote2('banknote-2'),
  batteryLow('battery-low', thin: true),
  bell('bell', thin: true),
  billCheck('bill-check'),
  billList('bill-list'),
  bolt('bolt'),
  box('box'),
  buildings2('buildings-2', thin: true),
  calendar('calendar', thin: true),
  camera('camera'),
  car('car'),
  card('card', thin: true),
  card2('card-2'),
  chatRoundDots('chat-round-dots'),
  chatRoundLike('chat-round-like'),
  chatRoundLine('chat-round-line', thin: true),
  checkCircle('check-circle'),
  clipboardText('clipboard-text', thin: true),
  clockCircle('clock-circle'),
  closeCircle('close-circle'),
  cloudOff('cloud-off'),
  cup('cup'),
  dangerCircle('danger-circle'),
  dangerTriangle('danger-triangle'),
  documentText('document-text', thin: true),
  eye('eye'),
  faceScanSquare('face-scan-square'),
  flag('flag'),
  gallery('gallery'),
  global('global'),
  graphUp('graph-up', thin: true),
  hashtag('hashtag'),
  headphonesRound('headphones-round', thin: true),
  history('history', thin: true),
  home2('home-2', thin: true),
  letter('letter', thin: true),
  lockKeyhole('lock-keyhole'),
  logOut('log-out', bold: false, thin: true),
  mapPoint('map-point'),
  medalRibbonStar('medal-ribbon-star'),
  menuDotsCircle('menu-dots-circle', thin: true),
  microphone('microphone'),
  moon('moon'),
  moonSleep('moon-sleep'),
  musicNote('music-note'),
  password('password'),
  paw('paw'),
  phone('phone', thin: true),
  questionCircle('question-circle', thin: true),
  refresh('refresh'),
  route('route'),
  routing2('routing-2', thin: true),
  scanner('scanner'),
  settings('settings', thin: true),
  shield('shield', thin: true),
  shieldCheck('shield-check', thin: true),
  shieldWarning('shield-warning'),
  smartphone('smartphone', thin: true),
  smartphoneVibration('smartphone-vibration'),
  squareShareLine('square-share-line'),
  star('star'),
  starCircle('star-circle'),
  stars('stars'),
  stopwatch('stopwatch', thin: true),
  tag('tag', thin: true),
  taxi('taxi', bold: false, thin: true),
  trashBinTrash('trash-bin-trash', thin: true),
  tuning2('tuning-2'),
  user('user'),
  userCircle('user-circle', thin: true),
  userId('user-id', thin: true),
  userPlus('user-plus'),
  userSpeak('user-speak'),
  volumeLoud('volume-loud'),
  wallet('wallet', thin: true),
  walletMoney('wallet-money'),
  wheel('wheel');

  const MoveraIcon(this.file, {this.bold = true, this.thin = false});

  final String file;

  /// Which of the two drawings the app has.
  final bool bold;
  final bool thin;

  String asset({required bool thin}) =>
      'assets/icons/solar/${(thin && this.thin) || !bold ? 'linear' : 'bold'}/$file.svg';
}

/// One icon. Decoration only: a screen reader skips it.
class MoveraPageIcon extends StatelessWidget {
  const MoveraPageIcon(
    this.icon, {
    super.key,
    this.size = 27.4,
    this.color,
    this.thin = false,
  });

  const MoveraPageIcon.thin(
    this.icon, {
    super.key,
    this.size = 24.1,
    this.color,
  }) : thin = true;

  final MoveraIcon icon;
  final double size;

  /// [MoveraTokens.icon] ([MoveraTokens.thinIcon] when thin) when not given.
  final Color? color;
  final bool thin;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    icon.asset(thin: thin),
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(
      color ??
          (thin
              ? MoveraTokens.of(context).thinIcon
              : MoveraTokens.of(context).icon),
      BlendMode.srcIn,
    ),
    excludeFromSemantics: true,
  );
}

/// The four strokes every page has, painted at once (no file to wait for).
enum MoveraStroke {
  back([Offset(15, 4), Offset(7, 12), Offset(15, 20)], 2.1),
  close([Offset(5, 5), Offset(19, 19), Offset(19, 5), Offset(5, 19)], 2.2),
  chevron([Offset(9, 5), Offset(16, 12), Offset(9, 19)], 2.3),
  check([Offset(5, 12.5), Offset(9.5, 17), Offset(19, 7.5)], 2.6);

  const MoveraStroke(this.points, this.width);

  /// On a 24 x 24 field.
  final List<Offset> points;
  final double width;
}

class MoveraStrokeIcon extends StatelessWidget {
  const MoveraStrokeIcon(
    this.stroke, {
    super.key,
    required this.size,
    required Color this.color,
  });

  /// The chevron at the end of a row ([MoveraTokens.chevron] by default).
  const MoveraStrokeIcon.chevron({super.key, this.size = 16.3, this.color})
    : stroke = MoveraStroke.chevron;

  /// The tick of the chosen row ([MoveraTokens.brand] by default).
  const MoveraStrokeIcon.check({super.key, this.size = 20.9, this.color})
    : stroke = MoveraStroke.check;

  final MoveraStroke stroke;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final k = MoveraTokens.of(context);
    final paint = color ?? (stroke == MoveraStroke.check ? k.brand : k.chevron);
    return CustomPaint(
      size: Size.square(size),
      painter: _Stroke(stroke, paint),
    );
  }
}

class _Stroke extends CustomPainter {
  const _Stroke(this.stroke, this.color);

  final MoveraStroke stroke;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke.width * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final p = [for (final o in stroke.points) o * scale];
    if (stroke == MoveraStroke.close) {
      canvas
        ..drawLine(p[0], p[1], paint)
        ..drawLine(p[2], p[3], paint);
    } else {
      canvas.drawPath(Path()..addPolygon(p, false), paint);
    }
  }

  @override
  bool shouldRepaint(_Stroke old) => old.stroke != stroke || old.color != color;
}
