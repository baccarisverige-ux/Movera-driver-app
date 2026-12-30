import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/widgets/responsive_size.dart';

// ignore: must_be_immutable
class TextWidget extends StatelessWidget {
  String? text;
  double? fontSize;
  Color? color;
  TextAlign? textAlign;
  double? letterSpacing;
  Paint? foreground;
  FontWeight fontWeight;
  bool isItalic;

  TextWidget({
    super.key,
    this.text,
    this.fontSize,
    this.color,
    this.textAlign,
    this.letterSpacing,
    this.foreground,
    this.fontWeight = FontWeight.w500,
    this.isItalic = false,
  });

  @override
  Widget build(BuildContext context) {
    // From text 1.6 its words stay whole.
    return KeepWordsText(
      text!,
      textAlign: textAlign,
      style: GoogleFonts.poppins(
        foreground: foreground,
        letterSpacing: letterSpacing,
        fontSize: ResSize.setSp(fontSize!),
        fontWeight: fontWeight,
        // Dark mode S9: no colour given reads the mode's old title colour
        // (light 333333, as before); a paint in [foreground] keeps none.
        color:
            color ??
            (foreground == null ? MoveraTokens.of(context).legacyTitle : null),
        fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
      ),
    );
  }
}
