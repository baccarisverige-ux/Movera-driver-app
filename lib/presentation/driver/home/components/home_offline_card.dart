import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/contracts/driver_app_config.dart';
import 'package:movera/core/dispatch/offer_rules.dart';
import 'package:movera/core/driver/driver_home_notices.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/phone/phone_checks.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/widgets/large_text.dart';

/// The reminder's reason line for [notice], in the driver's language
/// (contract v0.18.6 `driverHome.setOffline.reasons`); a car blocked by an
/// admin adds the admin's note on its own line.
String offlineReasonText(DriverSetOfflineNotice notice) {
  final note = notice.note?.trim() ?? '';
  final text = switch (notice.reason) {
    DriverOfflineReason.noPosition => tr.offlineReasonNoPosition(
      notice.count ?? DriverAppConfig.defaultNoFixMinutes,
    ),
    DriverOfflineReason.missedOffers => tr.offlineReasonMissedOffers(
      notice.count ?? DriverOfferRules.current.autoOfflineAfter,
    ),
    DriverOfflineReason.appRestart => tr.offlineReasonAppRestart,
    DriverOfflineReason.vehicleBlocked => tr.offlineReasonVehicleBlocked,
    DriverOfflineReason.fleetRemoved => tr.offlineReasonFleetRemoved,
    DriverOfflineReason.accountStatus => tr.offlineReasonAccountStatus,
    DriverOfflineReason.documentsExpired => tr.offlineReasonDocumentsExpired,
    DriverOfflineReason.afterTrip => tr.offlineReasonAfterTrip,
    DriverOfflineReason.movera => tr.offlineReasonMovera,
  };
  return note.isEmpty ? text : '$text\n$note';
}

/// "You're offline" as Home's sheet shows it under "Important reminders".
@immutable
class OfflineReminder {
  const OfflineReminder({
    required this.reason,
    required this.onOk,
    this.checks,
    this.onLocationFixed,
  });

  final String reason;
  final VoidCallback onOk;

  /// The checks; [PhoneChecks.current] when null.
  final PhoneChecks? checks;

  /// The location fix was done: Home reads the location again.
  final VoidCallback? onLocationFixed;
}

/// The driver was set offline (owner 2026-10-31, decisions/driver-g3.md
/// "Reason + phone check"): the real reason and "Check my phone" (location,
/// internet, battery saver, notifications, each with its fix).
///
/// Owner 2026-12-25 (driver-offline-popup-4.png, "make it fit with sheet"):
/// a reminder in the Home sheet like every other, no card of its own. After
/// the check the four lines stand under it, a green check on each good one,
/// and OK closes it.
class HomeOfflineCard extends StatefulWidget {
  const HomeOfflineCard(this.reminder, {super.key, this.single = true});

  final OfflineReminder reminder;

  /// The only reminder: its button is full width, else beside its words.
  final bool single;

  /// Owner: it goes by itself after 2 minutes.
  static const Duration showsFor = Duration(minutes: 2);

  @override
  State<HomeOfflineCard> createState() => _HomeOfflineCardState();
}

class _HomeOfflineCardState extends State<HomeOfflineCard> {
  /// Null: not checked yet.
  Map<PhoneCheckKind, PhoneCheckResult?>? _results;

  PhoneChecks get _checks => widget.reminder.checks ?? PhoneChecks.current;

  Future<void> _checkAll() async {
    setState(
      () => _results = {for (final kind in PhoneCheckKind.values) kind: null},
    );
    final results = await _checks.all();
    if (!mounted) return;
    setState(() => _results = {for (final r in results) r.kind: r});
  }

  Future<void> _fix(PhoneCheckResult result) async {
    setState(() => _results?[result.kind] = null);
    try {
      await _checks.fix(result);
    } catch (_) {
      // The check below says how it is now.
    }
    if (result.kind == PhoneCheckKind.location) {
      widget.reminder.onLocationFixed?.call();
    }
    PhoneCheckResult again;
    try {
      again = await _checks.check(result.kind).timeout(PhoneChecks.limit);
    } catch (_) {
      again = PhoneCheckResult.unknown(result.kind);
    }
    if (!mounted) return;
    setState(() => _results?[result.kind] = again);
  }

  static const _wide = EdgeInsets.fromLTRB(
    HomeSheetLook.pad,
    0,
    HomeSheetLook.pad,
    14.3,
  );

  /// "Check my phone" and "OK": the whole button, not the row, takes the tap.
  Widget _button(String key, String label, VoidCallback onTap) => Padding(
    padding: _wide,
    child: Semantics(
      button: true,
      child: InkWell(
        key: ValueKey<String>(key),
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: HomeSheetButton(label, wide: true),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final beside = results == null && !widget.single;
    final row = HomeSheetRow(
      asset: AppAssets.homeBoldPhone,
      name: tr.offlineCardTitle,
      nameKey: const ValueKey<String>('offline-card-title'),
      status: widget.reminder.reason,
      statusKey: const ValueKey<String>('offline-card-reason'),
      button: beside ? tr.offlineCheckPhone : null,
    );
    return Column(
      key: const ValueKey<String>('home-offline-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: beside ? 0 : 66),
            child: beside
                ? InkWell(
                    key: const ValueKey<String>('offline-card-check'),
                    onTap: _checkAll,
                    child: row,
                  )
                : row,
          ),
        ),
        if (results == null && !beside)
          _button('offline-card-check', tr.offlineCheckPhone, _checkAll),
        if (results != null) ...[
          ColoredBox(
            color: MoveraTokens.of(context).line,
            child: const SizedBox(height: 1),
          ),
          for (final kind in PhoneCheckKind.values) ...[
            if (kind.index > 0) const HomeSheetLine(),
            _CheckLine(kind: kind, result: results[kind], onFix: _fix),
          ],
          const SizedBox(height: 11),
          _button('offline-card-ok', tr.ok, widget.reminder.onOk),
        ],
      ],
    );
  }
}

