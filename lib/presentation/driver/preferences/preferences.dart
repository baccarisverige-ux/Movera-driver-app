import 'package:movera/core/contracts/category_name_text.dart';
import 'package:movera/core/l10n/driver_l10n.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:movera/widgets/owned_route_exit.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/core/dispatch/claim_lock.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/vehicle/ride_categories.dart';
import 'package:movera/widgets/large_text.dart';

class Preferences extends StatefulWidget {
  const Preferences({super.key, this.repository});
  final SettingsRepository? repository;

  @override
  State<Preferences> createState() => _PreferencesState();
}

class _PreferencesState extends State<Preferences> {
  // Measured from the approved ride options design.
  static const Color _ink = Color(0xFF111614);
  static const Color _heading = Color(0xFF0F221C);
  static const Color _text = Color(0xFF1F2523);
  static const Color _border = Color(0xFF2A302E);
  // Owner 2026-11-25 (v2): white box, black frame, black check when active;
  // white empty box with the same black frame when off. No green.
  static const Color _boxInk = Color(0xFF12201C);
  // Taps close together go up as one save (the last state wins).
  static const Duration _saveDelay = Duration(milliseconds: 300);
  static const double _boxSize = 20;
  static const double _boxInset = 8;

  // Stored order: the saved `selected` list is indexed by this list, so new
  // categories are only ever appended. It matches DriverCategoryAccess.all,
  // which restores the choice at app start. [_displayOrder] controls the
  // grid.
  final List<_DriverCategory> _categories = [
    _DriverCategory(
      title: 'Movera',
      subtitle: tr.prefStandardEveryday,
      icon: AppAssets.rideMovera,
    ),
    _DriverCategory(
      title: 'Comfort',
      subtitle: tr.prefExtraComfort,
      icon: AppAssets.rideComfort,
    ),
    _DriverCategory(
      title: 'Premium',
      subtitle: tr.prefLuxuryPremium,
      icon: AppAssets.ridePremium,
    ),
    _DriverCategory(
      title: 'Priority',
      subtitle: tr.prefFasterPickup,
      icon: AppAssets.ridePriority,
    ),
    _DriverCategory(
      title: 'Movera XL',
      subtitle: tr.prefSixSeat,
      icon: AppAssets.rideXl,
    ),
    _DriverCategory(
      title: 'Electric',
      subtitle: tr.prefLowEmissions,
      icon: AppAssets.rideElectric,
    ),
    _DriverCategory(
      title: 'Movera Pet',
      subtitle: tr.prefPetFriendly,
      icon: AppAssets.ridePet,
    ),
    _DriverCategory(
      title: 'Booster Seat',
      subtitle: tr.prefChildSeat,
      icon: AppAssets.rideBooster,
    ),
  ];

  static const List<int> _displayOrder = [4, 5, 6, 0, 1, 2, 3, 7];

