import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Owner 2026-12-31 (about 01:40 UTC, "Dark mode after the release?" ->
/// "iOS and android"): every phone app built for people carries
/// MOVERA_DARK_MODE=true, and so do the CI compile checks that stand for
/// the shipped app; no web build does (the web stays light).
void main() {
  const flag = '--dart-define=MOVERA_DARK_MODE=true';

  /// Every `flutter build <kind>` command in [file], from its line to the
  /// end of its shell continuation (the last line without a trailing `\`).
  List<(int, String, String)> builds(String file) {
    final lines = File('.github/workflows/$file').readAsLinesSync();
    final out = <(int, String, String)>[];
    final kind = RegExp(r'flutter build (\w+)');
    for (var i = 0; i < lines.length; i++) {
      final m = kind.firstMatch(lines[i]);
      if (m == null || lines[i].trimLeft().startsWith('#')) continue;
      final command = StringBuffer(lines[i]);
      var j = i;
      while (lines[j].trimRight().endsWith(r'\') && j + 1 < lines.length) {
        j++;
        command.write('\n${lines[j]}');
      }
      out.add((i + 1, m.group(1)!, command.toString()));
    }
    return out;
  }

  // The phone builds for people, and the CI compiles of the shipped app,
  // by a text unique to each command.
  const phoneBuilds = <String, List<String>>{
    'android-test-apk.yml': [
      'flutter build apk --release', // the test APKs people install
      'flutter build appbundle --release', // the Play App Bundle
      'flutter build apk --debug', // Test Lab device checks
      'flutter build apk --profile', // Test Lab device checks, release speed
    ],
    'ios-testflight.yml': ['flutter build ipa --release'],
    'drider-ci.yml': ['MOVERA_ALLOW_DEBUG_SIGNED_PREVIEW=true flutter build'],
    'drider-ios.yml': ['flutter build ios --release --no-codesign \\'],
  };

  // Builds that are not the app people get: they must fail before Dart
  // matters (no signing key, no maps key) or only write Gradle settings.
  const notTheApp = <String, List<String>>{
    'drider-ci.yml': [
      'flutter build apk --release > /tmp/movera-release.txt',
      'flutter build apk --release > /tmp/movera-maps.txt',
      'flutter build apk --debug --config-only',
    ],
    'drider-ios.yml': ['flutter build ios --release --no-codesign > /tmp'],
  };

  for (final MapEntry(key: file, value: wanted) in phoneBuilds.entries) {
    test('$file: every phone build for people carries the flag', () {
      for (final text in wanted) {
        final matches = builds(file).where((b) => b.$3.contains(text));
        expect(matches, hasLength(1), reason: '$file: $text');
        final (line, _, command) = matches.single;
        if (file == 'ios-testflight.yml') {
          // Through the dark_mode input, on by default.
          expect(command, contains(r'${DARK_DEFINE:+"$DARK_DEFINE"}'));
          final yml = File('.github/workflows/$file').readAsStringSync();
          expect(yml, contains('DARK_DEFINE="$flag"'));
        } else {
          expect(command, contains(flag), reason: '$file:$line');
        }
      }
    });
  }

  test('every phone build in the workflows is listed, so none is missed', () {
    for (final file in Directory('.github/workflows').listSync()) {
      final name = file.uri.pathSegments.last;
      if (!name.endsWith('.yml')) continue;
      for (final (line, kind, command) in builds(name)) {
        if (kind == 'web') continue;
        final listed = [
          ...?phoneBuilds[name],
          ...?notTheApp[name],
        ].where(command.contains);
        expect(listed, hasLength(1), reason: '$name:$line ($kind) not listed');
      }
    }
  });

  test('no web build carries the flag (the web stays light)', () {
    var web = 0;
    for (final file in Directory('.github/workflows').listSync()) {
      final name = file.uri.pathSegments.last;
      if (!name.endsWith('.yml')) continue;
      final text = File(file.path).readAsStringSync();
      for (final (line, kind, command) in builds(name)) {
        if (kind != 'web') continue;
        web++;
        expect(
          command,
          isNot(contains('MOVERA_DARK_MODE')),
          reason: '$name:$line',
        );
      }
      if (name == 'deploy-pages.yml') {
        expect(text, isNot(contains('MOVERA_DARK_MODE')));
      }
    }
    expect(
      web,
      greaterThanOrEqualTo(4),
      reason: 'CI demo + live, Pages live + app',
    );
  });

  test('the builds that are not the app stay as they were', () {
    for (final MapEntry(key: file, value: texts) in notTheApp.entries) {
      for (final text in texts) {
        final m = builds(file).where((b) => b.$3.contains(text));
        expect(m, hasLength(1), reason: '$file: $text');
        expect(m.single.$3, isNot(contains('MOVERA_DARK_MODE')));
      }
    }
  });

  test('the code default stays off (tests and local runs as before)', () {
    final source = File(
      'lib/core/appearance/driver_appearance.dart',
    ).readAsStringSync();
    expect(source, contains("bool.fromEnvironment('MOVERA_DARK_MODE');"));
    expect(source, isNot(contains('defaultValue: true')));
  });
}
