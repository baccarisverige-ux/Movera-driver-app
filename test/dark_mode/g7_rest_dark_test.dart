import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/safety/sos_contacts_sms.dart';
import 'package:movera/core/session/driver_runtime_config.dart';
import 'package:movera/core/session/driver_runtime_scope.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/notifications/server_notifications_screen.dart';
import 'package:movera/presentation/driver/profile/delete_account.dart';
import 'package:movera/presentation/driver/profile/legal_document.dart';
import 'package:movera/presentation/driver/profile/my_public_profile.dart';
import 'package:movera/presentation/driver/profile/profile.dart';
import 'package:movera/presentation/driver/settings/accessibility/accessibility.dart';
import 'package:movera/presentation/driver/settings/emergency_contacts.dart';
import 'package:movera/presentation/driver/settings/settings.dart';
import 'package:movera/presentation/driver/settings/sound%20&%20voice/sound_voice.dart';
import 'package:movera/presentation/driver/settings/trip_settings.dart';
import 'package:movera/widgets/movera_app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design/design_pages_harness.dart';
import 'contrast_harness.dart';
import 'g7_pages.dart';

/// Dark mode G7: the rest of the app (Profile, My profile, delete account,
/// the legal pages, Notifications, App settings and its pages, shared
/// dialogs and sheets) follows the mode: in dark no page keeps a light
/// ground, and every text reads (4.5:1, icons 3:1). Light is today exactly:
/// a text below 4.5:1 today is allowed only when written in [_lightToday].
/// Pictures for the owner when DARK_SHOTS is set (never in CI).
void main() {
  final shots = Platform.environment['DARK_SHOTS'];
  final light = moveraLightTheme();
  final dark = moveraDarkTheme();

  setUpAll(() async {
    await loadDesignFonts();
    if (shots != null) {
      final roboto = FontLoader('Roboto');
      for (final w in ['400', '500', '600']) {
        roboto.addFont(
          Future.value(
            ByteData.sublistView(
              File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
            ),
          ),
        );
      }
      await roboto.load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<GlobalKey> pump(WidgetTester t, Widget page, ThemeMode mode) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: light,
          darkTheme: dark,
          themeMode: mode,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(top: 59, bottom: 34),
              viewPadding: const EdgeInsets.only(top: 59, bottom: 34),
            ),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await settle(t);
    return key;
  }

  /// The share of the screen that is light (luminance above .5): a page
  /// left light in dark mode shows up here even when its texts read.
  Future<double> lightShare(WidgetTester t, GlobalKey key) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    return (await t.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      var lit = 0;
      final n = image.width * image.height;
      for (var i = 0; i < n; i++) {
        final c = Color.fromARGB(
          255,
          bytes.getUint8(i * 4),
          bytes.getUint8(i * 4 + 1),
          bytes.getUint8(i * 4 + 2),
        );
        if (luminance(c) > .5) lit++;
      }
      image.dispose();
      return lit / n;
    }))!;
  }

  Future<void> shot(WidgetTester t, GlobalKey key, String name) async {
    if (shots == null) return;
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await render.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  /// [name] in both modes; [open] brings up what is checked (a sheet, say)
  /// after the page is pumped.
  Future<void> expectBothModes(
    WidgetTester t,
    String name,
    Widget Function() page, {
    Future<void> Function(WidgetTester t)? open,
  }) async {
    final issues = <ContrastIssue>[];
    for (final mode in const [ThemeMode.dark, ThemeMode.light]) {
      final key = await pump(t, page(), mode);
      if (open != null) {
        await open(t);
        await settle(t);
      }
      await shot(t, key, '$name-${mode.name}');
      issues.addAll(await contrastIssuesOnScreen(t, key, mode: mode));
      if (mode == ThemeMode.dark) {
        final share = await lightShare(t, key);
        expect(
          share,
          lessThanOrEqualTo(_lightAllowed[name] ?? .02),
          reason:
              '$name: ${(share * 100).toStringAsFixed(1)} % of the dark '
              'screen is light',
        );
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    }
    if (Platform.environment['DARK_DUMP'] != null) {
      for (final i in issues) {
        // ignore: avoid_print
        print('DUMP $name $i');
      }
    }
    final unexpected = [
      for (final i in issues)
        if (!_allowed(name, i)) i,
    ];
    expect(unexpected, isEmpty, reason: unexpected.join('\n'));
  }

  Widget profile() {
    DriverRuntimeConfig.current = const DriverRuntimeConfig(
      simulatedArrival: true,
      externalRouting: false,
      skipAccountActivation: true,
      authRequired: true,
    );
    final controller = DriverSessionController();
    addTearDown(controller.dispose);
    return DriverRuntimeScope(
      session: controller,
      homeBuilder: () => const SizedBox(),
      account: profileSession(),
      child: const DriverProfile(),
    );
  }

  group('', () {
    late DriverRuntimeConfig before;
    setUp(() => before = DriverRuntimeConfig.current);
    tearDown(() => DriverRuntimeConfig.current = before);

    testWidgets('Profile', (t) async {
      await expectBothModes(t, 'g7-profile', profile);
    });
  });

  testWidgets('My profile', (t) async {
    await expectBothModes(
      t,
      'g7-my-profile',
      () => MyPublicProfileScreen(api: PublicProfileFake()),
    );
  });

  testWidgets('Delete account', (t) async {
    await expectBothModes(
      t,
      'g7-delete-account',
      () => DeleteAccountScreen(
        account: deleteSession(),
        onDeleted: (_) async {},
      ),
    );
  });

  testWidgets('Terms of use', (t) async {
    final legal = (await t.runAsync(legalTexts))!;
    await expectBothModes(
      t,
      'g7-terms',
      () => LegalDocumentScreen(kind: LegalKind.terms, legal: legal),
    );
  });

  testWidgets('Notifications', (t) async {
    final server = noticeServer();
    await expectBothModes(
      t,
      'g7-notifications',
      () => ServerNotificationsScreen(account: server.session()),
    );
  });

  testWidgets('App settings', (t) async {
    await expectBothModes(t, 'g7-settings', () => const Settings());
  });

  testWidgets('Sound & voice, Trip settings, Accessibility', (t) async {
    await expectBothModes(t, 'g7-sound', () => const SoundAndVoice());
    await expectBothModes(t, 'g7-trip-settings', () => const TripSettings());
    await expectBothModes(t, 'g7-accessibility', () => const Accessibility());
  });

  testWidgets('Emergency contacts', (t) async {
    SosContactsSmsConfig.current = const SosContactsSmsConfig(
      on: true,
      connected: true,
    );
    addTearDown(() => SosContactsSmsConfig.current = null);
    await expectBothModes(
      t,
      'g7-emergency-contacts',
      () => EmergencyContactsScreen(repository: TwoContacts()),
    );
  });
}

/// DARK: how much of a screen may stay light, and why (default 2 %).
const _lightAllowed = <String, double>{
  // The kit's switches keep their white knob in both modes (as on every
  // kit page since G1): two switches, 2.1 % of the screen.
  'g7-my-profile': .025,
};

/// LIGHT, below 4.5:1 today (icons 3:1). Kept: light as it is today; owner
/// decides. 'picture: text' -> (ratio today, colours).
const _lightToday = <String, (double, String)>{
  'g7-accessibility: The screen flashes when a request arrives.': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-accessibility: The phone vibrates when a request arrives.': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-my-profile: Pick up to 6.': (4.19, 'kit textSecond #777C86 on white'),
  'g7-my-profile: Svenska': (3.39, 'white on the brand blue #058CFF chip'),
  'g7-my-profile: English': (3.39, 'white on the brand blue #058CFF chip'),
  'g7-my-profile: العربية': (3.39, 'white on the brand blue #058CFF chip'),
  'g7-emergency-contacts: Emergency': (4.19, 'kit textSecond #777C86 on white'),
  'g7-emergency-contacts: Family · 0700000001': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-emergency-contacts: Family · 0700000002': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-notifications: 2 h ago': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: 20 min ago': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: 3 days ago': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: 5 min ago': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: Yesterday': (4.19, 'kit textSecond #777C86 on white'),
  'g7-notifications: Example Fleet invited you to drive for them.': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-notifications: Your driving licence is approved.': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-profile: Mercedes-Benz E 220 · ABC 123': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-settings: EN · English': (4.19, 'kit textSecond #777C86 on white'),
  'g7-settings: Unavailable in demo': (4.19, 'kit textSecond #777C86 on white'),
  'g7-sound: Reads new chat messages aloud': (
    4.19,
    'kit textSecond #777C86 on white',
  ),
  'g7-profile: Active': (3.63, 'Profile card status green #2F8F55 on #F1F2F7'),
  // The white count on the red #E8493F badge (3.9:1 there); the check reads
  // the white chip around the 16 pt badge.
  'g7-notifications: 2': (1.0, 'Messages badge, white on red #E8493F'),
};

/// DARK, named exceptions only. 'picture: text' -> why.
const _darkExceptions = <String, String>{
  // The Fable's named exception: white on the brand blue kit button. The
  // chosen languages are brand blue chips with white words (3.39:1).
  'g7-my-profile: Svenska': 'white on brand blue',
  'g7-my-profile: English': 'white on brand blue',
  'g7-my-profile: العربية': 'white on brand blue',
};

bool _allowed(String name, ContrastIssue i) {
  final key = '$name: ${i.text}';
  if (i.mode == ThemeMode.dark) return _darkExceptions.containsKey(key);
  final today = _lightToday[key];
  return today != null && i.ratio >= today.$1 - .01;
}
