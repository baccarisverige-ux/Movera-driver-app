import 'dart:math' as math;

import 'package:movera/core/history/prefs_trip_history_repository.dart';
import 'package:movera/core/history/trip_history.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_trip_history.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/scheduled/scheduled_ride_rules.dart';

/// The driver's trips for Support, from the server (`GET /driver/trips`, as
/// Ride history), so a new phone has them too. What this phone keeps only
/// helps while the server cannot be read. Never throws: a driver whose trips
/// cannot be read still writes to Movera.
class SupportTrips {
  SupportTrips({
    Future<List<TripHistoryRecord>> Function()? phone,
    LiveTripHistory? server,
    this.wait = const Duration(seconds: 5),
  }) : _phone = phone ?? PrefsTripHistoryRepository().list,
       _server = server ?? LiveDriverServices.instance?.tripHistory;

  final Future<List<TripHistoryRecord>> Function() _phone;
  final LiveTripHistory? _server;
  final Duration wait;

  /// The server's biggest page, and how many are read for chosen days.
  static const pageSize = 50;
  static const maxPages = 10;

  /// The server's answer to the last question did not come.
  bool get failed => _failed;
  bool _failed = false;

  final _days = <(DateTime, DateTime), List<TripHistoryRecord>>{};

  /// The newest trips.
  Future<List<TripHistoryRecord>> newest() async =>
      await _ask(
        (server) async => (await server.page(limit: pageSize)).items,
      ) ??
      await _own();

  /// The trips that may have ended on the days [from] to [to] (the page
  /// places each on its own day). The server's `from` and `to` are about
  /// when a trip was made; one booked ahead was made days before, so the
  /// question starts that much earlier.
  Future<List<TripHistoryRecord>> on(DateTime from, DateTime to) async {
    final known = _days[(from, to)];
    if (known != null) return known;
    final ahead = math.max(
      31,
      ScheduledRideRules.current.bookLater.maxAheadDays,
    );
    final first = DateTime(from.year, from.month, from.day - ahead);
    final last = DateTime(to.year, to.month, to.day + 1);
    final answer = await _ask((server) async {
      final all = <TripHistoryRecord>[];
      String? cursor;
      for (var i = 0; i < maxPages; i++) {
        final page = await server.page(
          cursor: cursor,
          limit: pageSize,
          from: first,
          to: last,
        );
        all.addAll(page.items);
        cursor = page.nextCursor;
        if (cursor == null) break;
      }
      return all;
    });
    if (answer == null) return _own();
    return _days[(from, to)] = answer;
  }

  Future<List<TripHistoryRecord>?> _ask(
    Future<List<TripHistoryRecord>> Function(LiveTripHistory server) question,
  ) async {
    final server = _server;
    if (server == null) return null;
    try {
      final answer = await question(server).timeout(wait);
      _failed = false;
      return answer;
    } catch (error) {
      _failed = true;
      DriverLog.warn('Support trips not read: ${DriverLog.scrub(error)}');
      return null;
    }
  }

  Future<List<TripHistoryRecord>> _own() async {
    try {
      return await _phone().timeout(wait);
    } catch (error) {
      DriverLog.warn('Own trips not read: ${DriverLog.scrub(error)}');
      return const [];
    }
  }
}
