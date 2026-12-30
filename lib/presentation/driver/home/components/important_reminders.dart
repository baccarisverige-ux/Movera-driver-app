import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/driver_reminder_rows.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';
import 'package:movera/core/onboarding/onboarding_settings.dart';
import 'package:movera/presentation/driver/home/components/home_offline_card.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/presentation/driver/home/components/home_update_reminder.dart';

/// Owner decisions of 2026-10-29, driver group 2 items 2, 3 and 9: the
/// Home sheet's "Important reminders (N)" box, Movera's own design (the
/// owner's example photos were an idea only). It opens and closes; one
/// line per issue, red when it keeps the driver offline, orange when due
/// soon, grey when Movera acts next; a tap on a line fixes it. Hidden when
/// there is nothing to remind.
///
/// Owner 2026-12-24 (new look): one reminder shows its full sentence with a
/// full-width blue button; several are rows with an icon, a name, a status
/// line and their own button.
/// A reminder of the phone itself, not of the server (location is off, owner
/// 2026-12-25): [text] whole, one button.
@immutable
class PhoneReminder {
  const PhoneReminder({
    required this.text,
    required this.action,
    required this.onFix,
  });

  final String text;
  final String action;
  final VoidCallback onFix;
}

class ImportantRemindersBox extends StatefulWidget {
  const ImportantRemindersBox({
    super.key,
    required this.store,
    required this.onFix,
    this.onAction,
    this.update,
    this.phone,
    this.offline,
    this.owner = false,
    this.ownerOfPendingFleet = false,
    this.active = true,
    this.carName,
    this.initiallyOpen = true,
  });

  final DriverRemindersStore store;

  /// "Update Movera to continue" (owner 2026-12-25): stands first.
  final HomeUpdateReminder? update;

  /// After [update].
  final PhoneReminder? phone;

  /// "You're offline", after [phone] (owner 2026-12-25).
  final OfflineReminder? offline;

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

  // The levels, by their light colours (tests and logic compare them);
  // drawn with [drawn] in the theme's tokens (dark mode G1).
  static const red = MoveraPageColors.red;
  static const orange = MoveraPageColors.amber;
  static const grey = Color(0xFF7D898F);

  /// The colour a level is drawn in: [red] = danger, [orange] = warning.
  static Color drawn(BuildContext context, Color level) {
    final k = MoveraTokens.of(context);
    if (level == red) return k.danger;
    if (level == orange) return k.warning;
    return level;
  }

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
    'email_not_verified' => AppAssets.homeBoldMail,
    'vehicle_photos_needed' ||
    'fleet_no_car' ||
    'no_vehicle' => AppAssets.homeBoldTaxi,
    'fleet_not_approved' ||
    'fleet_no_approved_car' ||
    'no_fleet' ||
    'fleet_invitation' => AppAssets.homeBoldFleet,
    'account_not_active' => AppAssets.homeBoldPerson,
    DriverReminder.owesMoveraKind => AppAssets.homeBoldCard,
    _ => switch (item.documentType) {
      'national_id' || 'vtc_card' => AppAssets.homeBoldId,
      'driving_license' => AppAssets.homeBoldLicence,
      'taxi_driver_license' ||
      'taxi_traffic_permit' ||
      'vtc_sticker' => AppAssets.homeBoldTaxi,
      'profile_photo' => AppAssets.homeBoldPerson,
      'info_session' => AppAssets.homeBoldCalendar,
      'company_registration' => AppAssets.homeBoldFleet,
      'bank_statement' => AppAssets.homeBoldCard,
      _ when item.documentType != null || item.kind.startsWith('document_') =>
        AppAssets.homeBoldDocument,
      _ => AppAssets.homeBoldBell,
    },
  };

  @override
  State<ImportantRemindersBox> createState() => _ImportantRemindersBoxState();
}

class _ImportantRemindersBoxState extends State<ImportantRemindersBox> {
  late bool _open = widget.initiallyOpen;

