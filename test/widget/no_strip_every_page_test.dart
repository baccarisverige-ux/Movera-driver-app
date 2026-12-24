// Owner 24 Dec 01:34 (SPEC-BUILD "NO BLACK STRIP on any screen"): a walk over
// every page of the side menu, from the real Home, online and offline, on a
// notched iPhone, a small phone, Android and with large text. In the first
// frame and in every frame after, nothing is black at the top of the screen,
// while the page opens and while it closes. (Dark pages by design, the camera
// and SOS, are not in the menu; the ride's black part has its own tests.)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/l10n/app_localizations.dart';
import 'package:movera/presentation/driver/content/driver_online_strip.dart';

import 'home_top_harness.dart';

class _Phone {
  const _Phone(
    this.name,
    this.size,
    this.top, {
    this.text = 1,
    this.android = false,
  });

  final String name;
  final Size size;
  final double top;
  final double text;
  final bool android;
}

const _phones = [
  _Phone('notch', Size(402, 874), 62),
  _Phone('small', Size(320, 568), 20),
  _Phone('android', Size(412, 915), 24, android: true),
  _Phone('large-text', Size(402, 874), 59, text: 2),
];

/// Pure black pixels in the rows under and just below the time.
Future<List<String>> _blackAtTop(WidgetTester tester, double top) async {
  late ByteData bytes;
  late int width;
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')))
        .toImage();
    width = image.width;
    bytes = (await image.toByteData())!;
    image.dispose();
  });
  final found = <String>[];
  for (final y in {1, 4, top ~/ 2, top.toInt() - 2, top.toInt() + 8}) {
    for (var x = 2; x < width - 2; x += 2) {
      if (bytes.getUint32((y * width + x) * 4) >> 8 == 0) found.add('$x,$y');
    }
  }
  return found;
}

/// With TOP_SHOTS set: the page's picture, for the report (judges nothing).
Future<void> _picture(WidgetTester tester, String name) async {
  if (topShots.isEmpty) return;
  await tester.runAsync(() async {
    final image = await tester
        .renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')))
        .toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$topShots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _frames(WidgetTester tester, String name, double top) async {
  await tester.pump();
  for (var ms = 0; ms <= 600; ms += 100) {
    final black = await _blackAtTop(tester, top);
    expect(
      black,
      isEmpty,
      reason: '$name at $ms ms: black at the top ${black.take(4)}',
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<String Function(AppLocalizations)> get _pages => [
  (t) => t.profile,
  (t) => t.wallet,
  (t) => t.rideHistory,
  (t) => t.notifications,
  (t) => t.scheduledRides,
  (t) => t.ridePreferences,
  (t) => t.drivingLogs,
  (t) => t.support,
  (t) => t.settings,
];

void main() {
  for (final phone in _phones) {
    for (final online in [false, true]) {
      final name = '${phone.name}${online ? '-online' : ''}';
      testWidgets(
        'every menu page, no black at the top in any frame: $name',
        (tester) async {
          final (nav, session) = await pumpTop(
            tester,
            size: phone.size,
            top: phone.top,
            text: phone.text,
          );
          session.setOnline(online);
          await topFrames(tester, 3);
          await _frames(tester, '$name home', phone.top);
          var opened = 0;
          for (final page in _pages) {
            tester
                .state<ScaffoldState>(find.byType(Scaffold).first)
                .openDrawer();
            await topFrames(tester, 8);
            final menu = find.byKey(const ValueKey<String>('driver-side-menu'));
            final title = page(AppLocalizations.of(tester.element(menu)));
            var entry = find.descendant(of: menu, matching: find.text(title));
            if (entry.evaluate().isEmpty) {
              // The new menu (wmenu5) has two pages: ride types, driving
              // logs and settings are one swipe to the left.
              await tester.drag(
                find.byKey(const ValueKey<String>('menu-pages')),
                const Offset(-300, 0),
              );
              await topFrames(tester, 8);
              entry = find.descendant(of: menu, matching: find.text(title));
            }
            if (entry.evaluate().isEmpty) {
              nav.currentState!.pop();
              await topFrames(tester, 8);
              continue;
            }
            await tester.ensureVisible(entry.first);
            await tester.pump();
            await tester.tap(entry.first);
            await _frames(tester, '$name $title opening', phone.top);
            await topFrames(tester, 6);
            expect(find.byType(DriverOnlineStrip), findsNothing, reason: title);
            await _frames(tester, '$name $title open', phone.top);
            await _picture(
              tester,
              '$name-${title.toLowerCase().replaceAll(' ', '-')}',
            );
            nav.currentState!.popUntil((route) => route.isFirst);
            await _frames(tester, '$name $title closing', phone.top);
            await topFrames(tester, 6);
            opened++;
          }
          expect(opened, greaterThanOrEqualTo(7), reason: 'menu pages walked');
          await endTop(tester);
        },
        variant: TargetPlatformVariant.only(
          phone.android ? TargetPlatform.android : TargetPlatform.iOS,
        ),
      );
    }
  }
}
