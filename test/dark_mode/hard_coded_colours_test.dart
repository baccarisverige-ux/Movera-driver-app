import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Dark mode, step 0 (owner order 2026-12-30): the hard-coded colours of
/// the driver app, counted per folder under lib/. A count may only go DOWN.
///
/// Counted: `Color(0x`, `Color.fromARGB(`, `Color.fromRGBO(` and every
/// `Colors.<name>` (white70, black26, grey, red …) except
/// `Colors.transparent`, which looks the same in both modes. A screen that
/// moves to the theme's tokens takes its colours out; a new hard-coded
/// colour makes this test red.
///
/// The baseline is hard_coded_colours.json next to this file and always
/// equals the tree: a folder above it is red, and a folder BELOW it is red
/// too until the baseline is lowered in the same commit (so it can never
/// climb back unseen). Run once with UPDATE_COLOUR_BASELINE=1:
///   UPDATE_COLOUR_BASELINE=1 flutter test test/dark_mode/hard_coded_colours_test.dart
///
/// [paletteHomes] lists the files where colours are meant to live (the
/// light and dark tokens, step 1). They are not counted.
const paletteHomes = <String>{
  // Dark mode S1: the tokens, light and dark (MoveraTokens).
  'lib/widgets/movera_page_style.dart',
  // Dark mode G4: the money screens' own colours, light and dark.
  'lib/widgets/movera_money_colours.dart',
  'lib/widgets/movera_support_colours.dart',
  'lib/widgets/movera_auth_colours.dart',
  // G7: the same token file's values (a part, for the file size rule).
  'lib/widgets/movera_tokens_values.dart',
  // G7: its page colours, page text and safety reds (a part, same rule).
  'lib/widgets/movera_page_text.dart',
};

const baselinePath = 'test/dark_mode/hard_coded_colours.json';

final colourPattern = RegExp(
  r'\bColor\(0x|\bColor\.fromARGB\(|\bColor\.fromRGBO\(|'
  r'\bColors\.(?!transparent\b)\w+',
);

/// Lines that only talk about colours (comments) are not counted.
int countIn(String source) {
  var n = 0;
  for (final line in const LineSplitter().convert(source)) {
    final trimmed = line.trimLeft();
    if (trimmed.startsWith('//')) continue;
    n += colourPattern.allMatches(line).length;
  }
  return n;
}

/// {folder: count} for every folder under lib/ that holds a colour.
Map<String, int> countTree(Directory lib) {
  final out = <String, int>{};
  for (final entity in lib.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final path = entity.path.replaceAll('\\', '/');
    if (paletteHomes.contains(path)) continue;
    final n = countIn(entity.readAsStringSync());
    if (n == 0) continue;
    final folder = path.substring(0, path.lastIndexOf('/'));
    out[folder] = (out[folder] ?? 0) + n;
  }
  return Map.fromEntries(
    out.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
}

/// What is wrong with [now] against [baseline]: a folder that went up, or
/// a new folder with colours.
List<String> grown(Map<String, int> baseline, Map<String, int> now) => [
  for (final e in now.entries)
    if (e.value > (baseline[e.key] ?? 0))
      '${e.key}: ${e.value} hard-coded colours, the baseline allows '
          '${baseline[e.key] ?? 0}. Use the theme tokens instead.',
];

/// Folders that went down: the baseline must follow them (update mode).
List<String> shrunk(Map<String, int> baseline, Map<String, int> now) => [
  for (final e in baseline.entries)
    if ((now[e.key] ?? 0) < e.value)
      '${e.key}: ${e.value} -> ${now[e.key] ?? 0}',
];

void main() {
  test('the counter counts every kind and skips comments', () {
    expect(
      countIn('''
const a = Color(0xFF000000);
final b = Colors.white; final c = Colors.black26;
final d = Color.fromARGB(255, 1, 2, 3) ?? Color.fromRGBO(1, 2, 3, 1);
// Color(0xFFFFFFFF) in a comment
final e = Colors.white70;
final f = Colors.grey.shade300 ?? Colors.red ?? Colors.green;
final g = Colors.transparent; // not counted: the same in both modes
final h = MoveraPageColors.ink; // not counted: a token, not Colors.
'''),
      9,
    );
  });

  test('a folder that goes up is red, one that goes down is green', () {
    const base = {'lib/a': 3, 'lib/b': 2};
    expect(grown(base, {'lib/a': 3, 'lib/b': 2}), isEmpty);
    expect(grown(base, {'lib/a': 2, 'lib/b': 2}), isEmpty);
    expect(grown(base, {'lib/a': 4, 'lib/b': 2}), hasLength(1));
    expect(grown(base, {'lib/a': 3, 'lib/c': 1}), hasLength(1));
    expect(shrunk(base, {'lib/a': 1}), ['lib/a: 3 -> 1', 'lib/b: 2 -> 0']);
  });

  test('hard-coded colours under lib/ only go down (dark mode step 0)', () {
    final now = countTree(Directory('lib'));
    final file = File(baselinePath);
    if (Platform.environment['UPDATE_COLOUR_BASELINE'] == '1') {
      final old = file.existsSync()
          ? Map<String, int>.from(jsonDecode(file.readAsStringSync()) as Map)
          : <String, int>{};
      // Update only lowers: a folder that grew is still red, nothing written.
      final up = old.isEmpty ? const <String>[] : grown(old, now);
      expect(up, isEmpty, reason: up.join('\n'));
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(now)}\n',
      );
      return;
    }
    final baseline = Map<String, int>.from(
      jsonDecode(file.readAsStringSync()) as Map,
    );
    final up = grown(baseline, now);
    expect(up, isEmpty, reason: up.join('\n'));
    final down = shrunk(baseline, now);
    expect(
      down,
      isEmpty,
      reason:
          'Fewer hard-coded colours: lower the baseline in this commit, run '
          'with UPDATE_COLOUR_BASELINE=1:\n${down.join('\n')}',
    );
  });
}
