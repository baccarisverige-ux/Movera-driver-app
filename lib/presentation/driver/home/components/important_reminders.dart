import 'package:flutter/material.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/driver_reminder_rows.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/widgets/large_text.dart';

/// Owner decisions of 2026-10-29, driver group 2 items 2, 3 and 9: the
/// Home sheet's "Important reminders (N)" box, Movera's own design (the
/// owner's example photos were an idea only). It opens and closes; one
/// line per issue, red when it keeps the driver offline, orange when due
/// soon, grey when Movera acts next; a tap on a line fixes it. Hidden when
/// there is nothing to remind.
///
/// Owner 2026-12-23 (new look): one reminder shows its full sentence with a
/// full-width blue button; several are rows with an icon, a name, a status
/// line and their own button.
class ImportantRemindersBox extends StatefulWidget {
  const ImportantRemindersBox({
    super.key,
    required this.store,
    required this.onFix,
    this.onAction,
    this.owner = false,
    this.ownerOfPendingFleet = false,
    this.active = true,
    this.carName,
    this.initiallyOpen = true,
  });

  final DriverRemindersStore store;

  /// A tap on a line with a fix.
  final void Function(DriverReminder reminder) onFix;

  /// A tap on one of the line's buttons (contract v0.18.3 R4: `no_fleet`
  /// has Join a fleet and Start my own company); null: [onFix] with the
  /// line.
  final void Function(DriverReminder reminder, ReminderFix action)? onAction;

  /// False while the account waits for Movera (R10: no "go online" words).
  final bool active;

  /// The fleet owner (the fleet_no_approved_car fix is his).
  final bool owner;

  /// v0.18.159 (review M3): the owner of a fleet that is still pending:
  /// the fleet_not_approved line is grey with "We review it after…".
  final bool ownerOfPendingFleet;

  /// "ABC 123" for a vehicleId, when known.
  final String? Function(String vehicleId)? carName;
  final bool initiallyOpen;

  static const red = Color(0xFFD03A2B);
  static const orange = Color(0xFFE08A00);
  static const grey = Color(0xFF7D898F);

  static Color colorOf(ReminderLevel level) => switch (level) {
    ReminderLevel.blocksOnline => red,
    ReminderLevel.dueSoon => orange,
    ReminderLevel.waiting => grey,
  };

  /// A line's colour: its level's, except grey where Movera acts next
  /// although the driver is offline meanwhile: `account_not_active`, and
  /// `fleet_not_approved` for the owner of a PENDING fleet (contract
  /// v0.18.159 mockup A, review M3).
  static Color lineColorOf(
    DriverReminder item, {
    bool ownerOfPendingFleet = false,
  }) =>
      item.kind == 'account_not_active' ||
          item.kind == 'fleet_not_approved' && ownerOfPendingFleet
      ? grey
      : colorOf(item.level);

  /// The picture of a line; a kind or document this app does not know has
  /// the document or the bell.
  static String iconOf(DriverReminder item) => switch (item.kind) {
    'email_not_verified' => AppAssets.homeDuoMail,
    'vehicle_photos_needed' ||
    'fleet_no_car' ||
    'no_vehicle' => AppAssets.homeDuoTaxi,
    'fleet_not_approved' ||
    'fleet_no_approved_car' ||
    'no_fleet' ||
    'fleet_invitation' => AppAssets.homeDuoFleet,
    'account_not_active' => AppAssets.homeDuoPerson,
    DriverReminder.owesMoveraKind => AppAssets.homeDuoCard,
    _ => switch (item.documentType) {
      'national_id' || 'vtc_card' => AppAssets.homeDuoId,
      'driving_license' => AppAssets.homeDuoLicence,
      'taxi_driver_license' ||
      'taxi_traffic_permit' ||
      'vtc_sticker' => AppAssets.homeDuoTaxi,
      'profile_photo' => AppAssets.homeDuoPerson,
      'info_session' => AppAssets.homeDuoCalendar,
      'company_registration' => AppAssets.homeDuoFleet,
      'bank_statement' => AppAssets.homeDuoCard,
      _ when item.documentType != null || item.kind.startsWith('document_') =>
        AppAssets.homeDuoDocument,
      _ => AppAssets.homeDuoBell,
    },
  };

  @override
  State<ImportantRemindersBox> createState() => _ImportantRemindersBoxState();
}

class _ImportantRemindersBoxState extends State<ImportantRemindersBox> {
  late bool _open = widget.initiallyOpen;

  String _nameOf(String type) =>
      OnboardingSettingsStore.instance.nameOf(type, tr.localeName);

  String? Function(String vehicleId) get _carName =>
      widget.carName ?? widget.store.plateOf;

