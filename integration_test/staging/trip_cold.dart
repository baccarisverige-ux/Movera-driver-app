part of 'trip_run.dart';

/// The app killed at every stage and started cold (local run only,
/// integration_test/local_ride_test.dart, MOVERA_LOCAL_SCENARIO=cold).
/// Each stage is a process of its own: it starts with what the one before
/// it left on the phone, checks what the driver sees, goes one step on and
/// is killed there. Red here is the app's fault, told by the stage's name.
extension TripCold on TripRun {
  /// The stages in their order; the script runs one process for each.
  static const List<String> stages = [
    'first-online',
    'online',
    'offer',
    'to-pickup',
    'at-pickup',
    'on-trip',
    'cash',
    'finished',
    'after-rider-end',
    'rider-cancelled-meanwhile',
    'rider-ended-meanwhile',
    'last-online',
    'offline',
  ];

  /// The owner's fault of 24 December (build 94), each way it can come:
  /// the ride ends while the app is dead, in the background or open, at
  /// every stage; then Home must be online with its radar on.
  static const List<String> radarStages = [
    'first-online',
    'ride-to-pickup',
    'dead-rider-cancel',
    'ride-to-trip',
    'dead-rider-end',
    'ride-at-pickup',
    'dead-rider-cancel',
    'ride-to-trip',
    'dead-movera-cancel',
    'ride-own-end',
    'dead-nothing',
    'back-rider-cancel',
    'back-rider-end',
    'open-rider-cancel',
    'open-rider-end',
  ];

  /// Every change of the app's own availability, as the pages see it.
  void _followSession() {
    final from = DateTime.now();
    var tries = 0;
    Timer.periodic(const Duration(milliseconds: 20), (timer) {
      final home = find.byType(DriverHome).evaluate();
      final session = home.isEmpty
          ? null
          : (home.first.widget as DriverHome).sessionController;
      if (session == null) {
        if (++tries > 3000) timer.cancel();
        return;
      }
      timer.cancel();
      void say() => CheckLog.say(
        'STEP session t=${DateTime.now().difference(from).inMilliseconds} ms '
        '${session.status.name} trip=${session.activeTripId}',
      );
      say();
      session.addListener(say);
    });
  }

  String get _session {
    final home = find.byType(DriverHome).evaluate();
    final session = home.isEmpty
        ? null
        : (home.first.widget as DriverHome).sessionController;
    return '${session?.status.name} trip=${session?.activeTripId}';
  }

  Future<void> coldStage(
    String stage, {
    required String phone,
    required String code,
    required String riderPhone,
  }) async {
    stepsHardStop = DateTime.now().add(const Duration(minutes: 6));
    log.step('cold start: $stage');
    _followSession();
    if (stage == 'first-online') {
      final error = await guard(() => signIn(tester, phone: phone, code: code));
      if (error != null) return log.fail('SIGN-IN', 'Home opens', error);
      await wait(tester, const Duration(seconds: 3));
      await goOnline();
      await radarTruth(stage, online: true);
      await _riderIn(riderPhone, code);
      return;
    }
    if (stage.startsWith('ride-')) {
      await radarTruth(stage, online: true, seconds: 6);
      await _riderIn(riderPhone, code);
      await _newRide(stage);
      if (stage == 'ride-to-pickup') return;
      if (stage == 'ride-at-pickup') return _arrive();
      if (!await _onTheWay(stage)) return;
      if (stage != 'ride-own-end') return;
      await mock.driveTo(tester, dropoff.$1, dropoff.$2, metersPerSecond: 30);
      if (await _toCash(stage)) await _cashDone(stage);
      return;
    }
    if (stage.startsWith('dead-')) {
      await _riderIn(riderPhone, code);
      await _finishedAgain(stage);
      await radarTruth(stage, online: true);
      await _offerSounds(stage);
      return;
    }
    if (stage.startsWith('back-') || stage.startsWith('open-')) {
      await _riderIn(riderPhone, code);
      await _newRide(stage);
      final end = stage.endsWith('-end');
      if (end && !await _onTheWay(stage)) return;
      final back = stage.startsWith('back-');
      if (back) await _toBackground();
      end ? await _riderEndEarly() : await _riderCloses();
      if (back) {
        await Future<void>.delayed(const Duration(seconds: 20));
        await _toFront();
      }
      await _finishedAgain(stage);
      await radarTruth(stage, online: true);
      await _offerSounds(stage);
      return;
    }
    switch (stage) {
      case 'online':
        await radarTruth(stage, online: true);
        await _book('$stage:BOOK');
        final offered = await pumpUntil(
          tester,
          () => offerControl() != null,
          timeout: const Duration(seconds: 40),
        );
        _say('$stage:OFFER', 'an offer comes', offered, 'shown=$offered');
      case 'offer':
        await _offerAfterKill(stage);
      case 'to-pickup':
        await _onRideAgain(stage, const {'accepted', 'driver_to_pickup'});
        await _arrive();
      case 'at-pickup':
        await _onRideAgain(stage, const {'arrived'});
        await _start();
      case 'on-trip':
        await _onRideAgain(stage, onBoardStatuses);
        await mock.driveTo(tester, dropoff.$1, dropoff.$2, metersPerSecond: 30);
        await _toCash(stage);
      case 'cash':
        await _onRideAgain(stage, onBoardStatuses);
        if (await _toCash(stage)) await _cashDone(stage);
      case 'finished':
        await _finishedAgain(stage);
        await radarTruth(stage, online: true);
        await _riderIn(riderPhone, code);
        await _carBack();
        await _book('$stage:BOOK');
        await _offerAndAccept();
        if (await _onTheWay(stage)) await _riderEnds(stage);
        await radarTruth('$stage-rider-ended', online: true);
      case 'after-rider-end':
        await radarTruth(stage, online: true);
        await _carBack();
        await _book('$stage:BOOK');
        await _offerAndAccept();
      case 'rider-cancelled-meanwhile':
        await _homeTold(stage);
        await radarTruth(stage, online: true);
        await _carBack();
        await _book('$stage:BOOK');
        await _offerAndAccept();
        await _onTheWay(stage);
      case 'rider-ended-meanwhile':
        await _finishedAgain(stage);
        await radarTruth(stage, online: true);
      case 'last-online':
        await radarTruth(stage, online: true);
        await goOfflineAtEnd(apiOnly: false);
      case 'offline':
        await radarTruth(stage, online: false);
    }
  }

