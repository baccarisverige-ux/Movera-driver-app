import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Sentry MOVERA-DRIVER-4 (2026-12-12): an app hang on TestFlight build +68
/// showed one "Runner" frame with no function name. The TestFlight workflow
/// uploads the archive's dSYMs to Sentry (contract.json#sentry.nativeSymbols)
/// with the token from the GitHub secret only, skips with a notice without
/// it, and never stops the build.
void main() {
  final workflow = File(
    '.github/workflows/ios-testflight.yml',
  ).readAsStringSync();

  String step(String name) {
    final start = workflow.indexOf('      - name: $name');
    if (start == -1) return '';
    final next = workflow.indexOf('\n      - name: ', start + 1);
    return workflow.substring(start, next == -1 ? workflow.length : next);
  }

  final upload = step('Upload debug symbols (dSYMs) to Sentry');

  test('the upload step comes after the archive build', () {
    expect(upload, isNotEmpty, reason: 'no upload step');
    expect(
      workflow.indexOf('Upload debug symbols (dSYMs) to Sentry'),
      greaterThan(workflow.indexOf('flutter build ipa --release')),
    );
  });

  test('EU region, org and project; token only from the secret', () {
    expect(upload, contains('SENTRY_URL: https://de.sentry.io'));
    expect(upload, contains('SENTRY_ORG: houssem-baccari'));
    expect(upload, contains('SENTRY_PROJECT: movera-driver'));
    expect(
      upload,
      contains(r'SENTRY_AUTH_TOKEN: ${{ secrets.SENTRY_AUTH_TOKEN }}'),
    );
    expect(upload, contains(r'echo "::add-mask::$token"'));
    // Never printed: no echo of the token other than the mask.
    final echoes = RegExp(
      r'echo[^\n]*\$(token|SENTRY_AUTH_TOKEN)',
    ).allMatches(upload).map((m) => m.group(0)).toList();
    expect(echoes, [r'echo "::add-mask::$token']);
  });

  test('no secret: a notice and the build goes on; a failed upload never '
      'stops the build', () {
    expect(upload, contains('continue-on-error: true'));
    expect(upload, contains('::notice::SENTRY_AUTH_TOKEN is not set'));
    final skip = upload.indexOf('if [ -z "\$token" ]');
    expect(skip, isNot(-1));
    expect(
      upload.substring(skip, upload.indexOf('fi', skip)),
      contains('exit 0'),
    );
  });

  test('uploads the archive dSYMs with the official sentry-cli (pinned)', () {
    expect(upload, contains('build/ios/archive/Runner.xcarchive/dSYMs'));
    expect(upload, contains(r'debug-files upload --wait "$dsyms"'));
    expect(upload, contains(RegExp(r'@sentry/cli@\d+\.\d+\.\d+')));
  });

  test(
    'the release is the one the app reports: movera-driver@<name>+<run>',
    () {
      expect(
        upload,
        contains(r'release="movera-driver@$name+$GITHUB_RUN_NUMBER"'),
      );
      expect(
        workflow,
        contains(
          r'--dart-define=MOVERA_APP_VERSION="$name+$GITHUB_RUN_NUMBER"',
        ),
      );
      expect(
        File('lib/core/logging/sentry_start_app.dart').readAsStringSync(),
        contains(r"release: 'movera-driver@$version'"),
      );
    },
  );

  test('SENTRY_ENVIRONMENT stays production (contract.json#sentry.options'
      '.environment allows production or test only)', () {
    expect(workflow, contains('--dart-define=SENTRY_ENVIRONMENT=production'));
  });
}
