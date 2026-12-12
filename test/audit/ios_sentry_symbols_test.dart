import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Sentry MOVERA-DRIVER-4 (2026-12-12): an app hang on TestFlight build +68
/// showed one "Runner" frame with no function name. The TestFlight workflow
/// uploads the archive's dSYMs to Sentry (contract.json#sentry.nativeSymbols)
/// after the TestFlight upload, with the token from the GitHub secret only,
/// the CLI installed without the token and without install scripts, and the
/// step never turns the build red (Fable review of #753, same step as rider
/// #794, proven on rider build 116).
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

  test('the upload step comes after the TestFlight upload', () {
    expect(upload, isNotEmpty, reason: 'no upload step');
    final symbols = workflow.indexOf(
      '      - name: Upload debug symbols (dSYMs) to Sentry',
    );
    expect(
      symbols,
      greaterThan(workflow.indexOf('      - name: "4. Upload to TestFlight')),
    );
    expect(
      symbols,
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
    expect(upload, contains('set +x'));
    expect(upload, contains(r'echo "::add-mask::$token"'));
    // Never printed: no echo of the token other than the mask.
    final echoes = RegExp(
      r'echo[^\n]*\$(token|SENTRY_AUTH_TOKEN)',
    ).allMatches(upload).map((m) => m.group(0)).toList();
    expect(echoes, [r'echo "::add-mask::$token']);
  });

  test('the CLI is installed without the token and without install '
      'scripts, at an exact version', () {
    expect(upload, contains('SENTRY_CLI_VERSION: 2.58.6'));
    expect(
      upload,
      contains(
        'env -u SENTRY_AUTH_TOKEN npm install --global --ignore-scripts '
        r'--no-audit --no-fund "@sentry/cli@$SENTRY_CLI_VERSION"',
      ),
    );
    expect(upload, isNot(contains('npx')));
  });

  test(
    'never red: no set -e, no exit 1, no ::error::; no secret = a notice',
    () {
      expect(upload, contains('continue-on-error: true'));
      expect(upload, isNot(contains('set -e')));
      expect(upload, isNot(contains('set -euo')));
      expect(upload, isNot(contains('exit 1')));
      expect(upload, isNot(contains('::error::')));
      expect(upload, contains('::notice::SENTRY_AUTH_TOKEN is not set'));
      expect(
        RegExp(r'exit (\d+)').allMatches(upload).map((m) => m.group(1)).toSet(),
        {'0'},
      );
    },
  );

  test('uploads the archive dSYMs as dsym with --wait', () {
    expect(upload, contains('build/ios/archive/Runner.xcarchive/dSYMs'));
    expect(upload, contains(r'debug-files upload --type dsym --wait "$dsyms"'));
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
      '.environment: TestFlight is a production release workflow)', () {
    expect(workflow, contains('--dart-define=SENTRY_ENVIRONMENT=production'));
  });
}
