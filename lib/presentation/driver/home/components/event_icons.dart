import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The thin line icons of the event sheet's card, on a 24 x 24 field.
enum EventIcon {
  time('<circle cx="12" cy="12" r="8.7"/><path d="M12 7.2V12l3.2 2"/>'),
  place(
    '<path d="M12 21.5c4.4-4.5 7-8 7-11.6a7 7 0 1 0-14 0'
    'c0 3.6 2.6 7.1 7 11.6z"/><circle cx="12" cy="9.9" r="2.6"/>',
  ),
  people(
    '<circle cx="9" cy="8" r="3.4"/>'
    '<path d="M2.8 19.5c.3-3.5 2.9-5.5 6.2-5.5s5.9 2 6.2 5.5'
    'M15.5 4.9a3.4 3.4 0 0 1 0 6.2M17.7 14.4c2 .7 3.3 2.5 3.5 5.1"/>',
  ),
  pickup(
    '<path d="M4 16.5v-4l2-5.2A2 2 0 0 1 7.9 6h8.2A2 2 0 0 1 18 7.3l2 5.2v4'
    'M4 12.5h16M4 16.5h16v2.2h-2.8v-2.2M6.8 16.5v2.2H4v-2.2"/>',
  );

  const EventIcon(this.path);
  final String path;

  Widget draw() => SvgPicture.string(
    '<svg viewBox="0 0 24 24" fill="none" stroke="#1B1C20" '
    'stroke-width="1.7" stroke-linecap="round" '
    'stroke-linejoin="round">$path</svg>',
    width: 20.1,
    height: 20.1,
    excludeFromSemantics: true,
  );
}

/// The coloured picture beside an event's name. The contract gives an event
/// no kind, so every event has this one; another picture: change [_picture].
class EventSheetMark extends StatelessWidget {
  const EventSheetMark({super.key});

  static const _picture =
      '<svg viewBox="0 0 24 24"><defs>'
      '<linearGradient id="g" gradientUnits="userSpaceOnUse" '
      'x1="4" y1="4" x2="20" y2="20">'
      '<stop offset="0" stop-color="#8B7BFF"/>'
      '<stop offset="1" stop-color="#5B45E8"/></linearGradient></defs>'
      '<path d="M9 17.5V6.3l10-2.3v11.2" fill="none" stroke="url(#g)" '
      'stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round"/>'
      '<circle cx="6.6" cy="17.5" r="3" fill="url(#g)"/>'
      '<circle cx="16.6" cy="15.2" r="3" fill="url(#g)"/></svg>';

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey<String>('event-details-icon'),
    width: 70,
    height: 70,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFFF0EDFF),
      borderRadius: BorderRadius.circular(20.1),
    ),
    child: SvgPicture.string(
      _picture,
      width: 45.4,
      height: 45.4,
      excludeFromSemantics: true,
    ),
  );
}
