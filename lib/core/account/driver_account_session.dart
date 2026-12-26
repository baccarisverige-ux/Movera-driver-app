import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:movera/core/account/driver_account.dart';
import 'package:movera/core/admin/driver_home_admin_content.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/l10n/driver_language.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/session/driving_time_clock.dart';

/// The live account (`GET /driver/profile`) for the life of the session:
/// read at the gate, after the details screen and whenever a screen
/// changes it (join, leave, pick a car). Screens listen for the hold state
/// and the fleet. Demo builds never load it ([account] stays null).
class DriverAccountSession extends ChangeNotifier {
  DriverAccountSession({required DriverAccountRepository repository})
    : _repository = repository {
    DriverLanguage.current.addListener(_tellShownSoon);
  }

  final DriverAccountRepository _repository;
  DriverAccount? _account;
  Future<DriverAccount>? _loading;

  /// Job 40 (L-LATE-ANSWERS-ALL): raised by [clear]; an answer asked
  /// before a sign-out is dropped when it comes after it.
  int _cleared = 0;

  /// The bell's count on Home and in the side menu: the unread important
  /// notices (job 4 step 6c, `NoticeUnreadCounts.important`). Read with
  /// [refreshUnread]; a failed read keeps the last count.
  final ValueNotifier<int> unreadNotifications = ValueNotifier<int>(0);

  /// Contract v0.18.202: the last `GET /notifications/unread-counts`
  /// (null before the first read); the notifications screen's chip badges.
  final ValueNotifier<NoticeUnreadCounts?> unreadCounts =
      ValueNotifier<NoticeUnreadCounts?>(null);

  DriverAccountRepository get repository => _repository;

  /// The last profile the server sent, or null before the first read.
  DriverAccount? get account => _account;

  /// Home's hold: the account is not active yet (or not read yet).
  bool get onHold => !(_account?.isActive ?? false);

  /// Contract v0.18.145 (`loadCut.homeBadges`): [read] fetches a profile
  /// another way (`GET /driver/home-badges`). It shares the one-profile-
  /// at-a-time guard with [refresh]: it waits for a profile read already
  /// out, is itself the profile read in flight (a [refresh] meanwhile
  /// shares it), and an answer older than the account already held (a
  /// lower `version`) never replaces it.
  Future<T> readProfileWith<T>(
    Future<T> Function() read,
    DriverAccount Function(T answer) profileOf,
  ) async {
    final active = _loading;
    if (active != null) await active.then((_) {}, onError: (_) {});
    final cleared = _cleared;
    final answer = read();
    final pending = answer.then((value) {
      if (cleared != _cleared) throw StateError('Signed out meanwhile');
      return _replaceIfNotOlder(profileOf(value));
    });
    _loading = pending;
    pending.whenComplete(() {
      if (identical(_loading, pending)) _loading = null;
    }).ignore();
    await pending;
    return answer;
  }

  DriverAccount _replaceIfNotOlder(DriverAccount next) {
    final held = _account;
    if (held != null &&
        held.driverId == next.driverId &&
        next.version < held.version) {
      return held;
    }
    return replace(next);
  }

  /// `GET /driver/profile`; one request at a time.
  Future<DriverAccount> refresh() {
    final active = _loading;
    if (active != null) return active;
    final cleared = _cleared;
    final pending = _repository.profile().then((account) {
      if (cleared != _cleared) throw StateError('Signed out meanwhile');
      return replace(account);
    });
    _loading = pending;
    // The caller handles the error; this bookkeeping must not become a
    // second, unhandled failure.
    pending.whenComplete(() {
      if (identical(_loading, pending)) _loading = null;
    }).ignore();
    return pending;
  }

  /// Job 4 step 6c (contract v0.18.202): the bell's count, `important`
  /// from `GET /notifications/unread-counts` (one call, no list counted);
  /// quiet on failure (the bell keeps its last count). G27: one request at a time
  /// (a second caller while one is out shares its answer); the next call
  /// after it answered asks again.
  Future<int> refreshUnread() {
    final active = _unreadLoading;
    if (active != null) return active;
    final pending = _readUnread();
    _unreadLoading = pending;
    pending.whenComplete(() {
      if (identical(_unreadLoading, pending)) _unreadLoading = null;
    }).ignore();
    return pending;
  }

  Future<int>? _unreadLoading;

  Future<int> _readUnread() async {
    try {
      await refreshCounts();
    } catch (_) {
      // Offline or a server fault: the count stays.
    }
    return unreadNotifications.value;
  }

  /// Contract v0.18.202: `GET /notifications/unread-counts` into
  /// [unreadCounts]; a failed read throws and keeps the last counts.
  Future<NoticeUnreadCounts> refreshCounts() async {
    final cleared = _cleared;
    final counts = await _repository.unreadCounts();
    if (cleared != _cleared) throw StateError('Signed out meanwhile');
    unreadCounts.value = counts;
    // Step 6c: the bell (Home, side menu) counts the important rows only.
    unreadNotifications.value = counts.important;
    return counts;
  }

