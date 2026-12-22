import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/presentation/driver/identity/identity_drawings.dart';

/// Job 33: the pictures of the identity check. To change the drawings for
/// photos, only add files: `assets/images/identity_1` to `identity_5`
/// (.webp, .jpg or .png, crop 35:38), and `identity_6` for "We will check it
/// for you". No code changes. Until 1 to 5 are all there, every picture is
/// the drawing; without a sixth, that one stays a drawing.
Future<Map<int, String>> identityPhotos([AssetBundle? bundle]) async =>
    const {};

/// Picture [page] (0 to 3 the story, 4 "done", 5 "we will check it for you")
/// in its frame.
class IdentityPicture extends StatelessWidget {
  const IdentityPicture(this.page, {super.key, required this.photos});

  final int page;
  final Map<int, String> photos;

  static double heightOf(BuildContext context) =>
      (MediaQuery.sizeOf(context).height * 0.45).clamp(200.0, 380.0);

  @override
  Widget build(BuildContext context) {
    final photo = photos[page];
    return ExcludeSemantics(
      child: SizedBox.expand(
        child: photo == null
            ? IdentityDrawing(page)
            : Image.asset(
                photo,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => IdentityDrawing(page),
              ),
      ),
    );
  }
}
