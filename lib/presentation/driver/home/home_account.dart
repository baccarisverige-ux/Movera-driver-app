part of 'home.dart';

// The driver's account on Home (Round 3):
// - the admin's driving limit, 12 h of work then 6 h of rest (Q25): island
//   warnings at 30 and 10 min left; at the limit Radar goes offline and
//   going online waits for "Rest until 04:30";
// - Important reminders (contract v0.17.0, owner group 2 items 1, 2, 3
//   and 9): the server's list on the Home sheet; a red line (a missing or
//   expired document, no approved car, no car picked, the account not
//   active) keeps the driver offline and the island says why;
// - notifications (Q31): popups on the island, also while offline;
// - driver app texts from admin (Q30).

class _HomeAccountState {
  /// Driving-limit warnings, the limit and the end of the rest.
  final List<Timer> drivingTimers = <Timer>[];

  /// Minutes-left warnings already given in this stretch of work.
  final Set<int> warned = <int>{};

  /// Demo notifications that arrive while Home is open.
  final List<Timer> arrivalTimers = <Timer>[];

  /// R6 (owner 2026-10-30, "Update + notice"): the profile, the bell and
  /// the reminders are read again every 60 s while Home is open.
  Timer? refreshTimer;

  VoidCallback? feedListener;

  /// A push while the app is open: the unread count is read again.
  VoidCallback? pushListener;
  VoidCallback? remindersListener;
  VoidCallback? categoriesListener;

  /// SV: a ride stage starts / stops the driving clock (only driving
  /// counts); Home plans the warnings and the limit again.
  VoidCallback? drivingListener;

  /// Job 19: the Suspended state Home last followed.
  bool suspended = false;

  /// The rest that ended, so "Rest over" comes once.
  DateTime? restEnding;

  void cancelDriving() {
    for (final timer in drivingTimers) {
      timer.cancel();
    }
    drivingTimers.clear();
  }

  void dispose() {
    cancelDriving();
    refreshTimer?.cancel();
    refreshTimer = null;
    for (final timer in arrivalTimers) {
      timer.cancel();
    }
    arrivalTimers.clear();
    if (pushListener case final listener?) {
      ForegroundNotices.instance.pushes.removeListener(listener);
    }
    if (feedListener case final listener?) {
      DriverNotificationFeed.instance.changes.removeListener(listener);
    }
    if (remindersListener case final listener?) {
      DriverRemindersStore.instance.removeListener(listener);
    }
    if (categoriesListener case final listener?) {
      DriverCategoryChoice.off.removeListener(listener);
    }
    if (drivingListener case final listener?) {
      DrivingTimeClock.instance.removeListener(listener);
    }
  }
}

/// The Home states whose badges were requested once (extensions carry no fields).
final Set<int> _badgesRequested = <int>{};

/// D12-5: when each Home last asked for its badges.
final Expando<DateTime> _badgesReadAt = Expando<DateTime>('badgesReadAt');

extension _HomeAccount on _DriverHomeState {
  void _skipActivationDemo() {
    _rebuild(() {
      isAccountActivated = true;
      _activationHold = false;
    });
    if (_panelController.isAttached) {
      unawaited(_snapSheet.springTo(0));
    }
  }

  DrivingTimeClock get _drivingClock => DrivingTimeClock.instance;
  DriverNotificationFeed get _feed => DriverNotificationFeed.instance;

  /// From initState: admin texts, listeners, the demo arrivals (none on
  /// a live build, G3-D1).
  void _startAccount() {
    DriverAppTexts.overrides = _adminHomeConfig.appTexts;
    final account = _account..suspended = _driverSession.isSuspended;
    final onFeed = account.feedListener = _showNoticePopups;
    _feed.changes.addListener(onFeed);
    // The bell on the map did this until it left the map (owner 2026-12-24):
    // the side menu's count stays right.
    final onPush = account.pushListener = () {
      final session = mounted ? accountSessionOf(context) : null;
      if (session != null) unawaited(session.refreshUnread());
    };
    ForegroundNotices.instance.pushes.addListener(onPush);
    final onReminders = account.remindersListener = _onRemindersChanged;
    DriverRemindersStore.instance.addListener(onReminders);
    final onCategories = account.categoriesListener = _HomeOfferRules(
      this,
    )._onCategoriesChanged;
    DriverCategoryChoice.off.addListener(onCategories);
    // SV: after the current build (a ride controller may start the clock
    // while its screen builds).
    final onDriving = account.drivingListener = () => scheduleMicrotask(() {
      if (mounted) {
        _syncDrivingLimit();
        _rebuild(() {});
      }
    });
    _drivingClock.addListener(onDriving);
    _syncDrivingLimit();
    account.refreshTimer = Timer.periodic(onboardingRefreshEvery, (_) {
      if (mounted && _liveVisible) {
        _refreshLiveBadges();
      }
    });
    for (final (after, make) in _feed.takeArrivals()) {
      account.arrivalTimers.add(
        Timer(after, () {
          if (mounted) {
            _feed.add(make(_feed.now));
          }
        }),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _showNoticePopups();
    });
  }

