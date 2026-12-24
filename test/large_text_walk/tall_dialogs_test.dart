// Job 35 (3A found it, answer of 2026-12-22 23:30): at 320x568 and text
// 3.12 the long French dialogs are taller than the screen. From text 1.6 a
// dialog scrolls and its buttons are always on the screen; up to 1.5 it is
// as before. The dialogs a test can open as the app does.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/account/driver_country_screen.dart';
import 'package:movera/presentation/driver/account/fleet_actions.dart';
import 'package:movera/presentation/driver/home/components/radar_hold_off.dart';
import 'package:movera/presentation/driver/push/push_explanation.dart';
import 'package:movera/widgets/movera_dialog_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'large_text_sweep.dart';

final _dialogs = <String, void Function(BuildContext)>{
  'Go offline': (c) => showGoOfflineConfirm(c),
  'Notifications': (c) => showPushExplanation(c),
  'Leave without saving': (c) => confirmLeaveWithoutSaving(c),
  'Log out without saving': (c) => confirmLogOutWithoutSaving(c),
  'Leave the fleet': (c) => confirmAccountAction(
    c,
    question: tr.fleetLeaveQ('Nord Taxi'),
    yes: tr.fleetLeave,
  ),
  'Movera confirm': (c) => showMoveraConfirm(
    c,
    title: tr.startCompanyTitle,
    body: tr.startCompanyIntro,
    cancel: tr.stay,
    confirm: tr.startCompanyTitle,
  ),
};

void main() {
  setUpAll(loadRealFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DriverAppTexts.language = 'en');

  for (final MapEntry(key: name, value: open) in _dialogs.entries) {
    for (final text in const [1.6, 2.0, 3.12]) {
      testWidgets('$name, 320x568, text $text: no overflow, every button '
          'on the screen', (t) async {
        for (final language in const ['fr', 'sv', 'en']) {
          DriverAppTexts.language = language;
          t.view.physicalSize = const Size(320, 568);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final overflows = <String>[];
          final previous = FlutterError.onError;
          FlutterError.onError = (d) {
            if (d.exceptionAsString().contains('overflowed')) {
              overflows.add(
                '$language ${d.exceptionAsString().split('\n').first}',
              );
            } else {
              previous?.call(d);
            }
          };
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(fontFamily: 'Roboto'),
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(text)),
                child: child!,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      key: const ValueKey('open'),
                      onPressed: () => open(context),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.tap(find.byKey(const ValueKey('open')));
          await t.pumpAndSettle();
          FlutterError.onError = previous;
          // The fleet's question is a sheet (approved picture wall1 no. 3).
          final dialog = find.byType(
            name == 'Leave the fleet' ? BottomSheet : AlertDialog,
          );
          expect(dialog, findsOneWidget, reason: language);
          expect(overflows, isEmpty);
          final buttons = find.descendant(
            of: dialog,
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          );
          expect(buttons, findsWidgets, reason: language);
          for (final button in buttons.evaluate()) {
            final rect = t.getRect(find.byWidget(button.widget));
            expect(
              rect.top >= 0 && rect.bottom <= 568,
              isTrue,
              reason: '$language $name button at $rect',
            );
          }
        }
      });
    }
  }
}
