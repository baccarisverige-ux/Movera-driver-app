import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// T21 / Fable D-1 (owner 27 Dec, "permanent solution"): the trip screen
/// has ONE road. Only `trip_screen_road.dart` builds [AcceptRide]; every
/// other place in lib/ calls `tripScreenFor`. A new road that builds the
/// screen its own way could draw another look in the same ride, so this is
/// red the moment one appears.
///
/// It reads the source (like test/l10n/english_only_text_test.dart): no app
/// is started.

const _road = 'lib/presentation/driver/accept ride/trip_screen_road.dart';
const _screen = 'lib/presentation/driver/accept ride/accept_ride.dart';

/// `AcceptRide(` or `AcceptRide.fromPersisted(` / `.fromQueuedWaybill(`
/// used as a call (not inside another word, not after a dot).
final _build = RegExp(
  r'(?<![\w.$])(?:new\s+|const\s+)?AcceptRide(?:\.(fromPersisted|fromQueuedWaybill))?\s*\(',
);

/// What a declaration (not a call) looks like.
final _declaration = RegExp(
  r'^\s*(?:const\s+AcceptRide\(\{|factory\s+AcceptRide\.)',
);

String _withoutComments(String source) => source
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .split('\n')
    .map((line) {
      final at = line.indexOf('//');
      return at < 0 ? line : line.substring(0, at);
    })
    .join('\n');

/// The places in [source] (of [path]) that build the trip screen.
List<String> _roadsIn(String path, String source) {
  final found = <String>[];
  final lines = _withoutComments(source).split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (!_build.hasMatch(line)) continue;
    if (path == _screen && _declaration.hasMatch(line)) continue;
    found.add('$path:${i + 1}: ${line.trim()}');
  }
  return found;
}

void main() {
  test('only trip_screen_road.dart builds the trip screen (AcceptRide)', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .map((file) => file.path.replaceAll(r'\', '/'))
        .where((path) => path != _road);
    final roads = [
      for (final path in files)
        ..._roadsIn(path, File(path).readAsStringSync()),
    ];
    expect(
      roads,
      isEmpty,
      reason:
          'Open the trip screen with tripScreenFor(...) '
          '(trip_screen_road.dart), never with AcceptRide(...) itself:\n'
          '${roads.join('\n')}',
    );
  });

  test('the road is there and builds the screen once', () {
    final road = _withoutComments(File(_road).readAsStringSync());
    expect(road, contains('AcceptRide tripScreenFor('));
    expect(RegExp(r'return AcceptRide\(').allMatches(road), hasLength(1));
  });

  test('the scan itself: it finds a new road and lets the road be', () {
    expect(_roadsIn('lib/x.dart', 'final r = AcceptRide(tripId: t);'), [
      'lib/x.dart:1: final r = AcceptRide(tripId: t);',
    ]);
    expect(
      _roadsIn('lib/x.dart', 'push(AcceptRide.fromPersisted(saved));'),
      hasLength(1),
    );
    expect(
      _roadsIn('lib/x.dart', 'push(AcceptRide.fromQueuedWaybill(r));'),
      hasLength(1),
    );
    expect(_roadsIn('lib/x.dart', 'final r = tripScreenFor(saved);'), isEmpty);
    expect(_roadsIn('lib/x.dart', '// AcceptRide(tripId: t)'), isEmpty);
    expect(_roadsIn('lib/x.dart', 'class MyAcceptRide('), isEmpty);
    expect(_roadsIn(_screen, '  const AcceptRide({'), isEmpty);
    expect(_roadsIn(_screen, '  factory AcceptRide.fromPersisted('), isEmpty);
    expect(_roadsIn(_screen, '    return AcceptRide('), hasLength(1));
  });
}
