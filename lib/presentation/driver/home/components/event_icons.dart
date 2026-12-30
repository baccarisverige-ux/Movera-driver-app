import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/widgets/movera_page_style.dart';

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

  // Dark mode G7: drawn in the mode's text colour (light = #1B1C20).
  Widget draw() => Builder(
    builder: (context) => SvgPicture.string(
      '<svg viewBox="0 0 24 24" fill="none" stroke="#1B1C20" '
      'stroke-width="1.7" stroke-linecap="round" '
      'stroke-linejoin="round">$path</svg>',
      width: 20.1,
      height: 20.1,
      excludeFromSemantics: true,
      colorFilter: ColorFilter.mode(
        MoveraTokens.of(context).text,
        BlendMode.srcIn,
      ),
    ),
  );
}

/// The ticket beside an event's name (owner 2026-12-25, for every event:
/// the contract gives an event no kind). Phosphor "ticket-duotone", MIT,
/// THIRD_PARTY_NOTICES.md.
class EventSheetMark extends StatelessWidget {
  const EventSheetMark({super.key});

  static const _picture =
      '<svg viewBox="0 0 256 256" fill="#0A84FF">'
      '<path opacity="0.2" d="M200,128a32,32,0,0,0,32,32v32a8,8,0,0,1-8,8H96'
      'V56H224a8,8,0,0,1,8,8V96A32,32,0,0,0,200,128Z"/>'
      '<path d="M232,104a8,8,0,0,0,8-8V64a16,16,0,0,0-16-16H32A16,16,0,0,0,'
      '16,64V96a8,8,0,0,0,8,8,24,24,0,0,1,0,48,8,8,0,0,0-8,8v32a16,16,0,0,0,'
      '16,16H224a16,16,0,0,0,16-16V160a8,8,0,0,0-8-8,24,24,0,0,1,0-48Z'
      'M32,167.2a40,40,0,0,0,0-78.4V64H88V192H32Zm192,0V192H104V64H224V88.8a'
      '40,40,0,0,0,0,78.4Z"/></svg>';

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey<String>('event-details-icon'),
    width: 70,
    height: 70,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF6FAFF), Color(0xFFE3EFFD)],
      ),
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
