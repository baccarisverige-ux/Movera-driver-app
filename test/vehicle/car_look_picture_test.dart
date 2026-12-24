import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/car_picture.dart';

/// P3: picture test of our car per colour and kind and the brand logos,
/// to put beside wveh3.png (car 74 pt wide at 393 pt).
void main() {
  testWidgets('car pictures and logos', (t) async {
    t.view.physicalSize = const Size(393 * 3, 420 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    Widget row(String make, String colour, int seats) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          CarPicture(colour: colour, seats: seats),
          const SizedBox(width: 12),
          BrandLogo(make: make),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$make · $colour · $seats',
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Column(
            children: [
              row('Mercedes-Benz', 'Black', 4),
              row('Toyota', 'White', 4),
              row('Volkswagen', 'Svart', 8),
              row('Volvo', 'Silver', 5),
              row('Kia', 'Blå', 4),
              row('Ford', 'Röd', 7),
              row('BYD', 'Grey', 4),
            ],
          ),
        ),
      ),
    );
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    for (final e in find.byType(Image).evaluate()) {
      await t.runAsync(() => precacheImage((e.widget as Image).image, e));
    }
    await t.pumpAndSettle();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/car_look_393.png'),
    );
  });
}
