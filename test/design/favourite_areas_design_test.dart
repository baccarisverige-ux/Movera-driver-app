import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/scheduled/preferred_areas.dart';
import 'package:movera/presentation/driver/scheduled%20rides/preferred_areas.dart';
import 'package:movera/widgets/movera_page.dart';

import '../scheduled_rides/preferred_areas_fakes.dart';
import 'design_pages_harness.dart';

/// Favourite areas in the new design (approved picture wall3 no. 15).
void main() {
  setUpAll(loadDesignFonts);
  tearDown(() => PreferredAreasStore.saved.value = const []);

  testWidgets('the picture (393 x 852, en); Save sends the same ids', (
    t,
  ) async {
    final api = FakeAreasApi(saved: const [sodermalm, solna]);
    final key = await pumpDesignPage(
      t,
      PreferredAreasScreen(api: api, addresses: FakeAddresses()),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('preferred-area-SE-K-0181')));
    await t.pumpAndSettle();
    await designShot(t, key, 'wall3-15-built');
    expect(find.byType(MoveraCheckRow), findsNWidgets(5));
    // The buttons stand right under the short list, Save above Clear.
    final save = t.getRect(find.byKey(const ValueKey('preferred-areas-save')));
    final clear = t.getRect(
      find.byKey(const ValueKey('preferred-areas-clear')),
    );
    final last = t.getRect(find.byType(MoveraCheckRow).last);
    expect(save.top - last.bottom, inInclusiveRange(30, 50));
    expect(clear.top, greaterThan(save.bottom));
    await t.tap(find.text('Save (3)'));
    await t.pumpAndSettle();
    expect(api.puts.single, ['SE-SDO-SODERMALM', 'SE-K-0184', 'SE-K-0181']);
  });
}
