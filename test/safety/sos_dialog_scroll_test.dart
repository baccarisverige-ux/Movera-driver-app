// L-SOS-DIALOG-SCROLL (safety): at large text the "SOS not sent" dialog did
// not scroll, so its OK button could be out of reach; the same for Home's
// "saved trip cannot be read" dialog. At 320x568 and text 3.12 the dialog
// must lay out without overflow and OK must be on screen and tappable.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/safety/sos_not_sent_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    SosNotSentNotice.instance.resetForTesting();
    DriverAppTexts.language = 'en';
  });

  for (final lang in ['sv', 'fr', 'en']) {
    testWidgets('$lang: SOS not sent, 320x568, text 3.12: OK is in reach', (
      tester,
    ) async {
      DriverAppTexts.language = lang;
      expect(tr.localeName, lang);
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: key,
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(3.12)),
            child: child!,
          ),
          home: const Scaffold(),
        ),
      );
      SosNotSentNotice.instance.attach(() => key.currentContext);
      final shown = SosNotSentNotice.instance.raise();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'no overflow');
      // The whole message is there to read (not cut by the dialog's height),
      // scrolled to if needed.
      final message = find.text(tr.safetySosNotSent);
      await tester.ensureVisible(message);
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(message);
      final full = paragraph.getMaxIntrinsicHeight(paragraph.size.width);
      expect(
        paragraph.size.height,
        greaterThanOrEqualTo(full - 0.5),
        reason: 'the message is cut',
      );
      final ok = find.text(tr.ok);
      await tester.ensureVisible(ok);
      await tester.pumpAndSettle();
      final box = tester.getRect(ok);
      expect(box.bottom, lessThanOrEqualTo(568));
      expect(box.top, greaterThanOrEqualTo(0));
      await tester.tap(ok);
      await tester.pumpAndSettle();
      await shown;
      expect(find.byKey(const ValueKey('sos-not-sent-notice')), findsNothing);
    });
  }

  test('Home: the "saved trip cannot be read" dialog scrolls', () {
    final home = File(
      'lib/presentation/driver/home/home.dart',
    ).readAsStringSync();
    final start = home.indexOf('_offerUnreadableTripClosure(');
    final dialog = home.substring(start, home.indexOf('actions:', start));
    expect(dialog, contains('scrollable: true'));
  });
}