  void _stopAccount() => _account.dispose();

  /// Job 19: the account was suspended or is active again while Home is
  /// open. Suspended closes every offer as going offline does (an Accept
  /// already sent is answered first, Decision 3).
  void _followSuspension() {
    final now = _driverSession.isSuspended;
    if (now == _account.suspended) return;
    _account.suspended = now;
    if (now) {
      _HomeOfferRules(this)._forcedOffline(() {});
    } else if (accountSessionOf(context)?.account?.isActive ?? false) {
      isAccountActivated = true;
      _activationHold = false;
    }
  }

  // Driving limit (Q25).

  /// Plans the warnings, the limit and the end of the rest for the
  /// driver's state now. Runs on every availability change.
  void _syncDrivingLimit() {
    final account = _account..cancelDriving();
    final clock = _drivingClock;
    final rule = clock.rule;
    if (!rule.on) {
      return;
    }
    if (clock.running) {
      if (clock.noLimit) {
        return;
      }
      final left = clock.left;
      for (final minutes in rule.warnMinutesLeft) {
        final at = left - Duration(minutes: minutes);
        if (at > Duration.zero) {
          // Ahead again after a rest.
          account.warned.remove(minutes);
          account.drivingTimers.add(Timer(at, () => _drivingWarning(minutes)));
        }
      }
      if (rule.blockAtLimit) {
        account.drivingTimers.add(Timer(left, _drivingLimitReached));
      }
      return;
    }
    final until = clock.restUntil;
    if (until != null) {
      account.restEnding = until;
      account.drivingTimers.add(
        Timer(until.difference(ScheduledClock.realNow()), _restOver),
      );
    }
  }

  void _drivingWarning(int minutes) {
    if (!mounted || !_account.warned.add(minutes)) {
      return;
    }
    IslandMessages.show(HomeIslandNotices.drivingLeft(minutes));
  }

  /// At the limit: "Rest until 04:30", and Radar goes offline. On a
  /// trip, the driver finishes it first and is offline after it.
  void _drivingLimitReached() {
    if (!mounted || !_drivingClock.running) {
      return;
    }
    final until = _drivingClock.restUntil;
    if (until != null) {
      IslandMessages.show(HomeIslandNotices.restUntil(clockLabel(until)));
    }
    if (_driverSession.activeTripId != null) {
      _driverSession.setOnline(false);
      return;
    }
    // A claim with dispatch is answered first (Decision 3).
    // The radar's REST says why: no offline card.
    _HomeOfferRules(this)._forcedOffline(() {});
  }

  void _restOver() {
    final account = _account;
    if (!mounted || account.restEnding == null) {
      return;
    }
    account.restEnding = null;
    account.warned.clear();
    _feed.add(DriverNotices.restOver(_feed.now));
    _rebuild(() {});
  }

  // Important reminders (contract v0.17.0).

  void _onRemindersChanged() {
    if (!mounted) {
      return;
    }
    _rebuild(() {});
  }

  /// The words of the first red line, for the island and the orb.
  String? _blockingReminderText() {
    if (MinAppVersion.mustUpdate.value) return tr.minVersionTitle;
    final first = DriverRemindersStore.instance.firstBlocking;
    if (first == null) {
      return null;
    }
    return reminderWords(
      first,
      nameOf: (type) =>
          OnboardingSettingsStore.instance.nameOf(type, tr.localeName),
      owner: accountSessionOf(context)?.account?.fleet?.isOwner ?? false,
      active: isAccountActivated,
    ).title;
  }

  /// R10 (owner 2026-10-30): the hold sheet's first line names the real
  /// first reason.
  String _holdHeadline() {
    // The approved picture (owner 2026-12-23): a document to send is said
    // as such; its own row names it. Else the first red reminder (R10).
    if (DriverRemindersStore.instance.items.any(
      (item) =>
          item.blocksOnline &&
          item.renewalStatus != 'in_review' &&
          item.fix?.target == ReminderFixTarget.document,
    )) {
      return tr.holdBeingChecked;
    }
    return holdHeadline(
      DriverRemindersStore.instance.list,
      nameOf: (type) =>
          OnboardingSettingsStore.instance.nameOf(type, tr.localeName),
      owner: accountSessionOf(context)?.account?.fleet?.isOwner ?? false,
    );
  }