/// One line of the phone check; null [result]: still checking.
class _CheckLine extends StatelessWidget {
  const _CheckLine({
    required this.kind,
    required this.result,
    required this.onFix,
  });

  final PhoneCheckKind kind;
  final PhoneCheckResult? result;
  final void Function(PhoneCheckResult result) onFix;

  String get _label => switch (kind) {
    PhoneCheckKind.location => tr.offlineCheckLocation,
    PhoneCheckKind.internet => tr.offlineCheckInternet,
    PhoneCheckKind.batterySaver => tr.offlineCheckBattery,
    PhoneCheckKind.notifications => tr.offlineCheckNotifications,
  };

  String get _asset => switch (kind) {
    PhoneCheckKind.location => AppAssets.homeBoldPin,
    PhoneCheckKind.internet => AppAssets.homeBoldWifi,
    PhoneCheckKind.batterySaver => AppAssets.homeBoldBattery,
    PhoneCheckKind.notifications => AppAssets.homeBoldBell,
  };

  // The colour is set where it is drawn (MoveraTokens.text).
  static const TextStyle _style = TextStyle(
    fontSize: 15.3,
    height: 1.25,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.13,
  );

  @override
  Widget build(BuildContext context) {
    final result = this.result;
    final state = result?.state;
    final name = kind.name;
    final String? note = switch (state) {
      null => tr.offlineChecking,
      PhoneCheckState.unknown => tr.offlineCheckUnknown,
      PhoneCheckState.problem
          when result?.fix == PhoneCheckFix.browserSettings =>
        tr.offlineCheckBrowser,
      _ => null,
    };
    final String? action = state != PhoneCheckState.problem
        ? null
        : switch (result?.fix) {
            PhoneCheckFix.turnOn => tr.offlineFixTurnOn,
            PhoneCheckFix.openSettings => tr.locationOpenSettings,
            PhoneCheckFix.retry => tr.retry,
            _ => null,
          };
    final Widget? mark = switch (state) {
      null =>
        MediaQuery.disableAnimationsOf(context)
            ? null
            : SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: MoveraTokens.of(context).chevronStrong,
                ),
              ),
      PhoneCheckState.ok => const _GoodMark(
        key: ValueKey<String>('offline-check-good'),
      ),
      PhoneCheckState.problem when action == null => Icon(
        Icons.cancel_rounded,
        color: MoveraTokens.of(context).danger,
        size: 20,
      ),
      PhoneCheckState.unknown => Icon(
        Icons.remove_circle_outline_rounded,
        color: MoveraTokens.of(context).chevronStrong,
        size: 20,
      ),
      _ => null,
    };
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        KeepWordsText(
          _label,
          from: 1,
          style: _style.copyWith(color: MoveraTokens.of(context).text),
        ),
        if (note != null)
          KeepWordsText(
            note,
            from: 1,
            style: HomeSheetLook.statusStyle(context),
          ),
      ],
    );
    final fix = action == null || result == null
        ? null
        : _FixPill(
            key: ValueKey<String>('offline-check-$name-fix'),
            label: action,
            onTap: () => onFix(result),
          );
    return Semantics(
      container: true,
      child: ConstrainedBox(
        key: ValueKey<String>(
          'offline-check-$name-${state?.name ?? 'checking'}',
        ),
        constraints: const BoxConstraints(minHeight: 44.4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: HomeSheetLook.pad),
          child: Row(
            children: [
              HomeSheetIcon(_asset),
              const SizedBox(width: HomeSheetLook.gap),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    // Beside the words where they stay on one line.
                    final beside =
                        fix != null &&
                        textWidth(context, _label, _style) +
                                8 +
                                _FixPill.widthOf(context, fix.label) <=
                            box.maxWidth;
                    return Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: fix == null || beside
                                ? words
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: words,
                                      ),
                                      fix,
                                    ],
                                  ),
                          ),
                        ),
                        if (beside) fix,
                        if (mark != null) ...[const SizedBox(width: 8), mark],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The light grey button of a line that is wrong; the tap area is 44 high.
class _FixPill extends StatelessWidget {
  const _FixPill({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  // The colour is set where it is drawn (MoveraTokens.text).
  static const TextStyle _style = TextStyle(
    fontSize: 12.4,
    height: 1.2,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const double _sidePad = 12;

  static double widthOf(BuildContext context, String label) =>
      textWidth(context, label, _style) + 2 * _sidePad + 1;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 30),
            padding: const EdgeInsets.symmetric(
              horizontal: _sidePad,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: MoveraTokens.of(context).surface,
              borderRadius: BorderRadius.circular(15),
            ),
            child: KeepWordsText(
              label,
              from: 1,
              style: _style.copyWith(color: MoveraTokens.of(context).text),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The green check of a good line.
class _GoodMark extends StatelessWidget {
  const _GoodMark({super.key});

  Color get color => const Color(0xFF25A862);

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size.square(18), painter: _GoodPainter(color));
}

class _GoodPainter extends CustomPainter {
  const _GoodPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.drawPath(
      Path()
        ..moveTo(5 * s, 12.5 * s)
        ..lineTo(9.5 * s, 17 * s)
        ..lineTo(19 * s, 7.5 * s),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GoodPainter old) => old.color != color;
}
