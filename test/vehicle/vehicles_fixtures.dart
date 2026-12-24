// Vehicles, driver new design (P3): the example data of wveh3.png (the
// driver's car, a free car, a car in use) for the page's tests. Example data
// only.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/widgets/movera_page.dart';

Map<String, Object?> _car(
  String id,
  String make,
  String model,
  int year,
  String color,
  String plate,
  int seats,
  List<String> categories, {
  bool? active,
  String? driverId,
  bool inUse = false,
}) => {
  'vehicleId': id,
  'make': make,
  'model': model,
  'year': year,
  'color': color,
  'plate': plate,
  'seats': seats,
  'categoryIds': categories,
  'status': 'approved',
  'version': 1,
  'active': ?active,
  'driverId': ?driverId,
  'inUse': inUse,
};

final pictureCars = [
  _car(
    'v1',
    'Mercedes-Benz',
    'E 220',
    2022,
    'Black',
    'ABC 123',
    4,
    ['economy', 'comfort'],
    active: true,
    driverId: 'drv_1',
  ),
  _car('v2', 'Toyota', 'Corolla', 2023, 'White', 'DEF 456', 4, ['economy']),
  _car(
    'v3',
    'Volkswagen',
    'Caravelle',
    2021,
    'Black',
    'GHJ 789',
    8,
    ['xl'],
    driverId: 'drv_2',
    inUse: true,
  ),
];

DriverAccountSession pictureSession({
  bool owner = true,
  List<http.Request>? seen,
}) {
  final api = ApiClient(
    client: MockClient((request) async {
      seen?.add(request);
      if (request.method == 'PATCH' &&
          request.url.path == '/api/v1/driver/profile') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            ..._profile(owner),
            'vehicleId': body['vehicleId'],
            'version': 4,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/v1/driver/vehicles') {
        return http.Response(
          jsonEncode({'items': pictureCars}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 404);
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );
  return DriverAccountSession(repository: DriverAccountRepository(api))
    ..replace(DriverAccount.fromJson(_profile(owner)));
}

Map<String, Object?> _profile(bool owner) => {
  'driverId': 'drv_1',
  'accountStatus': 'active',
  'firstName': 'Alex',
  'accountType': owner ? 'fleet_owner' : 'driver',
  'vehicleId': 'v1',
  'fleet': {
    'fleetId': 'flt_1',
    'name': 'Example AB',
    'role': owner ? 'owner' : 'member',
    'status': 'approved',
  },
  'documents': [],
  'version': 3,
};

Future<void> loadPictureFonts() async {
  final loader = FontLoader(MoveraPageText.family);
  for (final w in [400, 500, 600]) {
    loader.addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/inter/Inter-$w.ttf').readAsBytesSync(),
        ),
      ),
    );
  }
  await loader.load();
}
