import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/scheduled/scheduled_clock.dart';

/// Contract v0.14.0: the missing documents of a `409 documents_not_approved`
/// by their contract names in the app's language ("Insurance, Registration").
String missingDocumentNames(ApiError error) => {
  for (final type in error.missingDocumentTypes)
    OnboardingSettingsStore.instance.nameOf(type, tr.localeName),
}.join(', ');

/// The driver's words for `409 documents_not_approved`: a car
/// (`vehicle_documents_not_approved`) or the account's own documents.
String documentsNotApprovedMessage(ApiError error) {
  final names = missingDocumentNames(error);
  final car =
      error.detail == 'vehicle_documents_not_approved' ||
      error.details.any((item) => item.startsWith('vehicle:'));
  return car ? tr.docsNotApprovedCar(names) : tr.docsNotApprovedAccount(names);
}

/// Plain words for a failed call that never got a clear answer: offline,
/// too many tries, or the server's own fault. Null for a real refusal.
String? _transportMessage(ApiError error) {
  if (error.neverReachedServer) return tr.authErrOffline;
  final status = error.statusCode ?? 0;
  if (status == 429) return tr.authErrTooManyWait;
  if (status >= 500) return tr.authErrServer;
  return null;
}

/// Contract v0.18.13 `drivingLimits.enforced`: the server counted the limit
/// (the phone may not know it yet) and says when the rest is over in
/// `details` (`canDriveAt:<RFC 3339>`).
String _drivingLimitMessage(ApiError error) {
  const key = 'canDriveAt:';
  for (final item in error.details) {
    if (!item.startsWith(key)) continue;
    final until = DateTime.tryParse(item.substring(key.length))?.toLocal();
    if (until != null && until.isAfter(ScheduledClock.realNow())) {
      return tr.liveOnlineDrivingLimitUntil(clockLabel(until));
    }
  }
  return tr.liveOnlineDrivingLimit;
}

/// Why going online or offline failed (`POST /driver/availability`
/// reasons, contract §3.3), in the driver's words.
String liveAvailabilityErrorMessage(Object? error, {required bool online}) {
  final fallback = online ? tr.liveOnlineFailed : tr.liveOfflineFailed;
  if (error is! ApiError) return fallback;
  // v0.17.0 (owner items 1 and 3): an expired document keeps the driver
  // offline until Movera approves the new one.
  if (error.detail == 'documents_expired') {
    return tr.liveOnlineDocumentsExpired(missingDocumentNames(error));
  }
  if (error.documentsNotApproved) return documentsNotApprovedMessage(error);
  return _transportMessage(error) ??
      switch (error.detail) {
        // v0.17.0 (owner item 9): no car in the fleet can be picked.
        'fleet_no_approved_car' => tr.remFleetNoApprovedCar,
        'account_not_active' => tr.liveOnlineNotActive,
        'no_fleet' => tr.liveOnlineNoFleet,
        'fleet_not_approved' => tr.liveOnlineFleetNotApproved,
        'no_vehicle' => tr.liveOnlineNoVehicle,
        'vehicle_not_approved' => tr.liveOnlineVehicleNotApproved,
        'vehicle_in_use' => tr.liveOnlineVehicleInUse,
        'no_category' => tr.liveOnlineNoCategory,
        'driving_limit_reached' => _drivingLimitMessage(error),
        'on_trip' => tr.liveOfflineOnTrip,
        // v0.18.4 (decision 2): no fresh position came with going online.
        'location_required' => tr.locationRequired,
        // v0.18.5 (G1-B2): new terms the driver has not accepted yet.
        'terms_not_accepted' => tr.contentTermsBlockOnline,
        _ => fallback,
      };
}

/// Why a trip step (arrive, start, finish, cancel, no-show) was not
/// recorded, in the driver's words.
String liveTripErrorMessage(Object? error) {
  if (error is! ApiError) return tr.liveTripFailed;
  return _transportMessage(error) ??
      switch (error.detail) {
        'not_at_pickup' => tr.liveTripNotAtPickup,
        // v0.18.108 (contract.json#autoArrive.stops): stop tap or back tap too far.
        'not_at_stop' => tr.liveTripNotAtStop,
        // v0.18.14 `positionMaxAge`: arrive with a too old position.
        'position_stale' => tr.liveTripPositionStale,
        'price_changed' => tr.cashPriceChanged,
        'no_show_too_early' => tr.liveTripNoShowTooEarly,
        // v0.18.93 (contract.json#autoArrive.noShow): the waiting is stopped.
        'driver_away_from_pickup' => tr.noShowAwayFromPickup,
        // v0.18.286 (contract.json#bookLater.driver.start): a booked ride kept
        // for later starts by that rule on every door, with Start's words.
        'reservation_too_early' => tr.schedStartTooEarly,
        'driver_on_trip' => tr.schedStartOnTrip,
        'driver_not_available' => tr.schedStartOffline,
        'version_mismatch' || 'invalid_transition' => tr.liveTripChanged,
        _ => tr.liveTripFailed,
      };
}

/// Why a chat message to the rider was not sent, in the driver's words.
String liveChatErrorMessage(Object? error) {
  if (error is! ApiError) return tr.chatSendFailed;
  return _transportMessage(error) ?? tr.chatSendFailed;
}
