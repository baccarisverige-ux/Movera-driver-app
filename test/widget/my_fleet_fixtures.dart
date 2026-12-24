// My fleet, driver new design (P3): the example data of wfle1.png (an
// approved company with its code, one invitation, two drivers, one car) for
// the page's tests. Example data only.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json'},
);

DriverAccountSession fleetPictureSession({List<http.Request>? seen}) {
  final api = ApiClient(
    client: MockClient((request) async {
      seen?.add(request);
      switch (request.url.path) {
        case DriverAccountRepository.fleetInvitationsPath:
          return _json({'items': []});
        case DriverAccountRepository.fleetPath:
          return _json({
            'fleet': {
              'fleetId': 'flt_1',
              'name': 'Nord Taxi',
              'orgNumber': '5560000000',
              'country': 'SE',
              'ownerName': 'Eva Exempel',
              'status': 'approved',
              'code': 'MV-4K7P2',
              'version': 1,
            },
            'drivers': [
              {
                'driverId': 'drv_1',
                'firstName': 'Eva',
                'lastName': 'Exempel',
                'accountStatus': 'active',
                'onlineStatus': 'offline',
              },
              {
                'driverId': 'drv_2',
                'firstName': 'Adam',
                'lastName': 'Provsson',
                'accountStatus': 'pending_review',
                'onlineStatus': 'offline',
              },
            ],
            'vehicles': [
              {
                'vehicleId': 'v1',
                'make': 'Volvo',
                'model': 'S90',
                'year': 2022,
                'color': 'Black',
                'plate': 'ABC 123',
                'seats': 4,
                'categoryIds': ['economy', 'comfort'],
                'status': 'approved',
                'version': 1,
                'active': true,
                'driverId': 'drv_1',
              },
            ],
            'invitations': [
              {
                'invitationId': 'inv_1',
                'fleetId': 'flt_1',
                'fleetName': 'Nord Taxi',
                'direction': 'owner_invite',
                'status': 'pending',
                'phone': '+46701740605',
                'version': 1,
              },
            ],
          });
      }
      return http.Response('{}', 404);
    }),
    baseUri: Uri.parse('https://api.test.movera.se'),
    tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
  );
  return DriverAccountSession(repository: DriverAccountRepository(api))
    ..replace(
      DriverAccount.fromJson({
        'driverId': 'drv_1',
        'accountStatus': 'active',
        'firstName': 'Eva',
        'lastName': 'Exempel',
        'accountType': 'fleet_owner',
        'vehicleId': 'v1',
        'fleet': {
          'fleetId': 'flt_1',
          'name': 'Nord Taxi',
          'role': 'owner',
          'status': 'approved',
        },
        'documents': [],
        'version': 3,
      }),
    );
}