  /// Before the app starts for [stage]: what the last process left, and
  /// what the rider did while the app was dead.
  Future<void> whileDead(String stage, Map<String, Object?> left) async {
    tripId = left['tripId'] as String?;
    rider.token = left['rider'] as String?;
    if (stage == 'dead-movera-cancel') {
      final admin = MoveraApi(
        base,
        authorization: () => 'Bearer ${tlEnv('MOVERA_LOCAL_ADMIN')}',
      );
      final view = await riderView();
      final answer = await admin.post('/api/v1/admin/trips/$tripId/cancel', {
        'expectedVersion': view!['version'],
        'reasonCode': 'admin_operational',
        'note': 'Local run',
      });
      admin.close();
      CheckLog.say(
        'STEP Movera cancels while the app is dead: ${answer.short}',
      );
    } else if (stage == 'dead-rider-end') {
      await _riderEndEarly();
    } else if (stage == 'rider-cancelled-meanwhile' ||
        stage == 'dead-rider-cancel') {
      final view = await riderView();
      final answer = await rider.cancel(
        tripId!,
        (view!['version'] as num).toInt(),
        'plans_changed',
      );
      CheckLog.say('STEP rider cancels while the app is dead: ${answer.short}');
    } else if (stage == 'rider-ended-meanwhile') {
      await _riderEndEarly();
    }
  }

  Future<void> _newRide(String stage) async {
    await _carBack();
    await _book('$stage:BOOK');
    if (tripId != null) await _offerAndAccept();
  }

