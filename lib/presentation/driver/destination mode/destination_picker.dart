import 'dart:async';

import 'package:movera/core/destination/destination_search.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/presentation/driver/accept%20ride/ride_sheet_style.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_confirm.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_icons.dart';
import 'package:movera/presentation/driver/destination%20mode/destination_sheet.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/single_route_entry.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class DriverDestinationResult {
  const DriverDestinationResult({
    required this.position,
    required this.address,
    this.name,
    this.distanceMeters,
    this.durationSeconds,
  });

  final LatLng position;
  final String address;

  /// Place name shown on the confirm sheet ("Stockholm Central").
  final String? name;

  /// Road (or estimated) distance and time from the car when confirmed.
  final double? distanceMeters;
  final double? durationSeconds;
}

class DriverDestinationPicker extends StatefulWidget {
  const DriverDestinationPicker({
    super.key,
    this.origin,
    this.routeRepository,
    this.search,
  });

  /// The car. With it, a chosen place opens the confirm map (arc + one
  /// "Fastest route" option) and only "Confirm destination" returns it.
  final LatLng? origin;
  final RouteRepository? routeRepository;

  /// G3-D3: where addresses are searched. Default: the server's address
  /// search on a live build, the demo's sample places otherwise.
  final DestinationSearch? search;

  /// The one way the app opens it: a sheet over the page of [context].
  static Future<DriverDestinationResult?> open(
    BuildContext context, {
    LatLng? origin,
    RouteRepository? routeRepository,
    DestinationSearch? search,
  }) => pushSingle<DriverDestinationResult>(
    context,
    DestinationSheetRoute(
      context: context,
      builder: (_) => DriverDestinationPicker(
        origin: origin,
        routeRepository: routeRepository,
        search: search,
      ),
    ),
  );

  @override
  State<DriverDestinationPicker> createState() =>
      _DriverDestinationPickerState();
}

class _DriverDestinationPickerState extends State<DriverDestinationPicker> {
  /// How long typing pauses before the server is asked.
  static const Duration _debounce = Duration(milliseconds: 300);

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _selectionReturned = false;

  late final DestinationSearch _search =
      widget.search ??
      switch (LiveDriverServices.instance) {
        final live? => ApiDestinationSearch(api: live.api),
        null => const DemoDestinationSearch(),
      };

  /// G3-D3: the driver's last 5 destinations (on this phone).
  List<DestinationPlace> _recent = const [];
  List<DestinationPlace> _found = const [];
  bool _searching = false;
  bool _searchFailed = false;
  Timer? _typing;
  int _asked = 0;

  String get _query => _searchController.text.trim();