  @override
  void didUpdateWidget(ImportantRemindersBox old) {
    super.didUpdateWidget(old);
    if (old.update == null && widget.update != null ||
        old.phone == null && widget.phone != null ||
        old.offline == null && widget.offline != null) {
      _open = true;
    }
  }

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
        final phone = widget.phone;
        final offline = widget.offline;
        final update = widget.update;
        final own = [update, phone, offline].nonNulls.length;
        final count = items.length + own;
        if (count == 0) return const SizedBox.shrink();
        final single = count == 1;
        return Column(
          key: const ValueKey('home-reminders'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(count),
            if (_open)
              HomeSheetBand(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (update != null)
                      HomeUpdateReminder(
                        single: single,
                        openStore: update.openStore,
                      ),
                    if (phone != null) ...[
                      if (update != null) const HomeSheetLine(),
                      _phoneRow(phone, single: single),
                    ],
                    if (offline != null) ...[
                      if (own > 1) const HomeSheetLine(),
                      HomeOfflineCard(offline, single: single),
                    ],
                    if (single && own == 0)
                      _single(items.first)
                    else
                      for (final (i, item) in items.indexed) ...[
                        if (i > 0 || own > 0) const HomeSheetLine(),
                        _row(item, i),
                      ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  /// "Important reminders (N)" over the band; the whole line opens and
  /// closes it.
  Widget _head(int count) => Semantics(
    button: true,
    expanded: _open,
    label: _open ? tr.remHide : tr.remShow,
    child: InkWell(
      key: const ValueKey('home-reminders-toggle'),
      onTap: () => setState(() => _open = !_open),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: HomeSheetSection(
            tr.remTitle(count),
            textKey: const ValueKey('home-reminders-title'),
            trailing: HomeSheetChevron(
              quarterTurns: _open ? 3 : 1,
              size: 16.3,
              stroke: 1.5,
            ),
          ),
        ),
      ),
    ),
  );

  ReminderWords _words(DriverReminder item) => reminderWords(
    item,
    nameOf: _nameOf,
    carName: _carName,
    owner: widget.owner,
    active: widget.active,
    ownerOfPendingFleet: widget.ownerOfPendingFleet,
  );

  /// The phone's own reminder: its sentence and its button, full width when
  /// it is alone. A screen reader says it when it comes.
  Widget _phoneRow(PhoneReminder phone, {required bool single}) {
    final (name, rest) = _firstSentence(phone.text);
    return Semantics(
      liveRegion: true,
      child: InkWell(
        key: const ValueKey('home-reminder-phone'),
        onTap: phone.onFix,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: single ? 66 : 0),
              child: HomeSheetRow(
                asset: AppAssets.homeBoldBell,
                name: name,
                status: rest,
                spoken: phone.text,
                button: single ? null : phone.action,
              ),
            ),
            if (single)
              Padding(
                padding: _wide,
                child: HomeSheetButton(phone.action, wide: true),
              ),
          ],
        ),
      ),
    );
  }

  static const _wide = EdgeInsets.fromLTRB(
    HomeSheetLook.pad,
    0,
    HomeSheetLook.pad,
    14.3,
  );

  /// The only reminder: its full sentence and full-width buttons. Its
  /// first sentence is the name, the rest stands under it.
  Widget _single(DriverReminder item) {
    final words = _words(item);
    final canFix = item.fix != null;
    // A line with money in it (owes Movera) is read whole: its amount and
    // its rule stay one sentence, as the contract writes them (J11).
    final (title, rest) = item.owed != null
        ? (words.title, null)
        : _firstSentence(words.title);
    final color = _colorOf(item);
    return InkWell(
      key: const ValueKey('home-reminder-0'),
      onTap: canFix ? () => widget.onFix(item) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 66),
            child: HomeSheetRow(
              asset: ImportantRemindersBox.iconOf(item),
              name: title,
              // A one-sentence reminder (no fleet) still says its level, in
              // its colour, as the rows of several do.
              status:
                  [?rest, ?words.detail].join('\n').orNull ??
                  reminderRowWords(
                    item,
                    words: words,
                    nameOf: _nameOf,
                    carName: _carName,
                  ).status,
              statusKey: ValueKey('home-reminder-0-${item.level.name}'),
              // "Tap to verify it" says what the button does: grey, as in
              // the approved picture. Needed for approval it stays red (G30).
              statusColor:
                  item.kind == 'email_not_verified' &&
                          item.level != ReminderLevel.blocksOnline ||
                      color == ImportantRemindersBox.grey
                  ? MoveraTokens.of(context).textSecond
                  : ImportantRemindersBox.drawn(context, color),
              spoken: [words.title, ?words.detail].join('\n'),
            ),
          ),
          if (canFix && words.action != null)
            Padding(
              padding: _wide,
              child: HomeSheetButton(words.action!, wide: true),
            ),
          for (final action in item.actions)
            Padding(
              padding: _wide,
              child: _actionButton(item, 0, action, wide: true),
            ),
        ],
      ),
    );
  }

  /// "Your e-mail is not verified. Tap to verify it." in two parts; a text
  /// of one sentence stays whole.
  static (String, String?) _firstSentence(String text) {
    final at = text.indexOf('. ');
    if (at < 0) return (text, null);
    final rest = text.substring(at + 2);
    final one = !rest.contains('. ') && rest.endsWith('.');
    return (
      text.substring(0, at),
      one ? rest.substring(0, rest.length - 1) : rest,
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
            ? MoveraTokens.of(context).textSecond
            : ImportantRemindersBox.drawn(context, color),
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

extension on String {
  String? get orNull => isEmpty ? null : this;
}
