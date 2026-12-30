import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Dark mode S9 (B3): the TestFlight workflow has ONE new manual input,
/// dark_mode, off by default. On: the build adds MOVERA_DARK_MODE=true and
/// an EMPTY Map ID for that build only (owner 2026-12-30: "Build without
/// Map ID"). Off: the build is exactly as before.
void main() {
  const path = '.github/workflows/ios-testflight.yml';
  final text = File(path).readAsStringSync();

  test('one boolean input, off by default', () {
    final inputs = text.substring(
      text.indexOf('    inputs:'),
      text.indexOf('permissions:'),
    );
    expect(
      RegExp(
        r"      dark_mode:\n        description: '[^']+'\n"
        r'        type: boolean\n        default: false\n',
      ).hasMatch(inputs),
      isTrue,
    );
    // The upload input is still there, as before.
    expect(inputs, contains('      upload:'));
  });

  test('the build step reads it and passes the flag only when on', () {
    expect(text, contains(r'DARK_MODE: ${{ inputs.dark_mode }}'));
    final build = text.substring(text.indexOf('flutter build ipa --release'));
    final command = build.substring(0, build.indexOf('rm -f ios/Flutter'));
    expect(command, contains(r'${DARK_DEFINE:+"$DARK_DEFINE"}'));
    expect(
      command,
      contains(r'--dart-define=MOVERA_GOOGLE_MAP_ID="${MAP_ID:-}"'),
    );
  });

  Future<String> run(String darkMode) async {
    final start = text.indexOf('          DARK_DEFINE=""');
    final end = text.indexOf('          fi\n', start) + '          fi\n'.length;
    expect(start, greaterThan(0));
    final lines = text.substring(start, end);
    final result = await Process.run('bash', [
      '-c',
      'set -euo pipefail\nMAP_ID=abc123\nDARK_MODE="$darkMode"\n$lines'
          r'echo "map=[${MAP_ID:-}] define=[${DARK_DEFINE:-}]"',
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return (result.stdout as String).trim();
  }

  test('off (the default run): the Map ID stays, no dark flag', () async {
    expect(await run('false'), 'map=[abc123] define=[]');
    expect(await run(''), 'map=[abc123] define=[]');
  });

  test('on: only the dark flag; the Map ID stays (owner 18:50 UTC: light '
      '= the usual cloud map, the app drops it by night itself)', () async {
    expect(
      await run('true'),
      'map=[abc123] define=[--dart-define=MOVERA_DARK_MODE=true]',
    );
  });
}
