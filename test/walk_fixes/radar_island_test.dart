import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/home_island.dart';
import 'package:movera/presentation/driver/home/components/reservation_island_face.dart';

/// Walk 2026-12-24 point 7 (REPORT-B, picture 28 beside wrad12.png): the
/// Radar island shows the grey radar sign (wradar12.cjs: radar-2-bold,
/// #8E939C) and one line "3 offers · radar" in the island's dark words; it
/// showed a blue "i" and a grey "· radar".
void main() {
  testWidgets('the grey radar sign and one line of dark words', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: DigitalRadarOffersFace(count: 3))),
      ),
    );
    final sign = tester.widget<SvgPicture>(
      find.byKey(const ValueKey<String>('island-radar-offers-icon')),
    );
    expect(
      (sign.bytesLoader as SvgAssetLoader).assetName,
      'assets/icons/solar_radar_2_bold.svg',
    );
    expect(
      sign.colorFilter,
      const ColorFilter.mode(Color(0xFF8E939C), BlendMode.srcIn),
    );
    final span = tester
        .widget<Text>(find.byKey(const ValueKey<String>('island-radar-offers')))
        .textSpan!;
    expect(span.toPlainText(), '3 offers · radar');
    expect((span as TextSpan).children, isNull);
    expect(span.style!.color, HomeIslandLook.ink);
  });
}
