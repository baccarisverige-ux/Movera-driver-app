import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// LOCK-CLOUD probe (Fable order 2026-12-12): a manual-only BrowserStack
/// session with the sample app, hard time limit, credentials only from the
/// GitHub secrets and never printed.
void main() {
  final workflow = File(
    '.github/workflows/ios-cloud-lock-probe.yml',
  ).readAsStringSync();
  final probe = File('tool/cloud_lock_probe/probe.py').readAsStringSync();

  test('dispatch only: no push, pull_request or schedule trigger', () {
    final on = workflow.substring(
      workflow.indexOf('\non:'),
      workflow.indexOf('\npermissions:'),
    );
    expect(on, contains('workflow_dispatch:'));
    for (final trigger in [
      'push:',
      'pull_request',
      'schedule:',
      'workflow_run',
    ]) {
      expect(on, isNot(contains(trigger)), reason: trigger);
    }
  });

  test('hard time limits: job 8 min, probe 7 min, one device', () {
    expect(workflow, contains('timeout-minutes: 8'));
    expect(workflow, contains('timeout 430 python3'));
    expect(workflow, contains('PROBE_DEADLINE_SECONDS: "420"'));
    expect(RegExp('deviceName').allMatches(probe).length, 1);
  });

  test('secrets only from GitHub secrets, never echoed or printed', () {
    expect(
      workflow,
      contains(r'BROWSERSTACK_USERNAME: ${{ secrets.BROWSERSTACK_USERNAME }}'),
    );
    expect(
      workflow,
      contains(
        r'BROWSERSTACK_ACCESS_KEY: ${{ secrets.BROWSERSTACK_ACCESS_KEY }}',
      ),
    );
    expect(workflow, contains(r'echo "::add-mask::$BROWSERSTACK_ACCESS_KEY"'));
    final echoes = RegExp(
      r'echo[^\n]*\$\{?BROWSERSTACK_(USERNAME|ACCESS_KEY)',
    ).allMatches(workflow).map((m) => m.group(0)).toList();
    expect(echoes, [r'echo "::add-mask::$BROWSERSTACK_ACCESS_KEY']);
    expect(workflow, contains('set +x'));
    // The script reads them into user / key and never prints either.
    final prints = RegExp(r'print\([^\n]*\b(user|key)\b').allMatches(probe);
    expect(prints, isEmpty);
  });

  test('no secret: a notice and a green run', () {
    expect(workflow, contains('::notice::BROWSERSTACK_USERNAME'));
    expect(probe, contains('::notice::BrowserStack credentials'));
    expect(probe, contains('return 0'));
  });

  test(
    "BrowserStack's sample app only: no Movera build, server or account",
    () {
      expect(workflow, contains('BStackSampleApp.ipa'));
      for (final word in [
        'flutter build',
        'MOVERA_',
        'onrender.com',
        'TEST_NUMBERS',
      ]) {
        expect(workflow, isNot(contains(word)), reason: word);
        expect(probe, isNot(contains(word)), reason: word);
      }
    },
  );

  test('the probe steps: passcode, isLocked, lock, status every 60 s, '
      'unlock with the keypad', () {
    expect(probe, contains('"enablePasscode": True'));
    expect(probe, contains('mobile: isLocked'));
    expect(probe, contains('mobile: lock'));
    expect(probe, contains('min(60,'));
    expect(probe, contains('mobile: unlock'));
    expect(probe, contains('PASSCODE = "123456"'));
  });
}
