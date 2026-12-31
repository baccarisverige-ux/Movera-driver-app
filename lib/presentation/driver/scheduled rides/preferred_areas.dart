import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/destination/destination_search.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/live/live_reservations.dart';
import 'package:movera/core/scheduled/preferred_areas.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/presentation/driver/scheduled%20rides/ride_look.dart';

/// Contract v0.18.172 (`contract.json#preferredAreas`, owner 2026-11-27
/// and 2026-11-28 "Yes, both ways"; mockup v4 row B): the driver picks the
/// areas whose booked rides he wants first. One search field takes an area
/// name or a full address. Areas come from `GET /driver/areas/search`; an
/// address goes through the existing address service ([DestinationSearch],
/// `POST /locations/autocomplete`, `/locations/geocode` only when a
/// suggestion has no position), then `GET /driver/areas/at`, and only the
/// AREA is added. The address text and the point are dropped at once: never
/// kept on the phone, never sent in `PUT /driver/preferred-areas`.
/// The picker only changes the ORDER of booked rides, never who sees one.
class PreferredAreasScreen extends StatefulWidget {
  const PreferredAreasScreen({
    super.key,
    required this.api,
    required this.addresses,
    this.near,
    this.initial,
  });

  final PreferredAreasApi api;

  /// The existing address service (reused, read only).
  final DestinationSearch addresses;

  /// The phone's position, to rank address suggestions nearby.
  final GeoPoint? near;

  /// His saved areas when already known; else read from the server.
  final List<PreferredArea>? initial;

  /// Address search starts at this many characters
  /// (`contract.json#preferredAreas.addressMinChars`).
  static const int addressMinChars = 3;

  /// One search per pause in typing (`addressDebounceMs`): typing "Klock"
  /// fast is one address call, not five.
  static const Duration debounce = Duration(milliseconds: 250);

  /// Address rows shown (the service answers up to 8).
  static const int addressRows = 5;

  @override
  State<PreferredAreasScreen> createState() => _PreferredAreasScreenState();
}

class _PreferredAreasScreenState extends State<PreferredAreasScreen> {
  final TextEditingController _query = TextEditingController();
  final FocusNode _focus = FocusNode();
  Timer? _timer;
  int _searchSeq = 0;

  /// What the server has saved, and what is ticked now.
  List<PreferredArea> _saved = const [];
  final List<PreferredArea> _chosen = [];

