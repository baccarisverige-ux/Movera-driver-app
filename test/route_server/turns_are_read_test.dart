// The route server's real answers, driven from start to end through the
// app's own route and navigation code. Counts what the bar shows for every
// step. Map data © OpenStreetMap contributors.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/location/driver_location_repository.dart';
import 'package:movera/core/navigation/navigation_controller.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/road_route_service.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/presentation/driver/accept%20ride/adaptive_trip_island.dart';
import 'package:movera/presentation/driver/accept%20ride/navigation_instruction_banner.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_top.dart';

import '../large_text_walk/large_text_sweep.dart' show loadRealFonts;

/// A folder for the counts and pictures (local use), and a font file with
/// Arabic letters, as a phone has.
const _out = String.fromEnvironment('TURNS_OUT');
const _arabicFont = String.fromEnvironment('ARABIC_FONT');

typedef _Json = Map<String, dynamic>;

List<File> _files() =>
    Directory('test/route_server/answers')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

GeoPoint _point(dynamic p) =>
    GeoPoint((p[1] as num).toDouble(), (p[0] as num).toDouble());

List<_Json> _steps(_Json answer) => [
  for (final leg in answer['routes'][0]['legs'] as List)
    for (final step in leg['steps'] as List) step as _Json,
];

double _length(List<GeoPoint> line) {
  var sum = 0.0;
  for (var i = 1; i < line.length; i++) {
    sum += line[i - 1].distanceMetersTo(line[i]);
  }
  return sum;
}

typedef _Seen = ({double along, NavigationBanner banner});

