import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/vehicle/car_look.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// P3: our car of the car's kind in its own colour (wveh3.png). Decorative:
/// the car's name and colour are in the text beside it.
class CarPicture extends StatelessWidget {
  const CarPicture({super.key, this.colour, this.seats, this.width = 74});

  final String? colour;
  final int? seats;
  final double width;

  @override
  Widget build(BuildContext context) {
    final tint = carTintFor(colour);
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        child: Image.asset(
          carPictureAsset(carKindFor(seats)),
          fit: BoxFit.contain,
          color: tint,
          colorBlendMode: tint == null ? null : BlendMode.modulate,
        ),
      ),
    );
  }
}

/// P3: the brand logo of [make] before its name (wveh3.png); nothing when
/// the make has none (only the name is shown). Decorative.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.make, this.size = 18.6, this.color});

  final String? make;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final asset = brandLogoAsset(make);
    if (asset == null) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: SvgPicture.asset(
        asset,
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(
          // The page's ink unless [color]: #1B1C20 in light as before, it
          // follows the mode in dark (G6b).
          color ?? MoveraTokens.of(context).text,
          BlendMode.srcIn,
        ),
      ),
    );
  }
}
