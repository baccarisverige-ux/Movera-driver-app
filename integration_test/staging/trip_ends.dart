part of 'trip_run.dart';

/// The other ways a ride ends, one ride after the other (local run only,
/// integration_test/local_ride_test.dart, MOVERA_LOCAL_SCENARIO=ends): a
/// ride with a stop; the driver keeps, then cancels; the rider cancels on
/// the way and at the pickup; the driver cancels at the pickup; no-show;
/// the driver, then the rider, ends a running trip early; Movera cancels.
extension _TripEnds on TripRun {
  Future<void> _endsScenario() async {
    await _oneRide('STOP', _withStop, stop: true);
    await _oneRide('DRIVER-BEFORE', _driverBefore);
    await _oneRide('RIDER-BEFORE', () => _riderCancels('RIDER-BEFORE'));
    await _oneRide('DRIVER-AT-PICKUP', _driverAtPickup);
    await _oneRide('RIDER-AT-PICKUP', _riderAtPickup);
    await _oneRide('NO-SHOW', _noShow);
    await _oneRide('DRIVER-EARLY', _driverEarly);
    await _oneRide('RIDER-EARLY', _riderEarly);
    await _oneRide('MOVERA-BEFORE', () => _moveraCancels('MOVERA-BEFORE'));
    await _oneRide('MOVERA-ON-TRIP', () async {
      if (await _onTheWay('MOVERA-ON-TRIP')) {
        await _moveraCancels('MOVERA-ON-TRIP');
      }
    });
  }

  /// Movera (the admin panel's call) cancels: the driver reads it on a
  /// sheet, touches its button and is on Home.
  Future<void> _moveraCancels(String id) async {
    const title = 'Movera cancels: the driver is told, then Home';
    final token = tlEnv('MOVERA_LOCAL_ADMIN');
    if (token == null) return log.skip(id, title, 'no local admin');
    final admin = MoveraApi(base, authorization: () => 'Bearer $token');
    final view = await riderView();
    final answer = await admin.post('/api/v1/admin/trips/$tripId/cancel', {
      'expectedVersion': view!['version'],
      'reasonCode': 'admin_operational',
      'note': 'Local run',
    });
    admin.close();
    var told = false, home = false, words = <String>[];
    await watch.run('movera-cancel', () async {
      told = await pumpUntil(
        tester,
        () => shows(byKey('trip-outcome-acknowledge')),
      );
      await wait(tester, const Duration(seconds: 1));
      words = textsUnder(byKey('trip-outcome-sheet'));
      await log.screenshot(tester, '${id.toLowerCase()}-told');
      if (told) await _tap('trip-outcome-acknowledge');
      home = await _homeAgain(id.toLowerCase());
    });
    _say(
      id,
      title,
      answer.ok && told && home && words.contains(tr.tripCancelledByMovera),
      'cancel ${answer.short} told=$told words=$words Home=$home',
    );
  }

  Future<void> _oneRide(
    String id,
    Future<void> Function() end, {
    bool stop = false,
  }) async {
    final only = tlEnv('MOVERA_LOCAL_ONLY')?.split(',');
    if (only != null && !only.contains(id)) return;
    accepted = started = completed = false;
    lastRiderView = null;
    preview = null;
    await step(id, 'the car is back where it began', () async {
      if (tripScreen() != null) {
        log.fail(id, 'the ride before it is over', 'its page is still there');
      }
      await mock.driveTo(tester, lat, lng, metersPerSecond: 60);
    });
    await step('$id:BOOK', 'rider books', () => _book('$id:BOOK', stop: stop));
    if (tripId == null) return;
    await step('$id:OFFER', 'offer shows on the driver phone', _offerAndAccept);
    if (!accepted) return;
    await step(id, 'the ride ends this way', end);
  }

  /// Cancel (before the trip) or End early (on it): the red button.
  Future<bool> _openReasons() async {
    if (!await tapTripControl(tester, 'ride-roll-button')) return false;
    return pumpUntil(
      tester,
      () => shows(byKey('trip-cancel-keep')),
      timeout: const Duration(seconds: 5),
    );
  }

