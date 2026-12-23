import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Owner 2026-12-23 (ANSWERS 19:25): every screen-reader name of the driver
/// app is in the driver's language. This test reads every file under lib/
/// and finds the next name (Semantics label / value / hint, semanticLabel,
/// semanticsLabel, tooltip, Tooltip message, a field's hint, label or
/// helper text) written as English words in quotes instead of `tr.…`.
/// Words inside `${…}` and `$name` are other values and are not read.
///
/// Kept, with the reason: names that are the same in every language (brand
/// names, codes, the unit "min", an IBAN or BIC example).
const _kept = <String>{
  'Apple', 'Google', 'Movera', 'MV-', 'min', //
  'SE45 5000 0000 …', 'ESSESESS',
  // Owner question (REPORT 3A, 19:25 list 2): the date of birth hint has no
  // Swedish or French words yet ("ÅÅÅÅ-MM-DD", "AAAA-MM-JJ" as drafts).
  'YYYY-MM-DD',
};

/// Files that hold no screen: demo data and the API's own error texts.
const _notScreens = <String>{
  'lib/core/api/api_client.dart',
  'lib/core/admin/driver_home_admin_content.dart',
  'lib/core/earnings/earnings.dart',
  'lib/core/logging/crash_catcher.dart',
};

final _name = RegExp(
  r'\b(label|value|hint|semanticLabel|semanticsLabel|semanticsValue|'
  r'semanticsHint|onTapHint|onLongPressHint|tooltip|message|hintText|'
  r'labelText|helperText)\s*:\s*'
  r"'((?:[^'\\]|\\.)*)'",
);

List<String> englishNames() {
  final found = <String>[];
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !f.path.startsWith('lib/l10n/'))
      .where((f) => !_notScreens.contains(f.path));
  for (final file in files) {
    final source = file.readAsStringSync();
    for (final m in _name.allMatches(source)) {
      final text = m.group(2)!;
      if (_kept.contains(text)) continue;
      // Keys and ids (ValueKey('car-make')) are not names.
      final before = source.substring(
        m.start - 12 < 0 ? 0 : m.start - 12,
        m.start,
      );
      if (before.contains('Key(')) continue;
      final words = text
          .replaceAll(RegExp(r'\$\{[^}]*\}'), ' ')
          .replaceAll(RegExp(r'\$\w+'), ' ');
      final english = RegExp(r'[A-Za-zÀ-ÿ]{2,}')
          .allMatches(words)
          .map((w) => w.group(0)!)
          .where((w) => !_kept.contains(w));
      if (english.isEmpty) continue;
      final line = '\n'.allMatches(source.substring(0, m.start)).length + 1;
      found.add('${file.path}:$line ${m.group(1)}: "$text"');
    }
  }
  return found;
}

void main() {
  test('every screen-reader name goes through tr', () {
    expect(englishNames(), isEmpty);
  });
}