  Future<void> _toBackground() async {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  Future<void> _toFront() async {
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  /// A new booking reaches this driver, on the screen and in the ear.
  Future<void> _offerSounds(String stage) async {
    final before = soundsAsked;
    await _carBack();
    await _book('$stage:NEXT');
    final shown = await pumpUntil(
      tester,
      () => offerControl() != null,
      timeout: const Duration(seconds: 25),
    );
    await wait(tester, const Duration(seconds: 2));
    await look('$stage-next-offer');
    _say(
      '$stage:NEXT-OFFER',
      'the next offer is shown and heard',
      shown && soundsAsked > before,
      'shown=$shown sounds=${soundsAsked - before}',
    );
    await _riderCloses();
    await wait(tester, const Duration(seconds: 2));
  }

  /// How long ago the rider's token was made (its own `iat`).
  Duration _tokenAge() {
    try {
      final part = rider.token!.split('.')[1];
      final claims =
          jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(part))))
              as Map;
      final made = DateTime.fromMillisecondsSinceEpoch(
        (claims['iat'] as num).toInt() * 1000,
      );
      return DateTime.now().difference(made);
    } catch (_) {
      return const Duration(days: 1);
    }
  }

  Future<void> _riderIn(String phone, String code) async {
    // The token of the last process works for 15 minutes in all; a new code
    // is only given once a minute.
    if (_tokenAge() < const Duration(minutes: 8) &&
        (await rider.activeTrip()).ok) {
      return;
    }
    final error = await rider.signIn(phone: phone, code: code, app: 'rider');
    if (error != null) log.fail('RIDER-SIGN-IN', 'rider signs in', error);
  }

  Future<void> _carBack() async {
    await mock.driveTo(tester, lat, lng, metersPerSecond: 90);
    accepted = started = completed = false;
  }

  Future<void> _riderEndEarly() async {
    final view = await riderView();
    final answer = await rider.post('/api/v1/trips/$tripId/end-early', {
      'expectedVersion': view!['version'],
    });
    CheckLog.say('STEP rider ends the ride: ${answer.short}');
  }

  Future<void> _riderEnds(String stage) async {
    await _riderEndEarly();
    final done = await _cashAndStars('$stage-rider-ends');
    final home = await _homeAgain('$stage-rider-ends');
    _say(
      '$stage:RIDER-ENDS',
      'rider ends the ride: cash, stars, Home',
      done && home,
      'finished=$done Home=$home server=${(await riderView())?['status']}',
    );
  }

  /// The ride page is back by itself, on the server's stage, with its
  /// sheet whole; the sheet opens and closes by touch.
  Future<void> _onRideAgain(String stage, Set<String> want) async {
    final from = DateTime.now();
    final back = await pumpUntil(
      tester,
      () => tripScreen()?.tripId == tripId,
      timeout: const Duration(seconds: 40),
    );
    final after = DateTime.now().difference(from).inMilliseconds / 1000;
    await wait(tester, const Duration(seconds: 3));
    final status = (await riderView())?['status'];
    final shown = tripScreen()?.initialStage;
    await look('$stage-restored');
    _say(
      '$stage:RIDE-BACK',
      'after a kill the ride is on screen again',
      back && onTripTop() && want.contains(status),
      'shown=$back after ${after}s on top=${onTripTop()} server=$status '
          'page stage=$shown',
    );
    if (!back) return;
    for (final face in ['compact', 'middle', 'compact', 'middle']) {
      await openTripFace(tester, face);
      await wait(tester, const Duration(seconds: 1));
      final got = tripSheetFace();
      _say(
        '$stage:SHEET-$face',
        'a touch moves the sheet',
        face == 'compact' ? got == 'compact' : got != 'compact',
        'face=$got',
      );
      await look('$stage-$face');
    }
  }

  Future<void> _offerAfterKill(String stage) async {
    await pumpUntil(
      tester,
      () => offerControl() != null,
      timeout: const Duration(seconds: 12),
    );
    final view = await riderView();
    final again = offerControl() != null;
    await look('$stage-restored');
    CheckLog.say(
      'STEP offer after the kill: shown=$again server=${view?['status']}',
    );
    if (!again) {
      // The offer's time ran out while the app was dead: Home, then a
      // new booking.
      await radarTruth(stage, online: true);
      await _book('$stage:BOOK');
    }
    await _offerAndAccept();
  }

  Future<bool> _toCash(String stage) async {
    final held =
        await holdTripControl(tester, 'active-ride-finish-trip') &&
        await tapTripControl(tester, 'active-ride-collect-cash');
    final cash =
        held &&
        await pumpUntil(tester, () => shows(byKey('cash-collect-sheet')));
    await wait(tester, const Duration(seconds: 1));
    await look('$stage-cash');
    _say('$stage:CASH', 'Finish trip opens the cash sheet', cash, 'held=$held');
    return cash;
  }

  Future<void> _cashDone(String stage) async {
    await _tap('cash-complete-ride');
    final end = DateTime.now().add(const Duration(seconds: 30));
    while (!rideCompletedShown() && DateTime.now().isBefore(end)) {
      await answerStepSheets(tester);
      await wait(tester, const Duration(milliseconds: 500));
    }
    final status = await waitStatus({'completed'}, const Duration(seconds: 15));
    await look('$stage-finished');
    _say(
      '$stage:FINISHED',
      'the ride is over, its page shows',
      rideCompletedShown() && status == 'completed',
      'page=${rideCompletedShown()} server=$status',
    );
  }

  /// The ride was over before this start: what the driver meets first,
  /// and Home behind it.
  Future<void> _finishedAgain(String stage) async {
    await pumpUntil(
      tester,
      () => shows(find.byType(DriverHome)),
      timeout: const Duration(seconds: 40),
    );
    await wait(tester, const Duration(seconds: 6));
    await look('$stage-restored');
    final met = [
      if (shows(byKey('cash-complete-ride'))) 'cash sheet',
      if (rideCompletedShown()) 'finished page',
      if (shows(byKey('trip-outcome-acknowledge'))) 'told on a sheet',
      if (tripScreen() != null) 'ride page',
      if (onHomeOnly(tester)) 'Home',
    ];
    if (shows(byKey('cash-complete-ride')) || rideCompletedShown()) {
      await _cashAndStars(stage);
    }
    if (shows(byKey('trip-outcome-acknowledge'))) {
      await _tap('trip-outcome-acknowledge');
    }
    final home = await _homeAgain(stage);
    _say(
      '$stage:RIDE-OVER',
      'a ride that is over never keeps the driver on it',
      home,
      'met=$met Home=$home server=${(await riderView())?['status']}',
    );
  }

  Future<void> _homeTold(String stage) async {
    await pumpUntil(
      tester,
      () => shows(find.byType(DriverHome)),
      timeout: const Duration(seconds: 40),
    );
    await wait(tester, const Duration(seconds: 3));
    await look('$stage-restored');
    final home = await _homeAgain(stage);
    _say(
      '$stage:HOME',
      'the rider cancelled while the app was dead: Home',
      home,
      'Home=$home server=${(await riderView())?['status']}',
    );
  }

  /// Home's two voices, the island and the round radar button, against the
  /// server; and the button's light really moves (its pixels change).
  /// Says every change with its time, judges the last of [seconds].
  Future<void> radarTruth(
    String name, {
    required bool online,
    int seconds = 15,
  }) async {
    await pumpUntil(
      tester,
      () => shows(find.byType(MoveraRadarOrb)),
      timeout: const Duration(seconds: 40),
    );
    final from = DateTime.now();
    String? last;
    var orbLive = false, islandOnline = false, moves = false;
    var apart = 0;
    final offlineWords = driverText(DriverTexts.islandOffline);
    while (DateTime.now().difference(from).inSeconds < seconds) {
      final orbs = find.byType(MoveraRadarOrb).evaluate();
      final orb = orbs.isEmpty ? null : orbs.first.widget as MoveraRadarOrb;
      final island = textsUnder(byKey('last-trip-launcher'));
      final one = orb == null ? null : await pixels(orbs.first);
      final sweep = orb?.sweep;
      await wait(tester, const Duration(milliseconds: 400));
      final two = orb == null || !orbs.first.mounted
          ? null
          : await pixels(orbs.first);
      moves = one != null && two != null && !listEquals(one, two);
      final next = find.byType(MoveraRadarOrb).evaluate();
      final sweeps =
          next.isNotEmpty &&
          (next.first.widget as MoveraRadarOrb).sweep != sweep;
      orbLive = orb != null && orb.active && orb.status == tr.orbLive;
      islandOnline =
          shows(find.byType(DigitalWaitingFace)) ||
          island.contains(driverText(DriverTexts.islandOnline));
      if (islandOnline != orbLive) apart++;
      final now =
          'island=$island orb=[${orb?.title} ${orb?.status} ${orb?.subtitle} '
          'active=${orb?.active}] sweep value moves=$sweeps pixels move=$moves';
      if (now != last) {
        final t = DateTime.now().difference(from).inMilliseconds / 1000;
        CheckLog.say('STEP radar $name t=$t s $now');
        last = now;
      }
    }
    await look('$name-radar');
    final (_, profile) = await ask('/api/v1/driver/profile');
    final server = StagingSession.statusOf(profile);
    final island = textsUnder(byKey('last-trip-launcher'));
    final good = online
        ? server == 'online' && orbLive && islandOnline && moves
        : server == 'offline' &&
              !orbLive &&
              !islandOnline &&
              !moves &&
              !island.contains(driverText(DriverTexts.islandOnline));
    _say(
      '$name:RADAR',
      online
          ? 'online: island, radar button and server agree, light moves'
          : 'offline: island, radar button and server agree, light rests',
      good,
      'server=$server island online=$islandOnline words=$island '
          'offline words=${island.contains(offlineWords)} button live=$orbLive '
          'light moves=$moves; samples apart=$apart; session=$_session',
    );
  }
}