  /// Before typing: his recent destinations, then (demo only) the sample
  /// places. A live build has no fixed list (G3-D3).
  List<DestinationPlace> get _results {
    if (_query.isEmpty) {
      final search = _search;
      return [
        ..._recent,
        if (search is DemoDestinationSearch)
          for (final place in search.suggestions)
            if (!_recent.any((r) => r.address == place.address)) place,
      ];
    }
    return _found;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchFocus.requestFocus();
      }
    });
    unawaited(
      RecentDestinations.load().then((recent) {
        if (mounted) {
          setState(() => _recent = recent);
        }
      }),
    );
  }

  @override
  void dispose() {
    _typing?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    _typing?.cancel();
    final query = _query;
    setState(() {
      _searchFailed = false;
      if (query.isEmpty) {
        _found = const [];
        _searching = false;
      } else {
        _searching = true;
      }
    });
    if (query.isEmpty) {
      return;
    }
    if (_search is DemoDestinationSearch) {
      unawaited(_runSearch(query));
    } else {
      _typing = Timer(_debounce, () => unawaited(_runSearch(query)));
    }
  }

  Future<void> _runSearch(String query) async {
    final asked = ++_asked;
    final origin = widget.origin;
    List<DestinationPlace> found;
    var failed = false;
    try {
      found = await _search.search(
        query,
        near: origin == null
            ? null
            : GeoPoint(origin.latitude, origin.longitude),
      );
    } catch (_) {
      found = const [];
      failed = true;
    }
    if (!mounted || asked != _asked || query != _query) {
      return;
    }
    setState(() {
      _found = found;
      _searching = false;
      _searchFailed = failed;
    });
  }

  Future<void> _select(DestinationPlace choice) async {
    // A closing route remains mounted during its reverse animation. A second
    // tap must not return another result or pop the screen beneath the picker.
    if (_selectionReturned ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _selectionReturned = true;
    final place = await _search.resolve(choice);
    // Closed meanwhile: on its way down it is still mounted, and a pop here
    // would close the page behind.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final point = place?.position;
    if (place == null || point == null) {
      _selectionReturned = false;
      setState(() => _searchFailed = true);
      return;
    }
    final picked = DriverDestinationResult(
      position: LatLng(point.latitude, point.longitude),
      address: place.address,
      name: place.name,
    );
    final origin = widget.origin;
    if (origin == null) {
      unawaited(RecentDestinations.remember(place));
      Navigator.of(context).pop(picked);
      return;
    }
    Navigator.of(context)
        .push<DriverDestinationResult>(
          MaterialPageRoute(
            builder: (_) => DestinationConfirmScreen(
              origin: origin,
              destination: picked,
              routeRepository: widget.routeRepository,
            ),
          ),
        )
        .then((confirmed) {
          if (!mounted) {
            return;
          }
          if (confirmed == null) {
            _selectionReturned = false; // Back to the list: pick again.
            return;
          }
          unawaited(RecentDestinations.remember(place));
          Navigator.of(context).pop(confirmed);
        });
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return DestinationSheet(
      title: tr.destination,
      underTitle: tr.destChooseOneAddress,
      onBack: () => popOwned(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DestinationLook.side,
          15.7,
          DestinationLook.side,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(),
            if (_query.isEmpty) const _YourDirection(),
            _label(results.length),
            DecoratedBox(
              key: const ValueKey<String>('destination-card'),
              decoration: BoxDecoration(
                color: MoveraTokens.of(context).surfaceRaised,
                borderRadius: _DestinationRow.corners,
                boxShadow: DestinationLook.shadow,
              ),
              child: Material(
                type: MaterialType.transparency,
                clipBehavior: Clip.antiAlias,
                borderRadius: _DestinationRow.corners,
                child: _card(results),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field() => GestureDetector(
    onTap: _searchFocus.requestFocus,
    child: Container(
      key: const ValueKey<String>('destination-search-field'),
      constraints: const BoxConstraints(minHeight: 48.9),
      padding: const EdgeInsetsDirectional.only(start: DestinationLook.inside),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).surfaceRaised,
        borderRadius: BorderRadius.circular(24.5),
        boxShadow: DestinationLook.shadow,
      ),
      child: Row(
        children: [
          DestinationIcon.search.draw(18.4),
          const SizedBox(width: 10.5),
          Expanded(
            child: TextField(
              key: const ValueKey<String>('destination-search'),
              controller: _searchController,
              focusNode: _searchFocus,
              onChanged: (_) => _onQueryChanged(),
              textInputAction: TextInputAction.search,
              cursorColor: DestinationLook.cursor,
              cursorWidth: 1.75,
              style: DestinationLook.of(context).field,
              decoration: InputDecoration(
                isCollapsed: true,
                filled: false,
                hintText: tr.destAddAddress,
                hintStyle: DestinationLook.of(
                  context,
                ).field.copyWith(color: DestinationLook.of(context).hint),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (_searchController.text.isEmpty)
            const SizedBox(width: DestinationLook.inside)
          else
            IconButton(
              tooltip: tr.close,
              key: const ValueKey<String>('destination-search-clear'),
              onPressed: () {
                _searchController.clear();
                _onQueryChanged();
              },
              icon: DestinationIcon.clear.draw(
                14.9,
                color: DestinationLook.of(context).clear,
              ),
            ),
        ],
      ),
    ),
  );

  Widget _label(int count) => Padding(
    padding: const EdgeInsets.fromLTRB(
      DestinationLook.inside,
      19.2,
      DestinationLook.inside,
      8.7,
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: KeepWordsText(
              _query.isNotEmpty
                  ? tr.destResults
                  : _recent.isNotEmpty
                  ? tr.destRecentAddresses
                  : tr.destSuggestedAddresses,
              style: DestinationLook.of(context).address,
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (_query.isNotEmpty && !_searching)
          Text(
            tr.destResultsFound(count),
            style: DestinationLook.of(context).address,
          ),
      ],
    ),
  );

  Widget _card(List<DestinationPlace> results) {
    if (_searching && results.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(21.5),
        child: Center(
          child: SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: DestinationLook.of(context).ink,
            ),
          ),
        ),
      );
    }
    if (_searchFailed) {
      return _DestinationNote(
        icon: DestinationIcon.place,
        title: tr.destSearchUnavailable,
        body: tr.destSearchTryAgain,
      );
    }
    if (results.isEmpty) {
      return _query.isEmpty
          ? _DestinationNote(
              icon: DestinationIcon.search,
              title: tr.destSearchStart,
              body: tr.destSearchStartBody,
            )
          : _DestinationNote(
              icon: DestinationIcon.place,
              title: tr.destNoAddressFound,
              body: tr.destTryAnother,
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, place) in results.indexed)
          _DestinationRow(
            key: ValueKey<String>('destination-result-${place.id}'),
            place: place,
            last: i == results.length - 1,
            onTap: () => unawaited(_select(place)),
          ),
      ],
    );
  }
}

/// "Trips in your direction", with the on trip sheet's arrow.
class _YourDirection extends StatelessWidget {
  const _YourDirection();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      DestinationLook.inside,
      14.9,
      DestinationLook.inside,
      0,
    ),
    child: Row(
      children: [
        // The approved picture draws the arrow in a box with air around it.
        const SizedBox(width: 1.7),
        SizedBox(
          width: 28.1,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: RideSheet.picture(RideSheet.car, 12.8),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KeepWordsText(
                tr.destTripsInYourDirection,
                style: DestinationLook.of(context).lead,
              ),
              const SizedBox(height: 1.3),
              KeepWordsText(
                tr.destMoveraPrioritizes,
                style: DestinationLook.of(context).leadText,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The address without the place's name in front of it: "Arlanda Airport
/// (ARN)" / "Stockholm-Arlanda, Sverige". Null when nothing else is in it.
/// Only what is shown: the place keeps its whole address.
String? destinationAddressLine(DestinationPlace place) {
  final name = place.name.trim();
  final address = place.address.trim();
  if (!address.toLowerCase().startsWith(name.toLowerCase())) return address;
  final rest = address.substring(name.length).trimLeft();
  if (rest.isEmpty) return null;
  if (!rest.startsWith(',')) return address;
  final line = rest.substring(1).trim();
  return line.isEmpty ? null : line;
}

/// The icon's place in the card, and the words beside it.
class _CardLine extends StatelessWidget {
  const _CardLine({required this.icon, required this.words, this.line = false});

  final DestinationIcon icon;
  final List<Widget> words;

  /// The thin line under the words.
  final bool line;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox(width: DestinationLook.inside),
      SizedBox(width: 21, child: Center(child: icon.draw(18.8))),
      const SizedBox(width: 12.2),
      Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: line
              ? BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: DestinationLook.of(context).line,
                      width: .66,
                    ),
                  ),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: words,
          ),
        ),
      ),
    ],
  );
}

