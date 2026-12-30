import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/destination/destination_search.dart';
import 'package:movera/core/dispatch/dispatch_repository.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/live/live_public_profile.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/settings/settings_repository.dart';

import '../notifications/notice_fake_server.dart';

/// Dark mode G7: made-up data for the pages of G7 (no real name, number
/// or address), copied from the design tests of the same pages.

final _origin = Uri.parse('https://api.test.movera.se');

http.Response _ok(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// A driver with one approved car and a fleet (Profile).
DriverAccountSession profileSession() =>
    DriverAccountSession(
      repository: DriverAccountRepository(
        ApiClient(
          client: MockClient(
            (request) async =>
                switch ('${request.method} ${request.url.path}') {
                  'GET /api/v1/driver/vehicles' => _ok({
                    'items': [
                      {
                        'vehicleId': 'v1',
                        'make': 'Mercedes-Benz',
                        'model': 'E 220',
                        'year': 2022,
                        'color': 'Black',
                        'plate': 'ABC 123',
                        'seats': 4,
                        'categoryIds': ['economy'],
                        'status': 'approved',
                        'driverId': 'd1',
                        'active': true,
                        'inUse': false,
                        'version': 1,
                      },
                    ],
                  }),
                  _ => _ok({
                    'code': 'unavailable',
                    'message': 'down',
                    'requestId': 'x',
                    'retryable': true,
                  }, 503),
                },
          ),
          baseUri: _origin,
          tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
        ),
      ),
    )..replace(
      DriverAccount.fromJson({
        'driverId': 'd1',
        'accountStatus': 'active',
        'firstName': 'Eva',
        'lastName': 'Exempel',
        'version': 1,
        'country': 'SE',
        'email': 'namn@example.test',
        'emailVerified': true,
        'vehicleId': 'v1',
        'fleet': {
          'fleetId': 'f1',
          'name': 'Exempel Taxi AB',
          'role': 'owner',
          'status': 'approved',
          'version': 1,
        },
      }),
    );

/// Five notices, three new (Notifications).
FakeNoticeServer noticeServer() {
  final server = FakeNoticeServer();
  final now = DateTime.now().toUtc();
  void add(
    String id,
    String kind,
    String? group,
    String title,
    String body,
    Duration ago, {
    bool read = false,
  }) => server.rows.add(
    FakeNoticeServer.row(
      id,
      kind: kind,
      group: group,
      title: title,
      body: body,
      read: read,
      at: now.subtract(ago),
    ),
  );
  add(
    'a',
    'support_reply',
    null,
    'Movera Support',
    'We answered your message about the missing payout.',
    const Duration(minutes: 5),
  );
  add(
    'b',
    'reservation_new',
    'trips',
    'New booked ride',
    'Tomorrow 06:40 from Example Street 1 to the airport, Terminal 5.',
    const Duration(minutes: 20),
  );
  add(
    'c',
    'payout_sent',
    'money',
    'Your payout is on its way',
    '1 000,00 kr for 14 – 20 Dec.',
    const Duration(hours: 2),
  );
  add(
    'd',
    'document_approved',
    'account',
    'Document approved',
    'Your driving licence is approved.',
    const Duration(days: 1),
    read: true,
  );
  add(
    'e',
    'fleet_invitation',
    'account',
    'Fleet invitation',
    'Example Fleet invited you to drive for them.',
    const Duration(days: 3),
    read: true,
  );
  server.counts = {
    'total': 5,
    'important': 0,
    'byGroup': {'trips': 1, 'money': 1, 'account': 0, 'messages': 2},
    'ungrouped': 1,
  };
  return server;
}

/// My profile: languages, compliments and two reviews.
class PublicProfileFake implements PublicProfileApi {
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
  Future<OwnPublicProfile> read() async => const OwnPublicProfile(
    languages: ['sv', 'en', 'ar'],
    showCity: true,
    showYears: true,
    profileOn: true,
    reviewsOn: true,
    preview: _preview,
    compliments: [
      ProfileCompliment('great_service', 24),
      ProfileCompliment('safe_driving', 18),
      ProfileCompliment('friendly', 15),
      ProfileCompliment('clean_car', 12),
      ProfileCompliment('good_music', 7),
      ProfileCompliment('knew_the_way', 5),
    ],
    reviews: [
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
  }) => read();
}

/// Two made-up emergency contacts.
class TwoContacts extends SettingsRepository {
  @override
  Future<Map<String, dynamic>> read(String section) async => {
    'rows': [
      {'name': 'Contact one', 'phone': '0700000001', 'relation': 'Family'},
      {'name': 'Contact two', 'phone': '0700000002', 'relation': 'Family'},
    ],
  };

  @override
  Future<void> save(String section, Map<String, dynamic> values) async {}
}

/// A driver who can ask to delete the account.
DriverAccountSession deleteSession() => DriverAccountSession(
  repository: DriverAccountRepository(
    ApiClient(
      client: MockClient(
        (_) async => _ok({
          'status': 'requested',
          'requestedAt': '2026-11-20T10:00:00Z',
          'eraseDueAt': '2026-12-20T10:00:00Z',
        }, 202),
      ),
      baseUri: _origin,
      tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
    ),
  ),
);

/// Terms and privacy from the server (English draft words).
Future<DriverLegal> legalTexts() async {
  final legal = DriverLegal(
    api: ApiClient(
      client: MockClient(
        (_) async => _ok({
          'country': 'SE',
          'version': 1,
          'source': 'admin',
          'reaccept': false,
          'reacceptFrom': null,
          'terms': {
            'title': {
              'sv': 'Villkor',
              'fr': 'Conditions',
              'en': 'Terms of use',
            },
            'text': {
              'sv': 'A',
              'fr': 'A',
              'en':
                  'Draft words for the test.\n\nA second paragraph of the '
                  'terms, long enough to wrap on a phone.',
            },
          },
          'privacy': {
            'title': {'sv': 'P', 'fr': 'P', 'en': 'Privacy policy'},
            'text': {'sv': 'x', 'fr': 'x', 'en': 'Private'},
          },
        }),
      ),
      baseUri: _origin,
      tokens: MemoryTokenStore(),
    ),
    cache: MemoryDriverLegalCache(),
  );
  await legal.start(country: 'SE');
  return legal;
}

/// The old TextWidget asks google_fonts for Poppins, which a test cannot
/// fetch. This lays the Inter test font on this machine under the names
/// google_fonts looks for first (its device font folder), so the old pages
/// draw words in tests. Only the test's own temporary folder is written.
Future<void> poppinsFromInter() async {
  final config = File('.dart_tool/package_config.json');
  final packages =
      (jsonDecode(config.readAsStringSync()) as Map)['packages'] as List;
  final fonts = packages.cast<Map>().firstWhere(
    (p) => p['name'] == 'google_fonts',
  );
  final root = config.uri.resolve('${fonts['rootUri']}/');
  final source = File.fromUri(
    root.resolve('lib/src/google_fonts_parts/part_p.dart'),
  ).readAsStringSync();
  final start = source.indexOf('static TextStyle poppins(');
  final block = source.substring(
    start,
    source.indexOf('return googleFontsTextStyle(', start),
  );
  final folder = Directory.systemTemp.createTempSync('poppins');
  final inter = File('assets/fonts/inter/Inter-600.ttf').readAsBytesSync();
  final entry = RegExp(
    r'FontWeight\.w(\d)00,\s*fontStyle: FontStyle\.(\w+),\s*\): GoogleFontsFile\(\s*'
    r"'([0-9a-f]+)'",
  );
  for (final m in entry.allMatches(block)) {
    final weight = m.group(1)!, style = m.group(2)!, hash = m.group(3)!;
    final variant = weight == '4'
        ? (style == 'normal' ? 'regular' : 'italic')
        : '${weight}00${style == 'normal' ? '' : style}';
    File('${folder.path}/Poppins_${variant}_$hash.ttf').writeAsBytesSync(inter);
  }
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => folder.path,
      );
  // Loaded now (real time): during a pumped frame the read would wait.
  for (final weight in FontWeight.values) {
    GoogleFonts.poppins(fontWeight: weight);
  }
  await GoogleFonts.pendingFonts();
}