  List<String> _reasonCodes() => [
    for (final e
        in find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'trip-cancel-reason-',
                  ),
            )
            .evaluate())
      (e.widget.key! as ValueKey<String>).value.substring(
        'trip-cancel-reason-'.length,
      ),
  ];

  Future<bool> _tap(String key) async {
    final target = byKey(key);
    if (!await pumpUntil(
      tester,
      () => shows(target),
      timeout: const Duration(seconds: 5),
    )) {
      CheckLog.miss('"$key" not shown');
      return false;
    }
    await tester.ensureVisible(target.first);
    await wait(tester, const Duration(milliseconds: 500));
    final hit = await tapHit(tester, target, '"$key"');
    await wait(tester, const Duration(milliseconds: 700));
    return hit;
  }

  /// Reasons, [code], confirm; pictures of both sheets.
  Future<bool> _cancelWith(String id, String code) async {
    if (!await _openReasons()) return false;
    await log.screenshot(tester, '$id-reasons');
    if (!await _tap('trip-cancel-reason-$code')) return false;
    if (!shows(byKey('confirm-trip-cancellation'))) {
      CheckLog.miss('no question after the reason');
      return false;
    }
    await log.screenshot(tester, '$id-question');
    return _tap('confirm-trip-cancellation');
  }

  Future<bool> _homeAgain(String id) async {
    final home = await pumpUntil(
      tester,
      () => tripScreen() == null && onHomeOnly(tester),
      timeout: const Duration(seconds: 30),
    );
    await wait(tester, const Duration(seconds: 1));
    await log.screenshot(tester, '$id-after');
    return home;
  }

  void _say(String id, String title, bool good, String detail) =>
      good ? log.pass(id, title, detail) : log.fail(id, title, detail);

  Future<void> _driverBefore() async {
    const title = 'driver: keep, change, then cancel on the way';
    var keep = false, early = <String>[], sent = false, home = false;
    await watch.run('driver-cancel', () async {
      if (await _openReasons()) {
        early = _reasonCodes();
        keep = await _tap('trip-cancel-keep') && tripScreen()?.tripId == tripId;
      }
      await _openReasons();
      await _tap('trip-cancel-reason-${early.first}');
      await _tap('change-cancel-reason');
      final back = shows(byKey('trip-cancel-keep'));
      if (!back) CheckLog.miss('Change did not bring the reasons back');
      await _tap('trip-cancel-keep');
      sent = back && await _cancelWith('driver-before', early.last);
      home = await _homeAgain('driver-before');
    });
    final view = await riderView();
    final gone = view?['driver'] == null;
    _say(
      'DRIVER-BEFORE',
      title,
      keep &&
          sent &&
          home &&
          gone &&
          !early.contains('rider_not_at_pickup') &&
          !early.contains('rider_no_show'),
      'kept=$keep reasons=$early sent=$sent Home=$home '
          'server=${view?['status']} driver gone=$gone',
    );
    await _riderCloses();
  }

  /// The rider takes back a ride that looks for a new driver.
  Future<void> _riderCloses() async {
    final view = await riderView();
    final status = view?['status'];
    if (view == null || terminalStatuses.contains(status)) return;
    final answer = await rider.cancel(
      tripId!,
      (view['version'] as num).toInt(),
      'plans_changed',
    );
    CheckLog.say('STEP rider closes the ride ($status): ${answer.short}');
  }

  Future<void> _riderCancels(String id) async {
    const title = 'rider cancels: the driver is told, then Home';
    final view = await riderView();
    final answer = await rider.cancel(
      tripId!,
      (view!['version'] as num).toInt(),
      'plans_changed',
    );
    var told = false, home = false, words = <String>[];
    await watch.run('rider-cancel', () async {
      // The page goes back to Home, whose island tells it.
      final said = driverText(DriverTexts.islandRiderCancelled);
      told = await pumpUntil(tester, () {
        final now = textsUnder(find.byType(DriverHome));
        words = [
          for (final t in now)
            if (t.startsWith(said)) t,
        ];
        return words.isNotEmpty;
      }, step: const Duration(milliseconds: 100));
      await log.screenshot(tester, '${id.toLowerCase()}-told');
      home = await _homeAgain(id.toLowerCase());
    });
    final c = answer.map?['cancellation'];
    _say(
      id,
      title,
      answer.ok && told && home,
      'cancel ${answer.short} feeKind=${c is Map ? c['feeKind'] : null} '
      'told=$told words=$words Home=$home',
    );
  }

  Future<bool> _toPickup(String id) async {
    await _arrive();
    if (serverStatus == 'arrived') return true;
    log.fail(id, 'the ride ends this way', 'not at the pickup');
    return false;
  }

  Future<void> _riderAtPickup() async {
    if (await _toPickup('RIDER-AT-PICKUP')) {
      await _riderCancels('RIDER-AT-PICKUP');
    }
  }

  Future<void> _driverAtPickup() async {
    if (!await _toPickup('DRIVER-AT-PICKUP')) return;
    var sent = false, home = false;
    await watch.run('driver-cancel-pickup', () async {
      sent = await _cancelWith('driver-at-pickup', 'rider_not_at_pickup');
      home = await _homeAgain('driver-at-pickup');
    });
    final view = await riderView();
    _say(
      'DRIVER-AT-PICKUP',
      'driver cancels at the pickup',
      sent && home && view?['driver'] == null,
      'sent=$sent Home=$home server=${view?['status']} '
          'driver gone=${view?['driver'] == null}',
    );
    await _riderCloses();
  }

  Future<void> _noShow() async {
    if (!await _toPickup('NO-SHOW')) return;
    final config = rec.lastAnswer['/api/v1/driver/config'];
    final waiting = config is Map ? config['waiting'] : null;
    final after = waiting is Map ? waiting['noShowAfterMin'] : null;
    final minutes = after is num ? after.toInt() : 5;
    await log.screenshot(tester, 'no-show-waiting');
    await wait(tester, Duration(seconds: minutes * 60 + 5));
    await log.screenshot(tester, 'no-show-possible');
    var sent = false, home = false;
    await watch.run('no-show', () async {
      sent = await _cancelWith('no-show', 'rider_no_show');
      home = await _homeAgain('no-show');
    });
    final view = await riderView();
    _say(
      'NO-SHOW',
      'driver marks no-show after the wait',
      sent && home && view?['status'] == 'no_show',
      'waited $minutes min sent=$sent Home=$home server=${view?['status']}',
    );
  }

  /// From the pickup, 200 m on the way.
  Future<bool> _onTheWay(String id) async {
    if (!await _toPickup(id)) return false;
    await _start();
    if (!started) return false;
    await mock.driveTo(
      tester,
      pickup.$1,
      pickup.$2 + .0035,
      metersPerSecond: 20,
      settle: const Duration(seconds: 2),
    );
    return true;
  }

  Future<void> _driverEarly() async {
    const title = 'driver ends the trip early, cash, no stars';
    if (!await _onTheWay('DRIVER-EARLY')) return;
    var sent = false, finished = false, home = false;
    await watch.run('driver-early', () async {
      sent = await _cancelWith('driver-early', 'rider_requested_early_end');
      finished = await _cashAndStars('driver-early');
      home = await _homeAgain('driver-early');
    });
    final view = await riderView();
    _say(
      'DRIVER-EARLY',
      title,
      sent &&
          finished &&
          home &&
          !starsShown &&
          view?['status'] == 'cancelled_by_driver',
      'sent=$sent stars=$starsShown finished=$finished Home=$home server=${view?['status']}',
    );
  }

  Future<void> _riderEarly() async {
    const title = 'rider ends the trip early, cash, stars';
    if (!await _onTheWay('RIDER-EARLY')) return;
    final view = await riderView();
    final answer = await rider.post('/api/v1/trips/$tripId/end-early', {
      'expectedVersion': view!['version'],
    });
    var finished = false, home = false;
    await watch.run('rider-early', () async {
      finished = await _cashAndStars('rider-early');
      home = await _homeAgain('rider-early');
    });
    final after = await riderView();
    _say(
      'RIDER-EARLY',
      title,
      answer.ok &&
          finished &&
          home &&
          starsShown &&
          terminalStatuses.contains(after?['status']),
      'end ${answer.short} finished=$finished Home=$home '
          'server=${after?['status']}',
    );
  }

  /// The cash sheet when it comes, the finished page, five stars, Done.
  Future<bool> _cashAndStars(String name) async {
    final cash = byKey('cash-complete-ride');
    await pumpUntil(
      tester,
      () => shows(cash) || rideCompletedShown(),
      timeout: const Duration(seconds: 25),
    );
    await wait(tester, const Duration(seconds: 1));
    await log.screenshot(tester, '$name-cash');
    if (shows(cash)) await _tap('cash-complete-ride');
    final end = DateTime.now().add(const Duration(seconds: 25));
    while (!rideCompletedShown() && DateTime.now().isBefore(end)) {
      await answerStepSheets(tester);
      await wait(tester, const Duration(milliseconds: 500));
    }
    await wait(tester, const Duration(seconds: 1));
    await log.screenshot(tester, '$name-finished');
    if (!rideCompletedShown()) return false;
    // The server says whether the rider may be rated (`ratingAllowed`).
    starsShown = shows(byKey('rider-rating-star-5'));
    if (starsShown) await _tap('rider-rating-star-5');
    return _tap('ride-completed-done');
  }

  Future<void> _withStop() async {
    const title = 'at the stop: arrived, wait, on again, cash, stars';
    if (!await _toPickup('STOP')) return;
    await _start();
    if (!started) return;
    await log.screenshot(tester, 'stop-to-stop');
    var arrived = false, on = false, finished = false, home = false;
    await mock.driveTo(tester, stopAt.$1, stopAt.$2, metersPerSecond: 20);
    await watch.run('stop', () async {
      arrived = await tapTripControl(tester, 'active-ride-arrived-button');
      await wait(tester, const Duration(seconds: 4));
      await log.screenshot(tester, 'stop-waiting');
      on = await holdPrimary(tester);
      await wait(tester, const Duration(seconds: 3));
      await log.screenshot(tester, 'stop-on-again');
    });
    await mock.driveTo(tester, dropoff.$1, dropoff.$2, metersPerSecond: 20);
    await watch.run('stop-end', () async {
      await holdTripControl(tester, 'active-ride-finish-trip');
      await tapTripControl(tester, 'active-ride-collect-cash');
      finished = await _cashAndStars('stop');
      home = await _homeAgain('stop');
    });
    final view = await riderView();
    _say(
      'STOP',
      title,
      arrived && on && finished && home && view?['status'] == 'completed',
      'stop arrived=$arrived on=$on finished=$finished Home=$home '
          'server=${view?['status']}',
    );
  }
}
