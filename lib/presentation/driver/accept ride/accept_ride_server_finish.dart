part of 'accept_ride.dart';

/// The end of a trip that this phone hears from the server with money for
/// the driver (`TripProjection.finish`): what he reads comes from the
/// server's trip, never from the step this phone believes the trip is at.
extension _AcceptRideServerFinish on _AcceptRideState {
  /// The server's money when [event] ends the trip and the driver has to
  /// hear of it: cash to collect, or (owner G8 Q1, contract v0.18.10
  /// `finish.earlyEnd.rider`) a trip the rider ended on board. Null for
  /// every other end: a cancel before the rider was on board, a no-show, a
  /// trip paid in the app that Movera completed.
  LiveTripMoney? _serverFinishOf(DriverRealtimeEvent event, TripStatus status) {
    final projection = event.projection;
    if (!status.isTerminal || projection == null) return null;
    final money = LiveTripMoney.tryParse(projection);
    final finish = money?.finish;
    if (money == null || finish == null) return null;
    final collects =
        _AcceptRidePayment(this)._paidByCashNow && money.cash.minorUnits > 0;
    // His own Complete whose answer was lost: his own finish, also when it
    // is paid in the app.
    final own =
        status == TripStatus.completed &&
        _AcceptRideLostAnswer(this)._lost.complete;
    return finish.riderEndedEarly || collects || own ? money : null;
  }

  /// A cash trip shows the cash sheet with `finish.cashToCollect`, unless
  /// the driver just confirmed that amount; then the finished screen with
  /// "Din andel" and the rating, then Home or the next trip. [own]: the
  /// reason of the driver's own "End trip early" (finder L8, owner
  /// 2026-11-07); null when the news came from the server.
  ///
  /// False when it is not saved yet and has to be tried again.
  Future<bool> _finishWithServerMoney(
    LiveTripMoney money,
    TripStatus status, {
    _TripCancellationReason? own,
  }) async {
    if (own == null) {
      if (!mounted || _handlingRiderCancellation || _releasedForLateEta) {
        return true;
      }
      _handlingRiderCancellation = true;
    }
    void release() {
      if (own == null) {
        _handlingRiderCancellation = false;
      } else {
        _cancellationInFlight = false;
      }
    }

    final finish = money.finish!;
    final by = own != null
        ? 'driver'
        : finish.endedEarly
        ? finish.endedBy
        : null;
    final cash = _AcceptRidePayment(this)._paidByCashNow ? money.cash : null;
    _flushNextTripMatch();
    final offer = _onTripRadarState == _OnTripRadarState.secured
        ? _nextTripRadarOffer
        : null;
    final next = offer == null ? null : _snapshotForOffer(offer);
    if (cash != null && cash.minorUnits > 0 && cash != _paySheets.told) {
      await showCashCollectSheet(
        context,
        fare: money.driverPay?.formatted ?? '—',
        cash: cash.formatted,
        owedToMovera: money.owedToMovera,
        riderName: _passengerName,
        category: widget.category,
        breakdown: money.earningsBreakdown,
        riderEnded: by == 'rider',
        driverEnded: by == 'driver',
        moveraEnded: by == null,
      );
      if (!mounted) {
        release();
        return true;
      }
      _paySheets.told = cash;
    }
    final paid = _withMoney(_paidWaybill(), money).copyWith(endedEarlyBy: by);
    final cancelled = status != TripStatus.completed;
    try {
      await CompletionJournal(
        active: widget.activeRideRepository ?? MemoryActiveRideRepository(),
      ).finish(
        paid,
        pickupPoint: GeoPointMaps.fromLatLng(_pickupPosition),
        dropoffPoint: GeoPointMaps.fromLatLng(_dropoffPosition),
        status: status,
        authoritative: own == null,
        cancellationReasonCode: own?.code,
        cancellationActor: cancelled ? by : null,
        next: next,
        paymentMethod: _AcceptRideStateGetters(this)._journalPaymentMethod,
        cashCollected: cash?.formatted,
      );
      if (!mounted) return true;
      if (own == null) {
        if (!await _rideLifecycle.applyProjection(status)) {
          release();
          return false;
        }
      } else {
        if (await _yieldToAuthoritativeTerminal()) return true;
        if (!await _rideLifecycle.cancel(clearSnapshot: false)) {
          release();
          _restoreOwnEndEcho();
          return true;
        }
        _ownEndEcho = null;
      }
    } catch (error, stack) {
      DriverLog.error('Trip end with money not saved', error, stack);
      release();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              own != null
                  ? tr.couldNotSaveCancellationRetry
                  : by == 'rider'
                  ? tr.couldNotSaveRiderCancellationRetry
                  : tr.tripUpdateCouldNotBeSaved,
            ),
          ),
        );
      }
      return false;
    }
    if (!mounted) return true;
    _waitTimer?.cancel();
    _nextTripRadarDemoTimer?.cancel();
    _nextTripRadarMatchTimer?.cancel();
    if (own == null) _pauseLiveUpdates();
    _setOwnWaybill(paid);
    _waybills.completeCurrent();
    final nextRide = offer == null ? null : _nextRideFor(offer);
    unawaited(
      _navigatorAtTripRoute().pushReplacement(
        BottomToTopTransition(
          DriverRideCompleted(
            tripId: widget.tripId,
            waybillRepository: _waybills,
            sessionController: widget.sessionController,
            activeRideRepository: widget.activeRideRepository,
            nextRide: nextRide,
            paidByCash: _AcceptRidePayment(this)._paidByCashNow,
            paymentMethod: _AcceptRidePayment(this)._paymentMethodNow,
            ratingAllowed: finish.ratingAllowed,
            cashCollected: cash?.formatted,
            receiptNumber: finish.receiptNumber,
          ),
        ),
      ),
    );
    return true;
  }
}