  Color _colorOf(DriverReminder item) => ImportantRemindersBox.lineColorOf(
    item,
    ownerOfPendingFleet: widget.ownerOfPendingFleet,
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.store,
        OnboardingSettingsStore.instance,
      ]),
      builder: (context, _) {
        final items = widget.store.items;
        if (items.isEmpty) return const SizedBox.shrink();
        final single = items.length == 1;
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: HomeSheetCard(
            key: const ValueKey('home-reminders'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _head(items, single: single),
                if (_open)
                  if (single)
                    _single(items.first)
                  else
                    for (final (i, item) in items.indexed) ...[
                      const HomeSheetLine(small: true),
                      _row(item, i),
                    ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _head(List<DriverReminder> items, {required bool single}) {
    // The dot on the bell: red when he must act, orange when due soon,
    // grey when Movera acts next.
    final colors = {for (final item in items) _colorOf(item)};
    final dot = [
      ImportantRemindersBox.red,
      ImportantRemindersBox.orange,
      ImportantRemindersBox.grey,
    ].firstWhere(colors.contains);
    return Semantics(
      button: true,
      expanded: _open,
      label: _open ? tr.remHide : tr.remShow,
      child: InkWell(
        key: const ValueKey('home-reminders-toggle'),
        onTap: () => setState(() => _open = !_open),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: single ? 63 : 54),
          child: Padding(
            // Open, a single reminder's words follow close under its head.
            padding: EdgeInsets.fromLTRB(
              HomeSheetLook.pad,
              single ? 12 : 6,
              HomeSheetLook.pad,
              !single
                  ? 6
                  : _open
                  ? 5
                  : 12,
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    HomeSheetIcon.asset(AppAssets.homeDuoBell, small: !single),
                    Positioned(
                      right: 0,
                      top: 1,
                      child: Container(
                        key: single
                            ? ValueKey(
                                'home-reminder-0-${items.first.level.name}',
                              )
                            : const ValueKey('home-reminders-dot'),
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: HomeSheetLook.gap),
                Expanded(
                  child: KeepWordsText(
                    tr.remTitle(items.length),
                    textKey: const ValueKey('home-reminders-title'),
                    from: 1,
                    style: HomeSheetLook.rowStyle,
                  ),
                ),
                const SizedBox(width: 8),
                HomeSheetChevron(
                  _open
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ReminderWords _words(DriverReminder item) => reminderWords(
    item,
    nameOf: _nameOf,
    carName: _carName,
    owner: widget.owner,
    active: widget.active,
    ownerOfPendingFleet: widget.ownerOfPendingFleet,
  );

  /// The only reminder: its full sentence and full-width buttons.
  Widget _single(DriverReminder item) {
    final words = _words(item);
    final canFix = item.fix != null;
    final start = isLargeText(context)
        ? HomeSheetLook.pad
        : HomeSheetLook.textStart;
    Widget wide(Widget button) => Padding(
      padding: const EdgeInsets.fromLTRB(
        HomeSheetLook.pad,
        12,
        HomeSheetLook.pad,
        0,
      ),
      child: button,
    );
    return InkWell(
      key: const ValueKey('home-reminder-0'),
      onTap: canFix ? () => widget.onFix(item) : null,
      child: Padding(
        padding: const EdgeInsets.only(bottom: HomeSheetLook.pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.only(left: start, right: HomeSheetLook.pad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepWordsText(
                    words.title,
                    from: 1,
                    style: const TextStyle(
                      color: HomeSheetLook.text,
                      fontSize: 14,
                      height: 1.4,
                      letterSpacing: -0.1,
                    ),
                  ),
                  if (words.detail case final detail?)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: KeepWordsText(
                        detail,
                        from: 1,
                        style: const TextStyle(
                          color: HomeSheetLook.status,
                          fontSize: 13,
                          height: 1.35,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (canFix && words.action != null)
              wide(HomeSheetButton(words.action!, wide: true)),
            for (final action in item.actions)
              wide(_actionButton(item, 0, action, wide: true)),
          ],
        ),
      ),
    );
  }

  /// One of several: icon, name, status, the long explanation and its own
  /// button. A screen reader still hears the full sentence.
  Widget _row(DriverReminder item, int index) {
    final words = _words(item);
    final row = reminderRowWords(
      item,
      words: words,
      nameOf: _nameOf,
      carName: _carName,
    );
    final color = _colorOf(item);
    final canFix = item.fix != null;
    return KeyedSubtree(
      key: ValueKey('home-reminder-$index'),
      child: HomeSheetRow(
        asset: ImportantRemindersBox.iconOf(item),
        name: row.name,
        status: row.status,
        statusKey: ValueKey('home-reminder-$index-${item.level.name}'),
        statusColor: color == ImportantRemindersBox.grey
            ? HomeSheetLook.status
            : color,
        detail: row.detail,
        spoken: [words.title, ?words.detail].join('\n'),
        button: canFix ? row.action : null,
        buttons: [
          for (final action in item.actions) _actionButton(item, index, action),
        ],
        onTap: canFix ? () => widget.onFix(item) : null,
      ),
    );
  }

  Widget _actionButton(
    DriverReminder item,
    int index,
    ReminderFix action, {
    bool wide = false,
  }) {
    return Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('home-reminder-$index-action-${action.target.name}'),
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          final onAction = widget.onAction;
          if (onAction != null) {
            onAction(item, action);
          } else {
            widget.onFix(item);
          }
        },
        child: HomeSheetButton(
          reminderActionLabel(action.target),
          primary: identical(action, item.actions.first),
          wide: wide,
        ),
      ),
    );
  }
}