/// Drives the whole line, a place at least every [every] metres.
Future<List<_Seen>> _drive(_Json answer, {double every = 2}) async {
  final routes = RoadRouteService(
    api: ApiClient(
      client: MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(jsonEncode(answer)),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
      baseUri: Uri.parse('https://api.movera.test'),
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  );
  final line = [
    for (final p in answer['routes'][0]['geometry']['coordinates'] as List)
      _point(p),
  ];
  final navigation = NavigationController(routeRepository: routes)
    ..setStage(ActiveRideStage.onTrip)
    ..setVehicle(DriverLocation(point: line.first, headingDegrees: 0));
  final seen = <_Seen>[];
  try {
    await navigation.ensureRoute(origin: line.first, destination: line.last);
    var along = 0.0;
    void look(GeoPoint at, double heading) {
      navigation.setVehicle(DriverLocation(point: at, headingDegrees: heading));
      seen.add((along: along, banner: navigation.snapshot.banner!));
    }

    look(line.first, 0);
    for (var i = 1; i < line.length; i++) {
      final a = line[i - 1], b = line[i];
      final d = a.distanceMetersTo(b);
      if (d == 0) continue;
      final parts = math.max(1, (d / every).ceil());
      final start = along;
      final heading =
          math.atan2(
            (b.longitude - a.longitude) * math.cos(a.latitude * math.pi / 180),
            b.latitude - a.latitude,
          ) *
          180 /
          math.pi;
      for (var k = 1; k <= parts; k++) {
        along = start + d * k / parts;
        look(
          GeoPoint(
            a.latitude + (b.latitude - a.latitude) * k / parts,
            a.longitude + (b.longitude - a.longitude) * k / parts,
          ),
          (heading + 360) % 360,
        );
      }
    }
  } finally {
    navigation.dispose();
    routes.dispose();
  }
  return seen;
}

void main() {
  tearDown(DriverAppTexts.reset);

  test('every step of the real answers gets its symbol and distance', () async {
    final files = _files();
    expect(files, hasLength(60));
    final report = StringBuffer();
    final shown = <String, Map<String, int>>{},
        lists = <String, List<String>>{};
    final counts = <String, int>{};
    void count(String what, [int n = 1]) =>
        counts[what] = (counts[what] ?? 0) + n;
    void list(String what, String row) => (lists[what] ??= []).add(row);

    for (final file in files) {
      final id = file.uri.pathSegments.last.replaceAll('.json', '');
      final area = id.split('-').first;
      final answer = jsonDecode(file.readAsStringSync()) as _Json;
      final steps = _steps(answer);
      final seen = await _drive(answer);
      // Where each step begins, from the answer alone.
      final starts = <double>[];
      var along = 0.0;
      for (final s in steps) {
        starts.add(along);
        along += _length([
          for (final p in s['geometry']['coordinates'] as List) _point(p),
        ]);
      }
      String? circlePicture;
      for (var k = 1; k < steps.length; k++) {
        final m = steps[k]['maneuver'] as _Json;
        final type = '${m['type']}', modifier = '${m['modifier'] ?? '-'}';
        // The bar's distance plus the place driven to is the turn it means.
        final mine = [
          for (final v in seen)
            if (v.banner.distanceMeters != null &&
                v.along > starts[k - 1] + 4 &&
                v.along <= starts[k] &&
                (v.along + v.banner.distanceMeters! - starts[k]).abs() <= 1.5)
              v,
        ];
        count('$area steps');
        final known = RouteManeuverTypeX.fromOsrm(type);
        final where =
            '$id step ${k + 1}: $type, $modifier, '
            '${(steps[k]['distance'] as num).round()} m, '
            'after ${(starts[k] - starts[k - 1]).round()} m';
        if (known == RouteManeuverType.unknown) list('kinds not known', where);
        if (mine.isEmpty) {
          final short = starts[k] - starts[k - 1] <= 5;
          count(
            short
                ? '$area no bar: the step before is 5 m or less'
                : '$area NO BAR',
          );
          final there = [
            for (final v in seen)
              if (v.along > starts[k - 1] && v.along <= starts[k])
                '${(v.along - starts[k - 1]).round()}m: ${v.banner.symbol.name}'
                    ' in ${v.banner.distanceMeters?.toStringAsFixed(1)}',
          ];
          list(
            short ? 'no bar, step before too short' : 'NO BAR',
            '$where; shown: ${there.join(' | ')}',
          );
          continue;
        }
        count('$area with symbol and distance');
        final symbols = {for (final v in mine) v.banner.symbol};
        if (symbols.length > 1) list('symbol changes', '$where: $symbols');
        final banner = mine.last.banner;
        final picture = banner.symbol.isRoundabout
            ? RideTopIcons.roundabout(banner, banner.exitNumber).$1
            : RideTopIcons.maneuver(banner.symbol) ?? '(the point itself)';
        (shown['$type, $modifier'] ??= {}).update(
          '${banner.symbol.name} / $picture',
          (n) => n + 1,
          ifAbsent: () => 1,
        );
        final side = modifier.contains('left')
            ? 'left'
            : modifier.contains('right')
            ? 'right'
            : '';
        final other = side == 'left' ? 'Right' : 'Left';
        if (side.isNotEmpty &&
            !banner.symbol.isRoundabout &&
            (banner.symbol.name.contains(other) ||
                banner.symbol.name == other.toLowerCase())) {
          count('$area ARROW TO THE OTHER SIDE');
          list('ARROW TO THE OTHER SIDE', '$where: ${banner.symbol}');
        }
        if (type == 'roundabout' || type == 'rotary') {
          circlePicture = picture;
          count('$area roundabouts');
          if (banner.exitNumber == null) count('$area roundabout, no exit');
          if (banner.exitAngleDegrees == null) {
            count('$area roundabout, no angle');
          }
        }
        if (type.startsWith('exit r')) {
          count('$area roundabout ways out');
          if (circlePicture != null && circlePicture != picture) {
            count('$area roundabout picture changes inside the circle');
            list(
              'roundabout picture changes inside the circle',
              '$where: exit ${m['exit']}, $circlePicture then $picture',
            );
          }
        }
        if (banner.lanes.isNotEmpty) count('$area with lanes to show');
      }
      if (seen.any((v) => v.banner.status != null)) list('a status shown', id);
    }

    for (final e
        in (counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) {
      report.writeln('${e.key}: ${e.value}');
    }
    report.writeln('\nWHAT THE BAR SHOWS (step -> symbol / picture)');
    for (final e
        in (shown.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) {
      report.writeln('  ${e.key} -> ${e.value}');
    }
    for (final e in lists.entries) {
      report.writeln('\n${e.key} (${e.value.length})');
      e.value.forEach(report.writeln);
    }
    if (_out.isNotEmpty) {
      File('$_out/app-reads.txt').writeAsStringSync('$report');
    }
    expect(lists['NO BAR'] ?? const [], isEmpty);
    expect(lists['ARROW TO THE OTHER SIDE'] ?? const [], isEmpty);
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('a kind or modifier the app does not know', () async {
    final base = jsonDecode(_files().first.readAsStringSync()) as _Json;
    final out = StringBuffer();
    for (final (type, modifier) in const [
      ('use lane', 'left'),
      ('something new', 'right'),
      ('something new', null),
      ('turn', 'hard left'),
      ('turn', null),
    ]) {
      final answer = jsonDecode(jsonEncode(base)) as _Json;
      final step = _steps(answer)[1]['maneuver'] as _Json;
      step['type'] = type;
      modifier == null ? step.remove('modifier') : step['modifier'] = modifier;
      final banner = (await _drive(answer))
          .firstWhere(
            (v) =>
                v.banner.symbol != NavigationBannerSymbol.depart && v.along > 5,
          )
          .banner;
      out.writeln(
        '$type, ${modifier ?? 'no modifier'} -> ${banner.symbol.name}: "${banner.primary}"',
      );
      // Point 7 (owner, 26 Dec 21:17 local): a kind the app does not know
      // shows no arrow and no turn words; a known kind keeps today's words.
      final unknown =
          RouteManeuverTypeX.fromOsrm(type) == RouteManeuverType.unknown;
      final arrow = RideTopIcons.maneuver(banner.symbol) != null;
      expect(
        unknown ? banner.goalPicture || !arrow : arrow,
        isTrue,
        reason: '$type, $modifier',
      );
      if (unknown) {
        expect(banner.primary, isNot(contains('Turn')));
        expect(banner.primary, isNot(contains('Continue')));
      } else {
        expect(banner.primary, startsWith('Continue'));
      }
    }
    if (_out.isNotEmpty) {
      File('$_out/app-unknown.txt').writeAsStringSync('$out');
    }
  });

  testWidgets('what the bar looks like', (t) async {
    if (_out.isEmpty) return;
    await t.runAsync(() async {
      await loadRealFonts();
      final arabic = FontLoader('Arabic')
        ..addFont(
          Future.value(
            ByteData.sublistView(File(_arabicFont).readAsBytesSync()),
          ),
        );
      await arabic.load();
    });
    final wanted = <String, NavigationBanner>{};
    await t.runAsync(() async {
      for (final file in _files()) {
        final id = file.uri.pathSegments.last.replaceAll('.json', '');
        final area = id.split('-').first;
        for (final v in await _drive(
          jsonDecode(file.readAsStringSync()) as _Json,
          every: 60,
        )) {
          final b = v.banner;
          if (b.symbol.isArrival || (b.distanceMeters ?? 0) < 60) continue;
          final arabic = RegExp('[\u0600-\u06ff]').hasMatch(b.roadName ?? '');
          if (area == 'TUN' && !arabic) continue;
          final kind = b.symbol.isRoundabout ? 'roundabout' : b.symbol.name;
          if (kind == 'roundabout' || kind == 'left' || kind == 'right') {
            wanted.putIfAbsent('$area-$kind', () => b);
          }
        }
      }
    });
    // One roundabout, on the way in and inside: the picture must be the same.
    await t.runAsync(() async {
      final file = _files().firstWhere((f) => f.path.contains('IDF-long-27'));
      NavigationBanner? before;
      for (final v in await _drive(
        jsonDecode(file.readAsStringSync()) as _Json,
      )) {
        final b = v.banner;
        if (!b.symbol.isRoundabout || b.exitNumber != '4') continue;
        if (b.exitAngleDegrees != null && (b.distanceMeters ?? 0) > 30) {
          before = b;
        }
        if (b.exitAngleDegrees == null && before != null) {
          wanted['ROUND-1-before'] = before;
          wanted['ROUND-2-inside'] = b;
          break;
        }
      }
    });
    t.view.physicalSize = const Size(402 * 3, 100 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    for (final MapEntry(key: name, value: banner) in wanted.entries) {
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Roboto',
            fontFamilyFallback: const ['Arabic'],
          ),
          home: RepaintBoundary(
            key: key,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(402, 100)),
              child: Material(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: AdaptiveTripIsland(
                    banner: banner,
                    status: '',
                    navigationStatus: null,
                    address: 'Centre',
                    arrival: null,
                    arrived: false,
                    pointKind: ArrivalPointKind.destination,
                    detail: '',
                    eta: '2 min',
                    progress: .4,
                    waitingMessage: '',
                    lastTripLabel: '',
                    onRadar: () {},
                    onMenu: () {},
                    onSearch: () {},
                    onHistory: () {},
                    onRoute: () {},
                    onSafety: () {},
                    onWait: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pump(const Duration(seconds: 1));
      await t.runAsync(() async {
        final box =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await box.toImage(pixelRatio: 3);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '$_out/bar-$name.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
  });
}
