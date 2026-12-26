// A film of the real Google map for the owner: today's map and the test map.
// Never part of the app; only .github/workflows/map-film.yml builds it.
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

const _today = String.fromEnvironment('MAP_TODAY');
const _test = String.fromEnvironment('MAP_TEST');
const _at = LatLng(59.3438, 18.0562);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: _Film()));
}

class _Film extends StatefulWidget {
  const _Film();
  @override
  State<_Film> createState() => _FilmState();
}

class _FilmState extends State<_Film> {
  // Map number and the 3D houses switch of each part.
  static const _parts = [(_today, false), (_test, false), (_test, true)];
  int _part = 0;
  // Black strip while the map loads, blue while the film part runs.
  bool _rolling = false;

  Future<void> _play(GoogleMapController c) async {
    Future<void> go(double z, int ms, {double dx = 0}) => c.animateCamera(
          CameraUpdate.newCameraPosition(CameraPosition(
              target: LatLng(_at.latitude, _at.longitude + dx), zoom: z)),
          duration: Duration(milliseconds: ms),
        );
    Future<void> wait(int ms) => Future.delayed(Duration(milliseconds: ms));
    for (final z in [15.0, 16.0, 17.0, 18.0, 19.0, 20.5]) {
      await go(z, 300);
      await wait(5000);
    }
    await go(15, 300);
    await wait(3000);
    if (!mounted) return;
    setState(() => _rolling = true);
    await wait(1500);
    await go(17.3, 2000);
    await wait(3000);
    await go(17.3, 1200, dx: .0008);
    await wait(1500);
    await go(17.3, 1200, dx: -.0008);
    await wait(1700);
    await go(19, 1500);
    await wait(3000);
    await go(19, 1200, dx: .0003);
    await wait(1500);
    await go(20.5, 1500);
    await wait(3500);
    if (!mounted) return;
    setState(() {
      _rolling = false;
      if (_part < _parts.length - 1) _part++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final (id, houses) = _parts[_part];
    return Stack(children: [
      GoogleMap(
        key: ValueKey(_part),
        initialCameraPosition: const CameraPosition(target: _at, zoom: 15),
        cloudMapId: id,
        buildingsEnabled: houses,
        tiltGesturesEnabled: false,
        myLocationButtonEnabled: false,
        onMapCreated: _play,
      ),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: 6,
        child: ColoredBox(
            color: _rolling ? const Color(0xFF0000FF) : const Color(0xFF000000)),
      ),
    ]);
  }
}
