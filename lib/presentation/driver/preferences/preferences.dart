import 'package:movera/core/contracts/category_catalog.dart';
import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:movera/core/dispatch/claim_lock.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';

class Preferences extends StatefulWidget {
  const Preferences({super.key, this.repository});
  final SettingsRepository? repository;

  @override
  State<Preferences> createState() => _PreferencesState();
}

class _PreferencesState extends State<Preferences> {
  // Taps close together go up as one save (the last state wins).
  static const Duration _saveDelay = Duration(milliseconds: 300);

  // Stored order: the saved `selected` list is indexed by this list, so new
  // categories are only ever appended. It matches DriverCategoryAccess.all,
  // which restores the choice at app start. [_displayOrder] controls the
  // list.
  final List<_DriverCategory> _categories = [
    _DriverCategory(title: 'Movera', subtitle: tr.prefStandardEveryday),
    _DriverCategory(title: 'Comfort', subtitle: tr.prefExtraComfort),
    _DriverCategory(title: 'Premium', subtitle: tr.prefLuxuryPremium),
    _DriverCategory(title: 'Priority', subtitle: tr.prefFasterPickup),
    _DriverCategory(title: 'Movera XL', subtitle: tr.prefSixSeat),
    _DriverCategory(title: 'Electric', subtitle: tr.prefLowEmissions),
    _DriverCategory(title: 'Movera Pet', subtitle: tr.prefPetFriendly),
    _DriverCategory(title: 'Booster Seat', subtitle: tr.prefChildSeat),
  ];

  static const List<int> _displayOrder = [0, 1, 2, 3, 4, 5, 6, 7];

  List<int> get _allowed => [
    for (final index in _displayOrder)
      if (DriverCategoryAccess.current.allows(_categories[index].title)) index,
  ];

  /// Only the categories admin allows from the car (Q27), in list order: on
  /// live those of the driver's profile, all while it is not known or when
  /// this app knows none of them (never an empty page).
  List<int> get _visible {
    final own = accountSessionOf(context)?.account?.categoryIds ?? const [];
    if (own.isEmpty) return _allowed;
    final names = {for (final id in own) CategoryCatalog.labelOf(id)};
    if (!_categories.any((c) => names.contains(c.title))) return _allowed;
    return [
      for (final index in _allowed)
        if (names.contains(_categories[index].title)) index,
    ];
  }

  late List<bool> _selected;

  late final _settings = widget.repository ?? SettingsRepository();
  bool _loading = true;
  bool _restoreFailed = false;
  bool _restoring = false;
  // Owner 2026-11-25: no Save button; each tap saves at once. The last
  // state the save accepted, so a failed save can put the boxes back.
  late List<bool> _confirmed;
  Timer? _saveTimer;
  bool _saving = false;
  bool _saveAgain = false;
  bool get _canEdit =>
      mounted &&
      ModalRoute.of(context)?.isCurrent == true &&
      !_loading &&
      !_restoreFailed &&
      // Decision 4: not while a Match or Accept is with dispatch.
      !ClaimLock.locked;
  void _onClaimLock() {
    if (mounted) setState(() {});
  }