class _DestinationRow extends StatelessWidget {
  const _DestinationRow({
    super.key,
    required this.place,
    required this.last,
    required this.onTap,
  });

  static const corners = BorderRadius.all(Radius.circular(17.5));

  final DestinationPlace place;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lines = isLargeText(context) ? 2 : 1;
    final address = destinationAddressLine(place);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: _CardLine(
                icon: place.recent
                    ? DestinationIcon.recent
                    : DestinationIcon.place,
                line: !last,
                words: [
                  Text(
                    place.name,
                    maxLines: lines,
                    overflow: TextOverflow.ellipsis,
                    style: DestinationLook.of(context).name,
                  ),
                  if (address != null) ...[
                    const SizedBox(height: 3.5),
                    Text(
                      address,
                      maxLines: lines,
                      overflow: TextOverflow.ellipsis,
                      style: DestinationLook.of(context).address,
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 7, end: 14.9),
              child: DestinationIcon.chevron.draw(
                13.1,
                color: DestinationLook.of(context).chevron,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nothing to choose: why, in the card.
class _DestinationNote extends StatelessWidget {
  const _DestinationNote({
    required this.icon,
    required this.title,
    required this.body,
  });

  final DestinationIcon icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: DestinationLook.inside),
    child: _CardLine(
      icon: icon,
      words: [
        KeepWordsText(title, style: DestinationLook.of(context).name),
        const SizedBox(height: 3.5),
        KeepWordsText(body, style: DestinationLook.of(context).leadText),
      ],
    ),
  );
}
