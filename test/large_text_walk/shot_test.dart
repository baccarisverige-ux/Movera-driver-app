// Job 35: a picture of one page (the walk's own setup), for the report.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/presentation/driver/scheduled%20rides/scheduled_rides.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'large_text_live_pages.dart';
import 'large_text_pages.dart';
import 'large_text_sweep.dart';
import '../../integration_test/headless_map_platform.dart';

void main() {
  setUpAll(() async {
    await loadRealFonts();
    // Pictures only: the icons' own font (the checks run without it).
    final root = Platform.environment['FLUTTER_ROOT'];
    final icons = File(
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(icons.readAsBytesSync())),
          ))
          .load();
    }
    // The new design's pages are in Inter (MoveraPageText).
    final inter = FontLoader('Inter');
    for (final w in ['400', '500', '600']) {
      final file = File('assets/fonts/inter/Inter-$w.ttf');
      if (file.existsSync()) {
        inter.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await inter.load();
    GoogleMapsFlutterPlatform.instance = HeadlessMapPlatform();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    DriverAppTexts.language = 'en';
    ScheduledRideStore.reset();
  });
  const shots = String.fromEnvironment('SHOTS');
  const out = String.fromEnvironment('OUT', defaultValue: 'shots');
  for (final shot in shots.split(',').where((s) => s.isNotEmpty)) {
    // Page:width:height:text:language[:scroll]
    final p = shot.split(':');
    testWidgets(shot, (t) async {
      DriverAppTexts.language = p[4];
      final size = Size(double.parse(p[1]), double.parse(p[2]));
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(fontFamily: 'Roboto'),
            locale: Locale(p[4]),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(double.parse(p[3]))),
              child: child!,
            ),
            home: ScreenUtilInit(
              designSize: const Size(390, 844),
              builder: (_, _) => {...demoPages, ...livePages}[p[0]]!(),
            ),
          ),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      if (p.length > 5) {
        final states =
            t
                .stateList<ScrollableState>(find.byType(Scrollable))
                .where((s) => s.axisDirection == AxisDirection.down)
                .toList()
              ..sort(
                (a, b) => b.position.viewportDimension.compareTo(
                  a.position.viewportDimension,
                ),
              );
        states.first.position.jumpTo(
          double.parse(p[5]).clamp(0, states.first.position.maxScrollExtent),
        );
        await t.pump(const Duration(milliseconds: 100));
      }
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        Directory(out).createSync(recursive: true);
        File(
          '$out/${shot.replaceAll(':', '_')}.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
    });
  }
}
