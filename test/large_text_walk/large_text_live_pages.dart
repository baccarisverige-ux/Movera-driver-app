// Job 35: the pages only a live (signed-in) driver sees, with example
// server answers. No real name, phone number or address.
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
import 'package:movera/core/history/driver_trip_details.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/contracts/trip_status.dart';
import 'package:movera/core/live/live_earnings.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/payout/payout_account.dart';
import 'package:movera/core/support/server_support_tickets.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/join_fleet_screen.dart';
import 'package:movera/presentation/driver/account/my_fleet_screen.dart';
import 'package:movera/presentation/driver/documents/live_documents_screen.dart';
import 'package:movera/presentation/driver/my%20bank/payout_account_card.dart';
import 'package:movera/presentation/driver/pay_movera/pay_movera.dart';
import 'package:movera/presentation/driver/ride%20history/history%20detail/trip_details_page.dart';
import 'package:movera/presentation/driver/support/live_support_inbox.dart';

Map<String, dynamic> _money(int minor) => {
  'amountMinor': minor,
  'currency': 'SEK',
};

Map<String, dynamic> _profile({bool fleet = true}) => {
  'driverId': 'drv_1',
  'accountStatus': 'active',
  'onlineStatus': 'offline',
  'firstName': 'Eva',
  'lastName': 'Exempel',
  'accountType': 'driver',
  'country': 'SE',
  'zoneIds': ['Z001'],
  'categoryIds': [],
  'vehicleId': 'veh_1',
  if (fleet)
    'fleet': {
      'fleetId': 'flt_1',
      'name': 'Nord Taxi',
      'role': 'owner',
      'status': 'approved',
    },
  'documents': [],
  'requiredDocuments': ['driving_license', 'taxi_licence'],
  'requiredFleetDocuments': [],
  'version': 3,
};

final _car = {
  'vehicleId': 'veh_1',
  'fleetId': 'flt_1',
  'make': 'Volvo',
  'model': 'XC60',
  'year': 2022,
  'color': 'Black',
  'plate': 'ABC123',
  'status': 'approved',
  'seats': 4,
  'requiredDocuments': ['vehicle_registration', 'insurance'],
};

Object _answer(http.Request r, {required bool fleet}) {
  final path = r.url.path;
  if (path.endsWith('/driver/profile')) return _profile(fleet: fleet);
  if (path.endsWith('/driver/fleet/invitations')) return {'items': []};
  if (path.endsWith('/driver/fleet')) {
    return {
      'fleet': {
        'fleetId': 'flt_1',
        'name': 'Nord Taxi',
        'orgNumber': '5560000000',
        'country': 'SE',
        'cityId': 'x',
        'ownerName': 'Eva Exempel',
        'status': 'approved',
        'driverCount': 2,
        'vehicleCount': 1,
        'version': 1,
        'inviteCode': 'NORD1234',
      },
      'drivers': [
        {
          'driverId': 'drv_1',
          'firstName': 'Eva',
          'lastName': 'Exempel',
          'role': 'owner',
          'accountStatus': 'active',
        },
        {
          'driverId': 'drv_2',
          'firstName': 'Adam',
          'lastName': 'Provsson',
          'role': 'member',
          'accountStatus': 'on_hold',
        },
      ],
      'vehicles': [_car],
    };
  }
  if (path.endsWith('/driver/vehicles')) {
    return {
      'items': [_car],
    };
  }
  if (path.endsWith('/driver/documents')) {
    return {
      'items': [
        {
          'documentId': 'doc_1',
          'ownerId': 'drv_1',
          'type': 'driving_license',
          'status': 'approved',
          'version': 1,
          'expiresAt': '2027-06-30',
        },
        {
          'documentId': 'doc_2',
          'ownerId': 'drv_1',
          'type': 'taxi_licence',
          'status': 'rejected',
          'version': 1,
          'reviewNote': 'The photo is blurred.',
        },
      ],
    };
  }
  if (path.endsWith('/support/topics')) {
    return {'country': 'SE', 'topics': supportTopics};
  }
  if (path.endsWith('/support/tickets')) {
    return {
      'items': [
        {
          'ticketId': 'tkt_1',
          'subject': 'Utbetalning saknas för förra veckan',
          'category': 'payments',
          'status': 'open',
          'unread': true,
          'messages': [],
        },
      ],
      'nextCursor': null,
    };
  }
  return {'items': []};
}