  /// Opens the Home sheet on the reminders.
  void _showReminders() {
    if (!mounted || !_panelController.isAttached) {
      return;
    }
    unawaited(_springPanelTo(1));
  }

  /// A tap on a reminder line: the upload guide, "How to book", My fleet,
  /// the car list or the e-mail check (`ReminderFix.target`).
  Future<void> _fixReminder(
    DriverReminder reminder, [
    ReminderFix? action,
  ]) async {
    final session = accountSessionOf(context);
    final fix = action ?? reminder.fix;
    if (!mounted || session == null || fix == null) {
      return;
    }
    // Contract v0.18.5 (G2-D5.6): Accept / Decline answer the invitation
    // here, on Home.
    if (fix.target == ReminderFixTarget.acceptInvitation ||
        fix.target == ReminderFixTarget.declineInvitation) {
      final id = fix.invitationId ?? reminder.invitationId;
      if (id == null) return;
      await _answerInvitation(
        session,
        id,
        accept: fix.target == ReminderFixTarget.acceptInvitation,
      );
      return;
    }
    if (fix.target == ReminderFixTarget.infoSession) {
      await showVirtualSession(
        context,
        status: reminder.status ?? 'waiting_for_movera',
      );
      if (mounted) _refreshLiveBadges();
      return;
    }
    // G30: the mapping lives in reminder_fix_page.dart (tested there).
    final page = reminderFixPage(session, reminder, fix);
    await pushSingle(context, MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) {
      _refreshLiveBadges();
    }
  }

  /// `POST /driver/fleet/invitations/{invitationId}/accept | decline`
  /// (Idempotency-Key), then the reminders and the profile again.
  Future<void> _answerInvitation(
    DriverAccountSession session,
    String invitationId, {
    required bool accept,
  }) async {
    try {
      if (accept) {
        await session.repository.acceptInvitation(invitationId);
      } else {
        await session.repository.declineInvitation(invitationId);
      }
    } catch (error) {
      if (!mounted) return;
      IslandMessages.show(
        IslandMessage(
          title: accountErrorMessage(error, fallback: tr.fleetInvitationGone),
          tone: IslandTone.warning,
        ),
      );
    }
    if (mounted) _refreshLiveBadges();
  }

  /// The Home sheet box (live builds; in the demo only the phone's own
  /// and "You're offline").
  Widget _remindersBox() {
    final session = accountSessionOf(context);
    final offline = _HomeOnlineGate(this)._offlineReminder();
    final update = MinAppVersion.mustUpdate.value
        ? const HomeUpdateReminder()
        : null;
    if (session == null &&
        update == null &&
        _gate.location == null &&
        offline == null) {
      return const SizedBox.shrink();
    }
    return ImportantRemindersBox(
      update: update,
      phone: _gate.location,
      offline: offline,
      store: DriverRemindersStore.instance,
      owner: session?.account?.fleet?.isOwner ?? false,
      // v0.18.159 (review M3): grey + "We review it after…" only here.
      ownerOfPendingFleet:
          (session?.account?.fleet?.isOwner ?? false) &&
          session?.account?.fleet?.status == 'pending',
      active: isAccountActivated,
      onFix: (reminder) => unawaited(_fixReminder(reminder)),
      onAction: (reminder, action) => unawaited(_fixReminder(reminder, action)),
    );
  }

  // Going online.

  /// True when the driver can't go online now; the island says why.
  bool _blocksGoingOnline() {
    final rest = _drivingClock.restUntil;
    if (rest != null && !MinAppVersion.mustUpdate.value) {
      IslandMessages.show(HomeIslandNotices.restUntil(clockLabel(rest)));
      return true;
    }
    // Owner items 1, 3 and 9: a red reminder keeps the driver offline
    // (the server refuses too); the island says why, the sheet shows all.
    final reason = _blockingReminderText();
    if (reason != null) {
      IslandMessages.show(
        HomeIslandNotices.holdReminder(
          tr.remCantGoOnline(reason),
          _showReminders,
        ),
      );
      _showReminders();
      return true;
    }
    return false;
  }

  /// What the radar orb says while going online waits: "REST · Until
  /// 04:30" or "HOLD · Document expired".
  ({String status, String subtitle})? _onlineHold() {
    final rest = _drivingClock.restUntil;
    if (rest != null) {
      return (status: tr.statusRest, subtitle: tr.untilTime(clockLabel(rest)));
    }
    final reason = _blockingReminderText();
    if (reason != null) {
      return (status: tr.statusHold, subtitle: reason);
    }
    return null;
  }

