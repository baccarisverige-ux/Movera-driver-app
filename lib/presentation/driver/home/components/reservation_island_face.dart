import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/scheduled/reservation_when.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';

TextStyle _whenStyle(BuildContext context) => HomeIslandLook.wordsOf(context);
TextStyle _kindStyle(BuildContext context) => HomeIslandLook.quietOf(context);

/// A reservation request up on Home, on the island: a small calendar,
/// when it is ("Today 13:45", "In 2 h · 15:45") and a grey
/// "· Reservation".
class DigitalReservationFace extends StatelessWidget {
  const DigitalReservationFace({super.key, required this.when});

  /// "In 2 h · 15:45", "Today 13:45", "Tomorrow 11:55", "Saturday 14:33"
  /// or "19-10 11:44".
  final String when;

  static String get kind => tr.reservation;
  static const double _icon = HomeIslandLook.icon;
  static const double _gap = HomeIslandLook.gap;

  /// "In 2 h · 15:45", "Today 13:45", "Saturday 14:33": the same words
  /// as the sheet's when-button, with the time added when it is soon.
  static String whenOf(ReservationRequestPreview request, DateTime now) =>
      ReservationWhen.ofRequest(request, now).island;

  static TextSpan _span(BuildContext context, String when) => TextSpan(
    children: [
      TextSpan(text: when, style: _whenStyle(context)),
      TextSpan(text: ' · $kind', style: _kindStyle(context)),
    ],
  );

  /// Width the face needs: icon, gap and words.
  static double widthFor(BuildContext context, String when) {
    return HomeIslandLook.icon +
        HomeIslandLook.gap +
        HomeIslandLook.widthOf(context, _span(context, when));
  }

  @override
  Widget build(BuildContext context) => _IslandOfferFace(
    svg: AppAssets.solarCalendar,
    iconKey: const ValueKey<String>('island-reservation-icon'),
    textKey: const ValueKey<String>('island-reservation'),
    span: _span(context, when),
  );
}

/// The Exclusive offer up on Home, on the island: a check circle, a bold
/// "Exclusive" and a grey "· Pickup 4 min", like the reservation.
class DigitalExclusiveFace extends StatelessWidget {
  const DigitalExclusiveFace({super.key, required this.pickupMinutes});

  final int pickupMinutes;

  static String get title => tr.exclusive;

  /// wexc-final.png: one line in the island's dark words (no grey half).
  static TextSpan _span(context, int minutes) => TextSpan(
    text: '$title${tr.pickupMinutesMin(minutes)}',
    style: _whenStyle(context),
  );

  /// The filled tick's blue (woffer27.cjs island: #058CFF).
  static const Color tick = Color(0xFF058CFF);

  /// Width the face needs: icon, gap and words.
  static double widthFor(BuildContext context, int pickupMinutes) {
    return HomeIslandLook.icon +
        HomeIslandLook.gap +
        HomeIslandLook.widthOf(context, _span(context, pickupMinutes));
  }

  @override
  Widget build(BuildContext context) => _IslandOfferFace(
    svg: AppAssets.solarCheckCircleBold,
    iconColor: tick,
    iconKey: const ValueKey<String>('island-exclusive-icon'),
    textKey: const ValueKey<String>('island-exclusive'),
    span: _span(context, pickupMinutes),
  );
}

/// Radar offers open on Home, on the island (owner N1, live test
/// 2026-10-26): the owner's information icon, a bold "1 offer" and a grey
/// "· radar". The whole middle opens the full-screen radar; the menu and
/// the destination search beside it keep their own jobs. It stays while
/// offers remain, also after the radar is closed, and goes on its own
/// when none is left.
class DigitalRadarOffersFace extends StatelessWidget {
  const DigitalRadarOffersFace({super.key, required this.count});

  /// Every Radar trip open right now (the deck and the rest).
  final int count;

  /// The words, in the driver's language ("1 offer · radar").
  static String title(int count) => tr.islandRadarOffers(count);

  /// wrad12.png: one line in the island's dark words (no grey half).
  static TextSpan _span(context, int count) =>
      TextSpan(text: title(count), style: _whenStyle(context));

  /// The radar sign's grey (wradar12.cjs island: #8E939C).
  static const Color sign = Color(0xFF8E939C);

  /// Width the face needs: icon, gap and words.
  static double widthFor(BuildContext context, int count) {
    return HomeIslandLook.icon +
        HomeIslandLook.gap +
        HomeIslandLook.widthOf(context, _span(context, count));
  }

  @override
  Widget build(BuildContext context) => _IslandOfferFace(
    svg: AppAssets.solarRadar2Bold,
    iconColor: sign,
    iconKey: const ValueKey<String>('island-radar-offers-icon'),
    textKey: const ValueKey<String>('island-radar-offers'),
    span: _span(context, count),
  );
}

/// An icon, then one line of words; smaller when the island is too narrow.
class _IslandOfferFace extends StatelessWidget {
  const _IslandOfferFace({
    required this.svg,
    this.iconColor,
    required this.iconKey,
    required this.textKey,
    required this.span,
  });

  final String svg;

  /// The svg's colour; the island's icon grey unless a face says otherwise.
  final Color? iconColor;
  final Key iconKey;
  final Key textKey;
  final TextSpan span;

  @override
  Widget build(BuildContext context) {
    return HomeIslandLook.fit(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            svg,
            key: iconKey,
            width: DigitalReservationFace._icon,
            height: DigitalReservationFace._icon,
            // TestFlight 123 (option B): light blue by night on every pill.
            colorFilter: ColorFilter.mode(
              HomeIslandLook.offerIconOf(
                context,
                iconColor ?? HomeIslandLook.iconsOf(context),
              ),
              BlendMode.srcIn,
            ),
          ),
          const SizedBox(width: DigitalReservationFace._gap),
          Text.rich(span, key: textKey, maxLines: 1),
        ],
      ),
    );
  }
}
