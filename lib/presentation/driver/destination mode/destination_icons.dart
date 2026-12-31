import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The thin black line icons of the picture, on its 24 x 24 field.
enum DestinationIcon {
  back('<path d="M14.5 5l-7 7 7 7"/>'),
  search('<circle cx="11" cy="11" r="6.8"/><path d="M16.2 16.2L21 21"/>'),
  recent(
    '<path d="M3.5 12a8.5 8.5 0 1 0 2.7-6.2L3.5 8.3"/>'
    '<path d="M3.5 3.8v4.5H8M12 7.5V12l3 2"/>',
  ),
  place(
    '<path d="M12 21.5c4.2-4.3 7-7.8 7-11.5a7 7 0 1 0-14 0'
    'c0 3.7 2.8 7.2 7 11.5z"/><circle cx="12" cy="10" r="2.5"/>',
  ),
  chevron('<path d="M9.5 5l7 7-7 7"/>'),
  way('<path d="M4.5 20V9.5A4.5 4.5 0 0 1 9 5h10M15.5 1.5L19 5l-3.5 3.5"/>'),
  clear('<path d="M6 6l12 12M18 6L6 18"/>');

  const DestinationIcon(this.path);
  final String path;

  /// [color] by default: the mode's text colour (dark mode G7).
  Widget draw(double size, {Color? color}) => color != null
      ? _draw(size, color)
      : Builder(
          builder: (context) => _draw(size, MoveraTokens.of(context).text),
        );

  Widget _draw(double size, Color color) => SvgPicture.string(
    '<svg viewBox="0 0 24 24" fill="none" stroke="#000" '
    'stroke-width="1.7" stroke-linecap="round" '
    'stroke-linejoin="round">$path</svg>',
    key: ValueKey<String>('destination-icon-$name'),
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}