http.Client liveClient({bool fleet = true}) => MockClient(
  (request) async => http.Response(
    jsonEncode(_answer(request, fleet: fleet)),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  ),
);

ApiClient _api(http.Client client) => ApiClient(
  client: client,
  baseUri: Uri.parse('https://api.test.movera.se'),
  tokens: MemoryTokenStore()..save(access: 'a', refresh: 'r'),
);

DriverAccountSession liveSession({bool fleet = true}) => DriverAccountSession(
  repository: DriverAccountRepository(_api(liveClient(fleet: fleet))),
)..replace(DriverAccount.fromJson(_profile(fleet: fleet)));

Map<String, dynamic> _trip() => {
  'tripId': 'trp_1',
  'status': 'completed',
  'kind': 'live',
  'booked': false,
  'categoryId': 'comfort',
  'createdAt': '2026-12-14T11:58:00',
  'acceptedAt': '2026-12-14T11:59:00',
  'pickedUp': true,
  'pickedUpAt': '2026-12-14T12:05:00',
  'endedAt': '2026-12-14T12:22:00',
  'durationSeconds': 1020,
  'distanceMeters': 11100,
  'end': {'endedEarly': false},
  'pickup': {'address': 'Exempelgatan 12', 'lat': 59.196, 'lng': 17.626},
  'dropoff': {'address': 'Provvägen 3', 'lat': 59.164, 'lng': 17.648},
  'stops': <Object>[],
  'riderFirstName': 'Ida',
  'paymentMethod': 'cash',
  'cardNoCollect': false,
  'rideCheck': null,
  'summary': {
    'currency': 'SEK',
    'earnings': _money(8250),
    'earned': _money(8250),
    'driverTotal': _money(8250),
    'lines': <Object>[],
    'fare': _money(11000),
    'base': _money(9500),
    'extras': _money(1500),
    'passengerPaid': _money(11000),
    'moveraCommission': _money(2750),
    'moveraKeepsNow': _money(2750),
    'cashCollected': _money(11000),
    'owedToMovera': _money(2750),
  },
  'waybill': null,
};

final livePages = <String, Widget Function()>{
  'MyFleet': () => MyFleetScreen(account: liveSession()),
  'MyFleetNoFleet': () => MyFleetScreen(account: liveSession(fleet: false)),
  'JoinFleet': () => JoinFleetScreen(account: liveSession(fleet: false)),
  'LiveDocuments': () {
    // The licence ends 2027-06-30: counted from a fixed day, it stays
    // "approved" (not "expiring" from 2027-05-31).
    LiveDocumentsScreen.debugNow = DateTime.utc(2026, 12, 30);
    addTearDown(() => LiveDocumentsScreen.debugNow = null);
    return LiveDocumentsScreen(account: liveSession());
  },
  'AddCar': () => AddCarScreen(account: liveSession()),
  'LiveSupport': () =>
      LiveSupportInbox(tickets: ServerSupportTickets(api: _api(liveClient()))),
  'PayMovera': () => PayMoveraScreen(
    load: () async => PayMovera.of({
      'enabled': true,
      'owedToMovera': _money(23840),
      'reference': 'drv_01EX-202612',
      'payLink': 'https://pay.example.test/MOVERA1',
      'minAmount': _money(0),
      'stripe': true,
    }),
  ),
  'PayoutCard': () => Scaffold(
    body: SingleChildScrollView(
      child: PayoutAccountCard(
        load: () async => const DriverPayoutAccount(
          status: PayoutAccountStatus.none,
          heldBalance: Money(minorUnits: 124000, currency: 'SEK'),
        ),
      ),
    ),
  ),
  'TripDetails': () => TripDetailsPage(
    details: DriverTripDetails.tryParse(jsonDecode(jsonEncode(_trip())))!,
    record: const TripHistoryRecord(
      tripId: 'trp_1',
      riderName: 'Ida',
      whenLabel: '',
      pickup: 'Exempelgatan 12',
      dropoff: 'Provvägen 3',
      fare: '82,50 kr',
      category: 'Comfort',
      status: TripStatus.completed,
    ),
    loadRideChecks: (_) async => const [],
    loadPath: (_) async => null,
    now: () => DateTime(2026, 12, 16, 9),
  ),
};