/// Destination mode: three places for any search, no server.
class DestinationFake implements DestinationSearch {
  @override
  Future<List<DestinationPlace>> search(String query, {GeoPoint? near}) async =>
      [
        for (final (i, name) in ['Sergels torg 1', 'Sergelgatan'].indexed)
          DestinationPlace(
            id: 'p$i',
            name: name,
            address: '$name, 111 57 Stockholm',
            position: GeoPoint(59.33 + i / 100, 18.06),
          ),
      ];

  @override
  Future<DestinationPlace?> resolve(DestinationPlace place) async => place;
}

/// Two nearby offers for the Radar list (dark-mode page test).
class RadarFake implements DispatchRepository {
  static RideOffer _offer(String id, double km) => RideOffer(
    id: id,
    category: 'Comfort',
    fare: const Money(minorUnits: 10000, currency: 'SEK'),
    rating: '4.9',
    pickupMinutes: 2,
    pickupKm: km,
    tripMinutes: 10,
    tripKm: 5,
    pickup: 'Pickup $id, Stockholm',
    dropoff: 'Dropoff, Stockholm',
    pickupPosition: const GeoPoint(59.3279, 18.0615),
    dropoffPosition: const GeoPoint(59.3326, 18.0649),
    isNearby: true,
    followsDestination: true,
  );

  @override
  Future<bool> declineOffer(String offerId, {String? reasonCode}) async =>
      false;

  @override
  Stream<OfferWithdrawal> watchWithdrawals() => const Stream.empty();

  @override
  Stream<List<RideOffer>> watchNearbyOffers({
    bool destinationModeActive = false,
  }) => Stream.value([_offer('a', 1), _offer('b', 2)]);

  @override
  Stream<List<RideOffer>> watchNextTripOffers() => const Stream.empty();

  @override
  void refreshOffers() {}

  @override
  void releaseReservation(String reservationId) {}

  @override
  Stream<ReservationRequestPreview> watchAssignments() =>
      const Stream<ReservationRequestPreview>.empty();

  @override
  Future<ClaimResult> claimOffer(String offerId) =>
      Completer<ClaimResult>().future;
}
