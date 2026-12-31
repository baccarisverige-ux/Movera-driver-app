import 'package:flutter/material.dart';
import 'package:movera/core/logging/crash_reports.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The app version and build number at the very bottom of the menu, small and
/// light, only the number: "1.0.0 (583)" (owner 2026-12-26, approved picture
/// version-small-1.png; until then the last line of the Account page). Read
/// from the build ([driverAppVersion],
/// `--dart-define=MOVERA_APP_VERSION=<version>+<build>` as the crash reports
/// use it); a local build says "dev".
class AppVersionLine extends StatelessWidget {
  const AppVersionLine({super.key, this.raw = driverAppVersion});

  /// `1.0.0+583`; tests pass their own.
  final String raw;

  /// "1.0.0 (583)", "1.0.0" or "dev"; the update prompt's "Installed: …"
  /// line shows it too (BQ-V46).
  static String short(String raw) {
    final parts = CrashReports.splitVersion(raw);
    final build = parts.build;
    return build == null ? parts.version : '${parts.version} ($build)';
  }

  @override
  Widget build(BuildContext context) => Text(
    short(raw),
    key: const ValueKey<String>('menu-app-version'),
    textAlign: TextAlign.center,
    style: MoveraPageText.style(
      9,
      color: MoveraTokens.of(context).versionLine,
    ).copyWith(height: 1.2),
  );
}