  /// Only the categories admin allows from the car (Q27), in grid order.
  List<int> get _visible => [
    for (final index in _displayOrder)
      if (DriverCategoryAccess.current.allows(_categories[index].title)) index,
  ];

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
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: _ink,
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
      for (final index in _visible)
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
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    final side = MediaQuery.sizeOf(context).width >= 360 ? 32.0 : 18.0;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: largeText
            ? ListView(
                padding: EdgeInsets.symmetric(horizontal: side),
                children: [
                  _buildHeader(context),
                  _buildCashLocked(),
                  const SizedBox(height: 16),
                  for (final index in _visible)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _buildCategory(index),
                    ),
                  const SizedBox(height: 12),
                ],
              )
            : Column(
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: side),
                    child: _buildHeader(context),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // Shrink the cards so all rows fit on screen,
                        // under the locked cash row (0.18.185); on a short
                        // screen the row scrolls with the grid.
                        final visible = _visible;
                        final rows = (visible.length / 2).ceil().clamp(1, 4);
                        final cashRow = _cashRowHeight(context) + 12;
                        // Too short for the row and one card: a plain list.
                        if (constraints.maxHeight - cashRow < 100 + 8) {
                          return ListView(
                            padding: EdgeInsets.fromLTRB(side, 0, side, 12),
                            children: [
                              _buildCashLocked(),
                              const SizedBox(height: 12),
                              for (final index in visible)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: _buildCategory(index),
                                ),
                            ],
                          );
                        }
                        final extent =
                            ((constraints.maxHeight -
                                        8 -
                                        cashRow -
                                        (rows - 1) * 12) /
                                    rows)
                                .clamp(100.0, 137.0);
                        return CustomScrollView(
                          slivers: [
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(side, 0, side, 12),
                              sliver: SliverToBoxAdapter(
                                child: _buildCashLocked(),
                              ),
                            ),
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(side, 0, side, 8),
                              sliver: SliverGrid.builder(
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 12,
                                      crossAxisSpacing: 14,
                                      mainAxisExtent: extent,
                                    ),
                                itemCount: visible.length,
                                itemBuilder: (context, i) =>
                                    _buildCategory(visible[i], extent: extent),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_loading) const LinearProgressIndicator(),
        if (_restoreFailed)
          TextButton(
            onPressed: _restoreSettings,
            child: Text(tr.couldNotLoadSavedPreferencesRetry),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Transform.translate(
                // Line the arrow up with the heading's left edge.
                offset: const Offset(-10, 0),
                child: IconButton(
                  tooltip: tr.back,
                  onPressed: () => maybePopOwned(context),
                  icon: const Icon(Icons.arrow_back_rounded, size: 24),
                  color: _heading,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr.prefActiveOfTotal(_selectedCount, _visible.length),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: _text,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        KeepWordsText(
          tr.prefChooseRideOptions,
          style: TextStyle(
            color: _heading,
            fontSize: 26,
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr.prefSelectRideTypes,
          style: TextStyle(
            color: _text,
            fontSize: 14,
            height: 1.3,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          tr.prefMoveraSetsFromCar,
          key: ValueKey<String>('preferences-categories-note'),
          style: TextStyle(
            color: Color(0xFF6F7673),
            fontSize: 12.5,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  /// Contract 0.18.185 (job 0.18.180, owner "Remove accept cash and put
  /// in cathegories but allways on cannot change off", "Write nothing only
  /// keep it on cant turn it off"): pay in car is always on. A locked row
  /// with the existing title only; not a ride type, so not counted.
  double _cashRowHeight(BuildContext context) => math.max(
    52.0,
    MediaQuery.textScalerOf(context).scale(17) * 1.25 + 16 + 2.2,
  );

  Widget _buildCashLocked() {
    final radius = BorderRadius.circular(11);
    return Semantics(
      key: const ValueKey<String>('preferences-cash-locked'),
      container: true,
      excludeSemantics: true,
      label: tr.cashRides,
      checked: true,
      enabled: false,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          border: Border.all(color: _border, width: 1.1),
        ),
        child: Row(
          children: [
            SvgPicture.asset(
              AppAssets.solarWadOfMoney,
              width: 26,
              height: 26,
              colorFilter: const ColorFilter.mode(_ink, BlendMode.srcIn),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KeepWordsText(
                tr.cashRides,
                style: const TextStyle(
                  color: _heading,
                  fontSize: 17,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            const Icon(Icons.lock_rounded, size: 18, color: _boxInk),
            const SizedBox(width: 10),
            // Same look as a ticked ride-type box, never animated.
            Container(
              width: _boxSize,
              height: _boxSize,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: _boxInk, width: 1.8),
              ),
              child: const Icon(Icons.check_rounded, size: 15, color: _boxInk),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategory(int index, {double extent = 137}) {
    // Small screens get slightly smaller text so the icon keeps its room.
    final compact = extent < 120;
    // The two text lines grow with the text size; the icon gives up the
    // room so the description is never cut off (UI-09).
    final scaler = MediaQuery.textScalerOf(context);
    final textBlock =
        (scaler.scale(compact ? 15 : 17) + scaler.scale(compact ? 11 : 12)) *
        1.25;
    final reserved = math.max(compact ? 58.0 : 69.0, textBlock + 25.5);
    final iconHeight = (extent - reserved).clamp(24.0, 68.0);
    final category = _categories[index];
    final selected = _selected[index];
    final radius = BorderRadius.circular(11);

    return Semantics(
      button: true,
      enabled: _canEdit,
      selected: selected,
      checked: selected,
      // Greyed while a claim is with dispatch (Decision 4).
      child: Opacity(
        opacity: ClaimLock.locked ? 0.45 : 1,
        child: Material(
          color: Colors.white,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _canEdit ? () => _toggle(index) : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: _border, width: 1.1),
              ),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, box) {
                      // Owner 2026-11-25: icon at its original size; the
                      // box sits in the card's empty top-right corner.
                      return SizedBox(
                        width: box.maxWidth,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SvgPicture.asset(
                              category.icon,
                              width: iconHeight * 124 / 68,
                              height: iconHeight,
                              colorFilter: ColorFilter.mode(
                                _ink,
                                BlendMode.srcIn,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: KeepWordsText(
                                categoryNameText(category.title),
                                maxLines: oneLineBelowLarge(context),
                                overflow: dotsBelowLarge(context),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _heading,
                                  fontSize: compact ? 15 : 17,
                                  height: 1.25,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Text(
                                category.subtitle,
                                maxLines: oneLineBelowLarge(context),
                                overflow: dotsBelowLarge(context),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _text,
                                  fontSize: compact ? 11 : 12,
                                  height: 1.25,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                        ),
                      );
                    },
                  ),
                  // The container above has 6 px vertical padding, so the
                  // box sits _boxInset from the card's top edge.
                  Positioned(
                    top: _boxInset - 6,
                    right: _boxInset,
                    child: ExcludeSemantics(child: _RideTypeBox(on: selected)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The small active box on a ride-type card (owner 2026-11-25).
class _RideTypeBox extends StatelessWidget {
  const _RideTypeBox({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      key: ValueKey<String>(on ? 'ride-type-box-on' : 'ride-type-box-off'),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      width: _PreferencesState._boxSize,
      height: _PreferencesState._boxSize,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: _PreferencesState._boxInk, width: 1.8),
      ),
      child: AnimatedScale(
        scale: on ? 1 : 0.4,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: const Duration(milliseconds: 160),
          child: const Icon(
            Icons.check_rounded,
            size: 15,
            color: _PreferencesState._boxInk,
          ),
        ),
      ),
    );
  }
}

class _DriverCategory {
  const _DriverCategory({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final String icon;
}
