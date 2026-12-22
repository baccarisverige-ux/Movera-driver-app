import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';

/// The two thin weights of Urbanist, loaded when these screens open and
/// never at the start of the app. Without them the app's own weights show.
abstract final class IdentityFonts {
  static const regular = 'UrbanistRegular';
  static const light = 'UrbanistLight';

  static bool loaded = false;

  /// Never fails and never keeps the driver waiting long.
  static Future<void> load() async {
    if (loaded) return;
    try {
      await Future.wait([
        _load(regular, 'assets/fonts/urbanist/Urbanist-400.ttf'),
        _load(light, 'assets/fonts/urbanist/Urbanist-300.ttf'),
      ]).timeout(const Duration(seconds: 3));
      loaded = true;
    } catch (_) {
      // The next opening tries again.
    }
  }

  static Future<void> _load(String family, String asset) =>
      (FontLoader(family)..addFont(rootBundle.load(asset))).load();
}

/// Job 33: white and black, thin Urbanist; green only in the ring.
abstract final class IdentityStyle {
  static TextStyle title() => _thin(
    IdentityFonts.regular,
    AuthText.urbanist(size: 26, weight: FontWeight.w400, height: 1.35),
  );

  static TextStyle text() => _thin(
    IdentityFonts.light,
    AuthText.urbanist(
      size: 15.5,
      weight: FontWeight.w300,
      color: AccountStyle.muted,
      height: 1.35,
    ),
  );

  static TextStyle link() => _thin(
    IdentityFonts.regular,
    AuthText.urbanist(
      size: 14,
      weight: FontWeight.w400,
      color: AccountStyle.muted,
    ),
  );

  static TextStyle _thin(String family, TextStyle style) => style.copyWith(
    fontFamily: family,
    fontFamilyFallback: const [AuthText.fontFamily],
  );
}

/// A centred title with one calm sentence under it.
class IdentityWords extends StatelessWidget {
  const IdentityWords(this.title, this.text, {super.key});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(title, textAlign: TextAlign.center, style: IdentityStyle.title()),
      const SizedBox(height: 6),
      Text(text, textAlign: TextAlign.center, style: IdentityStyle.text()),
    ],
  );
}

/// The sign-up pages' black button, with a lighter label.
class IdentityButton extends StatelessWidget {
  const IdentityButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 54, minWidth: double.infinity),
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: AccountStyle.ink,
        disabledBackgroundColor: AccountStyle.ink.withValues(alpha: 0.35),
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(
              label,
              textAlign: TextAlign.center,
              style: AuthText.urbanist(size: 16, color: Colors.white),
            ),
    ),
  );
}

/// The quiet text button under the black one.
class IdentityLink extends StatelessWidget {
  const IdentityLink(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: IdentityStyle.link(),
    ),
  );
}
