import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/live/live_public_profile.dart';
import 'package:movera/presentation/driver/account/car_photos_screen.dart';
import 'package:movera/presentation/driver/documents/upload_guide_screen.dart';
import 'package:movera/presentation/driver/profile/my_public_profile.dart';
import 'package:movera/widgets/movera_page.dart';

import 'design_pages_harness.dart';

/// My profile, View as rider and Photos of the car in the new design
/// (approved pictures wmyp1, wall2 no. 7 and 8), and that what they do is
/// as before.
class _Api implements PublicProfileApi {
  _Api([this.full = false]);

  final bool full;
  final saved = <String>[];

  static const _preview = PublicProfilePreview(
    firstName: 'Eva',
    languages: ['sv', 'en'],
    sinceMonth: '2026-05',
    years: 1,
    tripCount: 1024,
    rating: 5,
    milestones: ['top_rating', 'trips_1000'],
    compliments: [
      ProfileCompliment('great_service', 24),
      ProfileCompliment('safe_driving', 18),
      ProfileCompliment('friendly', 15),
    ],
    latestReview: ProfileReview(
      text: 'Very kind and a clean car.',
      name: 'Rider',
      month: '2026-11',
      status: 'approved',
    ),
  );

  @override
  Future<OwnPublicProfile> read() async => OwnPublicProfile(
    languages: const ['sv', 'en', 'ar'],
    showCity: true,
    showYears: true,
    profileOn: !full,
    reviewsOn: !full,
    preview: _preview,
    compliments: const [
      ProfileCompliment('great_service', 24),
      ProfileCompliment('safe_driving', 18),
      ProfileCompliment('friendly', 15),
      ProfileCompliment('clean_car', 12),
      ProfileCompliment('good_music', 7),
      ProfileCompliment('knew_the_way', 5),
    ],
    reviews: const [
      ProfileReview(
        text: 'Very kind and a clean car.',
        name: 'Rider',
        month: '2026-11',
        status: 'approved',
      ),
      ProfileReview(
        text: 'Good trip to the airport.',
        month: '2026-10',
        status: 'pending',
      ),
    ],
  );

  @override
  Future<OwnPublicProfile> save({
    List<String>? languages,
    bool? showCity,
    bool? showYears,
  }) {
    saved.add('${languages?.join(',')} $showCity $showYears');
    return read();
  }
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  setUpAll(loadDesignFonts);
  tearDown(() => DriverAppTexts.language = 'en');

  testWidgets('My profile (wmyp1) and View as rider (wall2 no. 8)', (t) async {
    final api = _Api();
    final key = await pumpDesignPage(t, MyPublicProfileScreen(api: api));
    t.view.physicalSize = const Size(393, 1040);
    await _settle(t);
    await designShot(t, key, 'wmyp1-built');
    await t.tap(_key('mpp-lang-fr'));
    await _settle(t);
    await t.tap(_key('mpp-show-city'));
    await _settle(t);
    await t.tap(_key('mpp-show-years'));
    await _settle(t);
    expect(api.saved, [
      'sv,en,ar,fr null null',
      'null false null',
      'null null false',
    ]);
    t.view.physicalSize = const Size(393, 852);
    await _settle(t);
    await t.scrollUntilVisible(_key('mpp-view-as-rider'), 200);
    await _settle(t);
    await t.tap(_key('mpp-view-as-rider'));
    await _settle(t);
    await designShot(t, key, 'wall2-8-built');
    expect(find.text('Svenska, English'), findsOneWidget);
    expect(find.text('Movera driver since May 2026'), findsOneWidget);
  });

  // In every language, on the smallest phone, with the largest text.
  for (final language in ['en', 'fr', 'sv']) {
    testWidgets('My profile and its preview, $language, text 3.12', (t) async {
      DriverAppTexts.language = language;
      await pumpDesignPage(t, MyPublicProfileScreen(api: _Api(true)));
      t.view.physicalSize = const Size(320, 568);
      t.platformDispatcher.textScaleFactorTestValue = 3.12;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await _settle(t);
      await t.scrollUntilVisible(
        _key('mpp-view-as-rider'),
        300,
        maxScrolls: 200,
        scrollable: find.byType(Scrollable).first,
      );
      await _settle(t);
      await t.tap(_key('mpp-view-as-rider'));
      await _settle(t);
      expect(_key('mpp-preview'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Photos of the car (wall2 no. 7)', (t) async {
    final session = DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({'items': <Object>[]}),
              200,
              headers: {'content-type': 'application/json'},
            ),
          ),
          baseUri: Uri.parse('https://api.test.movera.se'),
          tokens: MemoryTokenStore(),
        ),
      ),
    );
    final key = await pumpDesignPage(
      t,
      CarPhotosScreen(
        account: session,
        vehicle: FleetVehicle.fromJson(const {
          'vehicleId': 'veh_1',
          'make': 'Toyota',
          'model': 'Corolla',
          'year': 2023,
          'color': 'White',
          'plate': '',
          'seats': 4,
          'status': 'in_review',
          'version': 1,
        }),
        photoTypes: const [
          'car_photo_front',
          'car_photo_back',
          'car_photo_side',
          'car_photo_inside',
        ],
      ),
    );
    await _settle(t);
    await designShot(t, key, 'wall2-7-built');
    expect(find.byType(MoveraRow), findsNWidgets(4));
    expect(_key('car-photos-done'), findsOneWidget);
    await t.tap(_key('car-photo-car_photo_side'));
    await _settle(t);
    expect(
      t.widget<UploadGuideScreen>(find.byType(UploadGuideScreen)).type,
      'car_photo_side',
    );
  });
}