  /// Areas of his zone (empty search), and the current search answers.
  List<PreferredArea> _zoneAreas = const [];
  List<PreferredArea> _areas = const [];
  List<DestinationPlace> _addresses = const [];
  bool _loading = true;
  bool _saving = false;
  bool _showEmptyState = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    List<PreferredArea> saved = widget.initial ?? const [];
    List<PreferredArea> zone = const [];
    try {
      if (widget.initial == null) saved = await widget.api.loadPreferredAreas();
      zone = await widget.api.searchAreas('');
    } catch (_) {
      if (mounted) _toast(tr.islandNoConnection);
    }
    if (!mounted) return;
    setState(() {
      _saved = saved;
      _chosen
        ..clear()
        ..addAll(saved);
      _zoneAreas = zone;
      _loading = false;
      _showEmptyState = saved.isEmpty;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _changed {
    if (_chosen.length != _saved.length) return true;
    for (var i = 0; i < _chosen.length; i++) {
      if (_chosen[i].areaId != _saved[i].areaId) return true;
    }
    return false;
  }

  void _onQuery(String text) {
    _timer?.cancel();
    setState(() => _showEmptyState = false);
    _timer = Timer(PreferredAreasScreen.debounce, () => _search(text));
  }

  Future<void> _search(String text) async {
    final seq = ++_searchSeq;
    final q = text.trim();
    if (q.isEmpty) {
      setState(() {
        _areas = const [];
        _addresses = const [];
      });
      return;
    }
    List<PreferredArea> areas = const [];
    List<DestinationPlace> addresses = const [];
    var failed = false;
    await Future.wait([
      widget.api.searchAreas(q).then((found) => areas = found).catchError((
        Object _,
      ) {
        failed = true;
        return const <PreferredArea>[];
      }),
      if (q.length >= PreferredAreasScreen.addressMinChars)
        widget.addresses
            .search(q, near: widget.near)
            .then((found) => addresses = found)
            .catchError((Object _) => const <DestinationPlace>[]),
    ]);
    if (!mounted || seq != _searchSeq) return;
    if (failed && addresses.isEmpty) _toast(tr.islandNoConnection);
    setState(() {
      _areas = areas;
      _addresses = addresses.take(PreferredAreasScreen.addressRows).toList();
    });
  }

  void _toggle(PreferredArea area) {
    setState(() {
      if (_chosen.contains(area)) {
        _chosen.remove(area);
      } else {
        _chosen.add(area);
      }
    });
  }

  /// An address: its point, then the smallest area holding it. Only the
  /// area is kept; [place] and its point are dropped when this returns.
  Future<void> _pickAddress(DestinationPlace place) async {
    final label = place.name;
    DestinationPlace? located;
    try {
      located = await widget.addresses.resolve(place);
    } catch (_) {
      located = null;
    }
    final point = located?.position;
    if (!mounted) return;
    if (point == null) {
      _toast(tr.schedPreferredAreasAddressNotFound);
      return;
    }
    PreferredArea? area;
    try {
      area = await widget.api.areaAt(point.latitude, point.longitude);
    } on ApiError catch (error) {
      if (mounted) {
        _toast(
          error.code == ApiError.network || error.code == ApiError.timeout
              ? tr.islandNoConnection
              : tr.schedPreferredAreasAddressNotFound,
        );
      }
      return;
    } catch (_) {
      if (mounted) _toast(tr.islandNoConnection);
      return;
    }
    if (!mounted) return;
    if (area == null) {
      _toast(tr.schedPreferredAreasNoAreaForAddress);
      return;
    }
    if (_chosen.contains(area)) {
      _toast(tr.schedPreferredAreasAlreadyChosen(area.name));
    } else {
      setState(() => _chosen.add(area!));
      _toast(tr.schedPreferredAreasAddressAdded(label, area.nameWithParent));
    }
    _timer?.cancel();
    _query.clear();
    setState(() {
      _areas = const [];
      _addresses = const [];
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final answer = await widget.api.setPreferredAreas([
      for (final a in _chosen) a.areaId,
    ]);
    if (!mounted) return;
    setState(() => _saving = false);
    final saved = answer.saved;
    if (saved != null) {
      PreferredAreasStore.saved.value = saved;
      _toast(tr.schedPreferredAreasSaved);
      Navigator.of(context).maybePop(saved);
      return;
    }
    final refusal = answer.refusal!;
    switch (refusal.kind) {
      case PreferredAreasRefusalKind.network:
        _toast(tr.islandNoConnection);
      case PreferredAreasRefusalKind.tooMany:
        _toast(
          tr.schedPreferredAreasTooMany(refusal.max ?? _chosen.length - 1),
        );
      case PreferredAreasRefusalKind.gone:
        // An area the server no longer offers (switched off by Movera): it
        // leaves the selection with a note; Spara stays so he can save the
        // rest. Never blocked.
        final gone = [
          for (final a in _chosen)
            if (refusal.goneIds.contains(a.areaId)) a,
        ];
        if (gone.isEmpty) {
          _toast(tr.schedPreferredAreasSaveFailed);
          return;
        }
        setState(() {
          _chosen.removeWhere(gone.contains);
          _zoneAreas = [
            for (final a in _zoneAreas)
              if (!gone.contains(a)) a,
          ];
        });
        _toast(
          tr.schedPreferredAreasRemovedGone(gone.map((a) => a.name).join(', ')),
        );
      case PreferredAreasRefusalKind.other:
        _toast(tr.schedPreferredAreasSaveFailed);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  /// Empty search: his ticked areas first, then his zone's areas A-Z.
  List<PreferredArea> get _suggestions => [
    ..._chosen,
    for (final a in _zoneAreas)
      if (!_chosen.contains(a)) a,
  ];

  @override
  Widget build(BuildContext context) {
    final large = isLargeText(context);
    final clear = MoveraButton.white(
      key: const ValueKey('preferred-areas-clear'),
      label: tr.schedPreferredAreasClear,
      onTap: _chosen.isEmpty ? null : () => setState(_chosen.clear),
    );
    final save = MoveraButton(
      key: const ValueKey('preferred-areas-save'),
      label: tr.schedPreferredAreasSave(_chosen.length),
      onTap: _saving ? null : _save,
    );
    return MoveraPage(
      title: tr.schedPreferredAreasTitle,
      body: _loading
          ? const Align(
              alignment: Alignment.topCenter,
              child: MoveraLoadingLine(),
            )
          : _showEmptyState
          ? _empty()
          // The buttons stand under a short list (wall3 no. 15) and stay in
          // sight under a long one. At large text only Save stays.
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: _list(_query.text.trim().isNotEmpty, [
                    if (large) MoveraButtons([clear]),
                  ]),
                ),
                if (_changed || !large)
                  Padding(
                    padding: EdgeInsets.only(
                      top: 6,
                      bottom: 10 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: MoveraButtons([
                      if (_changed) save,
                      if (!large) clear,
                    ]),
                  ),
              ],
            ),
    );
  }

  Widget _empty() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 80),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const MoveraPageIcon(MoveraIcon.mapPoint, size: 34),
          const SizedBox(height: 14),
          KeepWordsText(
            tr.schedPreferredAreasEmptyTitle,
            textAlign: TextAlign.center,
            style: MoveraPageText.heading.copyWith(
              color: MoveraTokens.of(context).text,
            ),
          ),
          const SizedBox(height: 6),
          KeepWordsText(
            tr.schedPreferredAreasEmptyBody,
            textAlign: TextAlign.center,
            style: MoveraPageText.notice.copyWith(
              color: MoveraTokens.of(context).notice,
            ),
          ),
          const SizedBox(height: 20),
          MoveraButton(
            key: const ValueKey('preferred-areas-choose'),
            label: tr.schedPreferredAreasChoose,
            onTap: () {
              setState(() => _showEmptyState = false);
              _focus.requestFocus();
            },
          ),
        ],
      ),
    ),
  );

  Widget _list(bool searching, List<Widget> end) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.only(bottom: 6),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    children: [
      const SizedBox(height: 18.2),
      MoveraNotice(tr.schedPreferredAreasSubtitle),
      const SizedBox(height: 7.2),
      MoveraInset(child: _searchField()),
      if (!searching)
        ..._part(tr.schedPreferredAreasAreasHeader, [
          for (final area in _suggestions) _areaRow(area, _suggestions),
        ])
      else ...[
        ..._part(tr.schedPreferredAreasAreasHeader, [
          for (final area in _areas) _areaRow(area, null),
        ]),
        ..._part(
          tr.schedPreferredAreasAddressesHeader,
          _addresses.map(_addressRow).toList(),
        ),
        if (_areas.isEmpty && _addresses.isEmpty) ...[
          const SizedBox(height: 18),
          MoveraNotice(tr.schedPreferredAreasNoMatch),
        ],
      ],
      const SizedBox(height: 11),
      MoveraNotice(tr.schedPreferredAreasAddressPrivacy),
      const SizedBox(height: 4),
      ...end,
    ],
  );

  /// A header and its band; nothing when it has no rows.
  List<Widget> _part(String title, List<Widget> rows) => [
    if (rows.isNotEmpty) ...[
      const SizedBox(height: 14.3),
      MoveraSection(title),
      const SizedBox(height: 6.5),
      MoveraBand(separator: MoveraSeparator.text, children: rows),
    ],
  ];

  Widget _searchField() {
    OutlineInputBorder line(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: color, width: .98),
    );
    return TextField(
      key: const ValueKey('preferred-areas-search'),
      controller: _query,
      focusNode: _focus,
      onChanged: _onQuery,
      cursorColor: MoveraTokens.of(context).brand,
      style: MoveraPageText.style(15, color: MoveraTokens.of(context).text),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: MoveraTokens.of(context).surfaceRaised,
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        hintText: tr.schedPreferredAreasSearchHint,
        hintStyle: MoveraPageText.style(
          15,
          color: MoveraTokens.of(context).textSecond,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 15.3, right: 9.5),
          child: SvgPicture.asset(
            'assets/icons/search_thin.svg',
            width: 18,
            height: 18,
            colorFilter: ColorFilter.mode(
              MoveraTokens.of(context).textSecond,
              BlendMode.srcIn,
            ),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minHeight: 44),
        enabledBorder: line(MoveraTokens.of(context).whiteButtonLine),
        focusedBorder: line(MoveraTokens.of(context).brand),
      ),
    );
  }

  /// In the list of his zone the kind and the town stand under a name only
  /// when another row has the same name; among search answers ([among]
  /// null) always.
  Widget _areaRow(PreferredArea area, List<PreferredArea>? among) {
    final kind = area.parentName == null || area.kind == 'kommun'
        ? area.kindLabel
        : '${area.kindLabel} · ${area.parentName}';
    final alone =
        among != null && among.where((a) => a.name == area.name).length < 2;
    return MoveraCheckRow(
      key: ValueKey('preferred-area-${area.areaId}'),
      title: area.name,
      subtitle: alone ? null : kind,
      selected: _chosen.contains(area),
      onTap: () => _toggle(area),
    );
  }

  Widget _addressRow(DestinationPlace place) => MoveraRow(
    key: ValueKey('preferred-address-${place.id}'),
    icon: MoveraIcon.mapPoint,
    title: place.name,
    subtitle: place.address.isNotEmpty && place.address != place.name
        ? place.address
        : null,
    trailing: MoveraPageIcon(
      MoveraIcon.addCircle,
      size: 22,
      color: MoveraTokens.of(context).brand,
    ),
    onTap: () => _pickAddress(place),
  );
}