  Future<void> _restoreSettings() async {
    if (_restoring || !mounted) return;
    _restoring = true;
    setState(() {
      _loading = true;
      _restoreFailed = false;
    });
    try {
      final data = await _settings.read(DriverCategoryChoice.section);
      if (!mounted) {
        return;
      }
      final saved = data['selected'];
      setState(() {
        _loading = false;
        if (saved is List &&
            saved.length <= _categories.length &&
            saved.every((v) => v is bool)) {
          // Saves from before a category existed keep it enabled by default.
          _selected = [
            ...saved.cast<bool>(),
            ...List<bool>.filled(_categories.length - saved.length, true),
          ];
        }
        _confirmed = List<bool>.of(_selected);
      });
      _publishChoice();
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _restoreFailed = true;
        });
      }
    } finally {
      _restoring = false;
    }
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, _flushSave);
  }

  /// One save at a time; a tap during a save is sent after it, with the
  /// newest choice. Same path the old Save button used.
  Future<void> _flushSave() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (_saving) {
      _saveAgain = true;
      return;
    }
    final wanted = List<bool>.of(_selected);
    if (listEquals(wanted, _confirmed)) return;
    _saving = true;
    var ok = false;
    try {
      await _settings.save(DriverCategoryChoice.section, {'selected': wanted});
      ok = true;
    } catch (_) {
      ok = false;
    }
    _saving = false;
    if (ok) _confirmed = wanted;
    if (_saveAgain || _saveTimer != null) {
      // A newer tap is waiting: its save decides the end state.
      _saveAgain = false;
      if (_saveTimer == null) unawaited(_flushSave());
      return;
    }
    if (ok || !mounted) return;
    setState(() => _selected = List<bool>.of(_confirmed));
    _publishChoice();
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        key: const ValueKey('ride-types-save-failed'),
        content: Text(
          tr.prefAutoSaveFailed,
          style: MoveraPageText.style(
            14,
            weight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        // Snack bars: as today in both modes.
        backgroundColor: MoveraPageColors.ink,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    ClaimLock.listenable.addListener(_onClaimLock);
    _selected = List<bool>.filled(_categories.length, true);
    _confirmed = List<bool>.of(_selected);
    _restoreSettings();
  }

  @override
  void dispose() {
    ClaimLock.listenable.removeListener(_onClaimLock);
    // Leaving right after a tap still sends that tap.
    if (_saveTimer != null) unawaited(_flushSave());
    super.dispose();
  }

  int get _selectedCount => _visible.where((index) => _selected[index]).length;

  /// Offers follow the choice (Q27).
  void _publishChoice() {
    DriverCategoryChoice.off.value = {
      for (final index in _allowed)
        if (!_selected[index]) _categories[index].title,
    };
  }

  void _toggle(int index) {
    if (!_canEdit) return;
    setState(() {
      _selected[index] = !_selected[index];
    });
    _publishChoice();
    _scheduleSave();
  }

  @override
  Widget build(BuildContext context) => MoveraPage(
    title: tr.prefChooseRideOptions,
    body: ListView(
      padding: EdgeInsets.only(
        bottom: 28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (_loading) const MoveraLoadingLine(),
        if (_restoreFailed)
          MoveraTextButton(
            label: tr.couldNotLoadSavedPreferencesRetry,
            onTap: _restoreSettings,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(9.8, 11.7, 9.8, 10.4),
          child: Column(
            children: [
              KeepWordsText(
                tr.prefSelectRideTypes,
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  13.7,
                  color: MoveraTokens.of(context).text,
                  weight: FontWeight.w600,
                  line: 18.2,
                  spacing: -.26,
                ),
              ),
              const SizedBox(height: 1.3),
              KeepWordsText(
                tr.prefMoveraSetsFromCar,
                textKey: const ValueKey<String>('preferences-categories-note'),
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  12.05,
                  color: MoveraTokens.of(context).label,
                  line: 16.3,
                  spacing: -.1,
                ),
              ),
            ],
          ),
        ),
        MoveraBand(children: [_buildCashLocked()]),
        Padding(
          padding: const EdgeInsets.fromLTRB(15.64, 11.7, 15.64, 5.9),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: [
              Semantics(
                header: true,
                child: KeepWordsText(
                  tr.prefRideTypes,
                  style: MoveraPageText.section.copyWith(
                    color: MoveraTokens.of(context).label,
                  ),
                ),
              ),
              KeepWordsText(
                tr.prefActiveOfTotal(_selectedCount, _visible.length),
                style: MoveraPageText.section.copyWith(
                  color: MoveraTokens.of(context).label,
                ),
              ),
            ],
          ),
        ),
        MoveraBand(
          separator: MoveraSeparator.text,
          children: [for (final index in _visible) _buildCategory(index)],
        ),
      ],
    ),
  );

  /// Contract 0.18.185 (job 0.18.180, owner "Remove accept cash and put
  /// in cathegories but allways on cannot change off", "Write nothing only
  /// keep it on cant turn it off"): pay in car is always on. A locked row
  /// with the existing title only; not a ride type, so not counted.
  Widget _buildCashLocked() => Semantics(
    key: const ValueKey<String>('preferences-cash-locked'),
    container: true,
    excludeSemantics: true,
    label: tr.cashRides,
    checked: true,
    enabled: false,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58.6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 6),
        child: Row(
          children: [
            const MoveraPageIcon(MoveraIcon.banknote),
            const SizedBox(width: 11.1),
            Expanded(
              child: KeepWordsText(
                tr.cashRides,
                style: MoveraPageText.row.copyWith(
                  color: MoveraTokens.of(context).text,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const MoveraPageIcon(MoveraIcon.lockKeyhole, size: 18.2),
            const SizedBox(width: 11.1),
            MoveraSwitch(label: tr.cashRides, value: true, onChanged: null),
          ],
        ),
      ),
    ),
  );

  Widget _buildCategory(int index) {
    final category = _categories[index];
    final selected = _selected[index];
    final change = _canEdit ? () => _toggle(index) : null;
    // The whole row changes it, as the card did; a screen reader has the
    // switch.
    return InkWell(
      excludeFromSemantics: true,
      onTap: change,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60.2),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15.64, vertical: 6),
          child: Row(
            children: [
              Expanded(
                // Greyed while a claim is with dispatch (Decision 4).
                child: Opacity(
                  opacity: ClaimLock.locked ? 0.45 : 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KeepWordsText(
                        categoryNameText(category.title),
                        style: MoveraPageText.row.copyWith(
                          color: MoveraTokens.of(context).text,
                        ),
                      ),
                      KeepWordsText(
                        category.subtitle,
                        style: MoveraPageText.style(
                          13.36,
                          color: MoveraTokens.of(context).textSecond,
                          line: 17.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              MoveraSwitch(
                key: ValueKey<String>(
                  selected ? 'ride-type-box-on' : 'ride-type-box-off',
                ),
                label: categoryNameText(category.title),
                value: selected,
                onChanged: change == null ? null : (_) => change(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DriverCategory {
  const _DriverCategory({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}