  /// R10-7: offline and on hold, the island keeps the reason until it is
  /// fixed; a tap opens the matching sheet. Same order as [_goOnline].
  IslandMessage? _islandHold() {
    if (_isOnline || _driverSession.activeTripId != null) {
      return null;
    }
    if (_driverSession.isSuspended) {
      return HomeIslandNotices.holdSuspended(
        () => unawaited(
          showDriverSuspendedSheet(context, session: _driverSession),
        ),
      );
    }
    if (!isAccountActivated) {
      return HomeIslandNotices.holdNotActive(_goOnline);
    }
    final rest = _drivingClock.restUntil;
    if (rest != null) {
      return HomeIslandNotices.holdRest(
        clockLabel(rest),
        _HomeMapSheet(this)._openDrivingTime,
      );
    }
    final reason = _blockingReminderText();
    if (reason != null) {
      return HomeIslandNotices.holdReminder(reason, _showReminders);
    }
    return null;
  }

  // Notifications (Q31).

  /// New notifications show on the island, online or not. A tap opens
  /// what they are about.
  void _showNoticePopups() {
    if (!mounted) {
      return;
    }
    for (final notice in _feed.takePopups()) {
      IslandMessages.show(
        HomeIslandNotices.notice(
          notice.island!,
          tone: switch (notice.kind) {
            DriverNoticeKind.documentExpiring ||
            DriverNoticeKind.scheduledPaused => IslandTone.warning,
            DriverNoticeKind.restOver ||
            DriverNoticeKind.documentApproved => IslandTone.success,
            _ => IslandTone.info,
          },
          onTap: switch (notice.action) {
            DriverNoticeAction.uploadDocument => _openDocuments,
            DriverNoticeAction.viewScheduledRides => _openScheduledRides,
            null =>
              notice.group == DriverNoticeGroup.demand
                  ? _openNotifications
                  : null,
          },
        ),
      );
    }
  }

  void _openNotifications() {
    if (!mounted) {
      return;
    }
    // G3-D1: a live build has one list, the server's (the bell's).
    final session = accountSessionOf(context);
    if (session != null) {
      unawaited(_openServerNotifications(session));
      return;
    }
    pushSingle(
      context,
      MaterialPageRoute<void>(
        // Job 4 step 5d: the same screen as a live build, over the demo's
        // own notices.
        builder: (_) => notificationsScreen(dispatchRepository: _dispatch),
      ),
    );
  }

  // Round 4b (live): the server's notifications and the invitation badge.

  Future<void> _openServerNotifications(DriverAccountSession session) async {
    if (!mounted) {
      return;
    }
    await pushSingle(
      context,
      MaterialPageRoute<void>(
        builder: (_) => notificationsScreen(account: session),
      ),
    );
    _refreshLiveBadges();
  }

  /// Home's first dependencies pass only (didChangeDependencies may run again).
  void _refreshLiveBadgesOnce() {
    if (_badgesRequested.add(hashCode)) {
      _refreshLiveBadges();
    }
  }

  /// The profile (the invitation count) and the unread count, when Home
  /// opens, comes back on top or the app returns; nothing in the demo.
  /// D12-5: the app came back; the badges only when [badgesDueOnResume].
  void _refreshLiveBadgesOnResume() {
    if (badgesDueOnResume(_badgesReadAt[this], badgesClock())) {
      _refreshLiveBadges();
    }
  }

  /// G27: a page, sheet or dialog over Home closed: the badges by the
  /// same 60 s rule as a resume, but at once after a trip (its end changed
  /// the account). Notifications, a reminder fix and an invitation answer
  /// read them again themselves when they close.
  void _refreshLiveBadgesOnBack() {
    if (_coveredByTrip ||
        badgesDueOnResume(_badgesReadAt[this], badgesClock())) {
      _refreshLiveBadges();
    }
  }

  void _refreshLiveBadges() {
    if (!mounted || !DriverRuntimeConfig.current.authRequired) {
      return;
    }
    final session = accountSessionOf(context);
    if (session == null) {
      return;
    }
    _badgesReadAt[this] = badgesClock();
    // Contract v0.18.145 (`loadCut.homeBadges`): the profile, the unread
    // count, the reminders and the country's settings (names of the admin's
    // own document types) in one request; the four reads on an older server.
    unawaited(
      refreshHomeBadges(
        session,
        afterProfile: () {
          if (mounted) {
            _rebuild(() {});
            // G3-R1: the server set the driver offline (no position).
            _HomeOnlineGate(this)._checkServerSetOffline(session);
            _HomeOnlineGate(this)._serverOfflineOnOpen(session);
          }
        },
      ),
    );
  }

  void _openDocuments() {
    if (!mounted) {
      return;
    }
    pushSingle(
      context,
      MaterialPageRoute<void>(builder: (_) => driverDocumentsScreen()),
    );
  }
}