/// The house on Booked rides (wsch3) with the black count badge ("2" =
/// two areas set). Opens [PreferredAreasScreen].
class PreferredAreasButton extends StatelessWidget {
  const PreferredAreasButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<List<PreferredArea>>(
        valueListenable: PreferredAreasStore.saved,
        builder: (context, saved, _) => Semantics(
          button: true,
          label: tr.schedPreferredAreasTitle,
          child: InkWell(
            key: const ValueKey('preferred-areas-house'),
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox(
              width: 52,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 39.1,
                    height: 39.1,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: MoveraTokens.of(context).surface,
                      shape: BoxShape.circle,
                    ),
                    child: const HouseIcon(size: 22.2),
                  ),
                  if (saved.isNotEmpty)
                    PositionedDirectional(
                      end: 1,
                      top: 1,
                      child: Container(
                        key: const ValueKey('preferred-areas-count'),
                        constraints: const BoxConstraints(
                          minWidth: 17,
                          minHeight: 17,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: MoveraTokens.of(context).text,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          '${saved.length}',
                          textScaler: MediaQuery.textScalerOf(
                            context,
                          ).clamp(maxScaleFactor: 1.3),
                          style: MoveraPageText.style(
                            11,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// v0.18.172: opens the picker from Booked rides (live builds only), then
/// [then] reads the list again: its order is the server's.
Future<void> openPreferredAreas(
  BuildContext context, {
  required Future<void> Function(LiveReservations live) then,
}) async {
  final services = LiveDriverServices.instance;
  if (services == null) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PreferredAreasScreen(
        api: services.reservations,
        addresses: ApiDestinationSearch(api: services.api),
        near: services.reporter.lastKnownPoint,
      ),
    ),
  );
  await then(services.reservations);
}
