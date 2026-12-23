// L-REHOLD-SILENT, driver part (owner decision 122; contract v0.18.252
// cardPayments.renewalRefused.driverNotice): when a booked card ride becomes
// pay in the car 2 hours before pickup, the driver who holds it gets ONE
// push + bell notice, kind driver_trip_update, data { tripId, moment:
// rider_pays_in_car, amount }, with the server's title and body. The driver
// must see it as news about money, not as a trip that ended, and hear it
// also while the app is open (a push is not shown then).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/notifications/foreground_notices.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/presentation/driver/notifications/notice_tile.dart';

class _Tones implements TonePlayer {
  final played = <String>[];
  @override
  Future<void> playOnce(String asset) async => played.add(asset);
  @override
  Future<void> loop(String asset) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

Map<String, dynamic> _notice({String? moment}) => {
  'notificationId': 'n1',
  'kind': 'driver_trip_update',
  'title': 'Resenären betalar i bilen',
  'body': 'Ta emot 245 kr när resan är slut.',
  'at': '2026-12-23T08:00:00Z',
  'read': false,
  'tripId': 't1',
  'group': 'trips',
  'deepLink': 'movera-driver://trips/t1',
  'data': {'tripId': 't1', 'moment': ?moment, 'amount': '245 kr'},
};

void main() {
  test('the notice knows it is "the rider pays in the car"', () {
    final notice = ServerNotification.fromJson(
      _notice(moment: 'rider_pays_in_car'),
    );
    expect(notice.isRiderPaysInCar, isTrue);
    expect(notice.isTripWarning, isFalse, reason: 'the ride did not end');
  });

  test('a trip-ended driver_trip_update stays a warning', () {
    final notice = ServerNotification.fromJson(_notice());
    expect(notice.isRiderPaysInCar, isFalse);
    expect(notice.isTripWarning, isTrue);
  });

  test('the bell row: the server words, a wallet mark, not a warning', () {
    final row = NoticeTileData.server(
      ServerNotification.fromJson(_notice(moment: 'rider_pays_in_car')),
    );
    final ended = NoticeTileData.server(ServerNotification.fromJson(_notice()));
    expect(row.title, 'Resenären betalar i bilen');
    expect(row.body, 'Ta emot 245 kr när resan är slut.');
    expect(row.mark, isNot(ended.mark));
    expect(row.tone, isNot(ended.tone));
  });

  group('while the app is open', () {
    late _Tones tones;
    setUp(() {
      tones = _Tones();
      AppTones.debugReset();
      AppTones.debugCreate = () => tones;
      AppTones.debugSetContext = (_) async {};
    });
    tearDown(() {
      AppTones.debugCreate = null;
      AppTones.debugSetContext = null;
      AppTones.debugReset();
    });

    test('the push plays the notice tone once', () async {
      ForegroundNotices.instance.received(const {
        'kind': 'driver_trip_update',
        'moment': 'rider_pays_in_car',
        'tripId': 't1',
        'amount': '245 kr',
      });
      await Future<void>.delayed(Duration.zero);
      expect(tones.played, [AppTones.notice]);
    });
  });

  test('a tap on the bell row opens Booked rides, where the ride is', () {
    final screen = File(
      'lib/presentation/driver/notifications/server_notifications_screen.dart',
    ).readAsStringSync();
    final at = screen.indexOf('notice.isRiderPaysInCar');
    expect(at, isNot(-1));
    final branch = screen.substring(at, screen.indexOf('} else', at));
    expect(branch, contains('ScheduledRidesScreen()'));
  });
}
