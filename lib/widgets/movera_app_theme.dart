import 'package:flutter/material.dart';
import 'package:movera/constants/appcolors.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// Dark mode S1: the app's two themes (main.dart's MaterialApp).

/// Light: exactly the theme the app had before dark mode (G3-D7: dialogs in
/// Movera black/green, never default purple), plus the light tokens.
ThemeData moveraLightTheme() {
  final base = ThemeData.light(useMaterial3: true);
  return base
      .copyWith(scaffoldBackgroundColor: AppColor.bg)
      .copyWith(
        dialogTheme: moveraDialogThemeData(base).dialogTheme,
        extensions: const <ThemeExtension<dynamic>>[MoveraTokens.light],
      );
}

/// Dark: the dark tokens (PROPOSAL, see MoveraTokens). Used only when the
/// build flag MOVERA_DARK_MODE is on (DriverAppearance); the screens move
/// to the tokens group by group (plan G1 to G7), dialogs in G7.
ThemeData moveraDarkTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  // G7: snack bars look as today (Material's light-theme snack bar) in both
  // modes; no new colour.
  final today = ThemeData.light(useMaterial3: true).colorScheme;
  return base.copyWith(
    snackBarTheme: SnackBarThemeData(
      backgroundColor: today.inverseSurface,
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(
        color: today.onInverseSurface,
      ),
      actionTextColor: today.inversePrimary,
    ),
    scaffoldBackgroundColor: MoveraTokens.dark.surface,
    // G7: every dialog in the dark Movera look (PROPOSAL).
    dialogTheme: moveraDialogThemeData(base).dialogTheme,
    extensions: const <ThemeExtension<dynamic>>[MoveraTokens.dark],
  );
}