  /// Round 4b: the profile (the invitation badge) and the unread count,
  /// when a screen opens or the app comes back; failures are quiet.
  Future<void> refreshBadges() async {
    try {
      await refresh();
    } catch (_) {
      // The screen shows what it has.
    }
    await refreshUnread();
  }

  /// The driver picked [code] (Settings, the sign-in globe, the details
  /// step): saved to the account (contract v0.18.12) so the server's
  /// notices follow the app language — one language per screen (G9 live
  /// 2026-11-02). Only once the account was read (signed in); a changed
  /// profile is read again and the save tried once more. Quiet on failure:
  /// the app keeps the language on this phone.
  Future<void> saveLanguage(String code) async {
    final account = _account;
    if (account == null || account.language == code) return;
    final cleared = _cleared;
    Future<void> save(DriverAccount account) async {
      final saved = await _repository.saveLanguage(
        code,
        account.version,
        withAppLanguage: account.knowsAppLanguage,
      );
      if (cleared == _cleared) replace(saved);
    }

    _savingLanguage++;
    try {
      await save(account);
    } catch (_) {
      try {
        final fresh = await refresh();
        if (fresh.language != code) await save(fresh);
      } catch (_) {
        // Offline or refused: the phone keeps the choice.
      }
    } finally {
      _savingLanguage--;
      _tellShownSoon();
    }
  }

  /// Language saves on their way; they tell the shown language themselves.
  int _savingLanguage = 0;
  bool _telling = false;

  void _tellShownSoon() => scheduleMicrotask(() => _tellShown().ignore());

  /// Contract `noticeLanguage.appLanguage.when`: after a profile read and
  /// when the app's language changes, the server is told the language the
  /// app shows, if its answer says another one. Quiet on failure: the next
  /// profile read tries again.
  Future<void> _tellShown() async {
    final account = _account;
    final shown = DriverLanguage.current.value;
    if (account == null ||
        !account.knowsAppLanguage ||
        account.appLanguage == shown ||
        _savingLanguage > 0 ||
        _telling) {
      return;
    }
    final cleared = _cleared;
    _telling = true;
    try {
      final told = await _repository.reportAppLanguage(shown);
      if (cleared == _cleared) _replaceIfNotOlder(told);
    } catch (_) {
      // The texts keep the language the server had.
    } finally {
      _telling = false;
    }
    // Changed meanwhile, or another driver signed in.
    if (cleared != _cleared || DriverLanguage.current.value != shown) {
      _tellShownSoon();
    }
  }

  /// The account and phone language last saved by [replace] (A7).
  String? _languageSynced;

  /// Takes the account a command answered with.
  DriverAccount replace(DriverAccount account) {
    _account = account;
    // G3-D2: the driver's real numbers (Home, side menu, Analytics).
    if (account.performance case final performance?) {
      DriverPerformanceConfig.live.value = performance;
    }
    // Contract v0.18.13 `Driver.drivingTime`: the server's count, so a
    // reload does not reset the 12 h counter.
    if (account.drivingTime case final driving?) {
      DrivingTimeClock.instance.loadServer(
        drivenMinutes: driving.drivenMinutes,
        maxMinutes: driving.maxMinutes,
        reached: driving.reached,
        canDriveAt: driving.canDriveAt,
        resetAfterOfflineHours: driving.resetAfterOfflineHours,
      );
    }
    // Contract v0.18.2 `auth.firstLanguage`: an account's language wins
    // over the phone's when nothing was picked on this phone.
    DriverLanguage.useAccount(account.language);
    // Finder A7: a language picked on this phone before sign-in (the
    // globe) is saved to the account once it is known, so the server's
    // pushes and notices follow it. Once per account and language.
    final picked = DriverLanguage.choice;
    final save = DriverLanguage.saveToAccount;
    final attempt = '${account.driverId}:$picked';
    if (picked != null &&
        picked != account.language &&
        save != null &&
        _languageSynced != attempt) {
      _languageSynced = attempt;
      scheduleMicrotask(() => save(picked).ignore());
    }
    if (!_telling) _tellShownSoon();
    // Contract v0.18.5 `legal.apps`: the account's country's terms.
    DriverLegal.instance.useAccount(
      driverId: account.driverId,
      country: account.country,
    );
    notifyListeners();
    return account;
  }

  /// Forgets the account (sign-out).
  void clear() {
    _cleared++;
    _loading = null;
    _unreadLoading = null;
    _account = null;
    _languageSynced = null;
    DriverLanguage.useAccount(null);
    unreadNotifications.value = 0;
    unreadCounts.value = null;
    DriverPerformanceConfig.live.value = null;
    notifyListeners();
  }

  @override
  void dispose() {
    DriverLanguage.current.removeListener(_tellShownSoon);
    super.dispose();
  }
}
