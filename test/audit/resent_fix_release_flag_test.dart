import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Owner 2026-12-12 ("make everything on, we test"): the release builds send
/// `resentAt` (contract v0.18.218, `contract.json#staleFix`), which the app
/// does only when built with `MOVERA_MARK_RESENT_FIX=true`
/// (lib/core/live/fix_freshness.dart, `FixFreshnessFlags.markResent`).
void main() {
  const flag = '--dart-define=MOVERA_MARK_RESENT_FIX=true';

  int count(String workflow) =>
      flag.allMatches(File(workflow).readAsStringSync()).length;

  test('the TestFlight IPA is built with the flag', () {
    final text = File(
      '.github/workflows/ios-testflight.yml',
    ).readAsStringSync();
    expect(count('.github/workflows/ios-testflight.yml'), 1);
    final build = text.substring(text.indexOf('flutter build ipa --release'));
    expect(build.substring(0, build.indexOf(flag)), isNot(contains('\n\n')));
  });

  test('the Android release APK and App Bundle are built with the flag; '
      'debug and profile builds are not', () {
    const path = '.github/workflows/android-test-apk.yml';
    final text = File(path).readAsStringSync();
    expect(count(path), 2);
    for (final command in [
      'flutter build apk --release',
      'flutter build appbundle --release',
    ]) {
      final start = text.indexOf(command);
      final end = text.indexOf('\n\n', start);
      final next = text.indexOf('flutter build', start + command.length);
      final block = text.substring(
        start,
        [end, next].where((i) => i > 0).reduce((a, b) => a < b ? a : b),
      );
      expect(block, contains(flag), reason: command);
    }
    for (final command in [
      'flutter build apk --debug',
      'flutter build apk --profile',
    ]) {
      final start = text.indexOf(command);
      final next = text.indexOf('flutter build', start + command.length);
      final block = text.substring(start, next > 0 ? next : text.length);
      expect(block, isNot(contains(flag)), reason: command);
    }
  });
}
