import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:movera/widgets/route_mark_pins.dart';

/// Job 16 (owner 2026-12-22, pictures job-16-pin-wave; the same drawing as
/// the rider app's `SearchingRiderMarker`): the rider on the map, round and
/// flat, 38 pt with its white ring: a white person on blue while the rider
/// shares the location, on grey while not. The ring blinks very lightly and
/// a small, very light wave goes out to 56 pt under it.
abstract final class RiderPinArt {
  static const Color sharedBlue = Color(0xFF2F4FE0);
  static const Color notSharedGrey = Color(0xFFC3C7CE);

  /// The wave around the grey pin: a darker grey, so it is seen on the map.
  static const Color _greyWave = Color(0xFF8C939E);

  static const double pin = 38;
  static const double _disc = 34.4;
  static const double waveMax = 56;

  /// The side of both pictures; the same at every zoom.
  static const double side = 64;
  static const Offset _centre = Offset(side / 2, side / 2);

  /// The ring blinks in 1.8 s; a wave lasts 2.4 s and a new one starts every
  /// 1.2 s, so 12 pictures are the whole wave.
  static const Duration tick = Duration(milliseconds: 100);
  static const int waveSteps = 12;

  /// Heat: every new picture goes to the phone's map as a PNG. The ring
  /// (2 pt) needs a new one only every [ringHold] steps, and the soft wave
  /// is drawn at half the sharpness: about a quarter of the bytes.
  static const int ringSteps = 6;
  static const int ringHold = 3;
  static const double _pinRatio = 3;
  static const double _waveRatio = 1.5;

  static final Map<bool, RiderPinPictures> _drawn = {};
  static final Map<bool, Future<void>> _drawing = {};

  /// The finished pictures of the blue ([shared]) or grey pin, else null.
  static RiderPinPictures? of({required bool shared}) => _drawn[shared];

  /// Paints them once; a second call while it runs waits for the same work.
  static Future<void> draw({required bool shared}) => _drawing[shared] ??=
      _draw(shared).whenComplete(() => _drawing.remove(shared));

  static Future<void> _draw(bool shared) async {
    if (_drawn.containsKey(shared)) return;
    // The ring's way back up is the way down again: half of them drawn.
    final half = await Future.wait([
      for (var i = 0; i <= ringSteps ~/ 2; i++)
        _picture(_pinRatio, (c) => _paintPin(c, shared, _ringAt(i))),
    ]);
    final waves = await Future.wait([
      for (var i = 0; i < waveSteps; i++)
        _picture(_waveRatio, (c) => _paintWave(c, shared, i / waveSteps / 2)),
    ]);
    if (half.contains(null) || waves.contains(null)) return;
    _drawn[shared] ??= RiderPinPictures._([
      for (var i = 0; i < ringSteps; i++)
        half[i <= ringSteps ~/ 2 ? i : ringSteps - i]!,
    ], waves.nonNulls.toList());
  }

  /// How strong the ring is: from 1 down to 0.72 and back.
  static double _ringAt(int step) =>
      0.86 + 0.14 * math.cos(2 * math.pi * step / ringSteps);

  static void _paintPin(Canvas canvas, bool shared, double ring) {
    final white = Paint()..color = Colors.white;
    canvas
      ..drawCircle(
        _centre.translate(0, 1),
        20,
        Paint()
          ..color = const Color(0x461E283C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.7),
      )
      ..drawCircle(
        _centre,
        pin / 2,
        Paint()..color = Colors.white.withValues(alpha: ring),
      )
      ..drawCircle(
        _centre,
        _disc / 2,
        Paint()..color = shared ? sharedBlue : notSharedGrey,
      )
      ..drawCircle(_centre.translate(0, -4), 3.7, white)
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            _centre.dx - 6.8,
            _centre.dy + 1,
            _centre.dx + 6.8,
            _centre.dy + 7.5,
          ),
          topLeft: const Radius.circular(6.5),
          topRight: const Radius.circular(6.5),
        ),
        white,
      );
  }

  /// Two rings, half a wave apart, each getting wider and fainter.
  static void _paintWave(Canvas canvas, bool shared, double at) {
    final color = shared ? sharedBlue : _greyWave;
    for (final t in [at, at + 0.5]) {
      final left = 1 - t;
      canvas.drawCircle(
        _centre,
        18 + (waveMax / 2 - 18) * (1 - math.pow(left, 1.6)),
        Paint()..color = color.withValues(alpha: 0.37 * math.pow(left, 1.3)),
      );
    }
  }

  static Future<BitmapDescriptor?> _picture(
    double ratio,
    void Function(Canvas canvas) paint,
  ) async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder)..scale(ratio));
    final pixels = (side * ratio).round();
    final image = await recorder.endRecording().toImage(pixels, pixels);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) return null;
    return RouteMarkPins.bitmapOf(
      data.buffer.asUint8List(),
      const Size.square(side),
      ratio: ratio,
    );
  }
}

class RiderPinPictures {
  const RiderPinPictures._(this.pins, this.waves);
  final List<BitmapDescriptor> pins;
  final List<BitmapDescriptor> waves;
}

/// The rider's pin and its wave as map markers of their own
/// (`CustomGoogleMap.liveMarkers`): a step of the wave sends these two
/// markers only; the map, its lines and other pins are not touched.
class RiderPinMarkers extends ValueNotifier<Set<Marker>> {
  RiderPinMarkers({required this.onDrawn}) : super(const {});

  /// The pictures of a colour are ready (they are painted once).
  final VoidCallback onDrawn;

  Timer? _timer;
  int _step = 0;
  bool _disposed = false;

  /// Where it is drawn now, and the glide to a new place.
  LatLng? _at;
  LatLng? _from;
  LatLng? _to;
  int _glide = 0;

  /// A new place is reached in 2 s, a little at each step of the wave.
  static const int _glideSteps = 20;
  bool _shared = false;
  InfoWindow _info = InfoWindow.noText;

  /// Whether the pin is on the map (false while its pictures are painted).
  bool get shown => value.isNotEmpty;

  void show({
    required LatLng at,
    required bool shared,
    required bool moving,
    bool glide = false,
    InfoWindow info = InfoWindow.noText,
  }) {
    if (at != _to) {
      _to = at;
      _from = _at;
      _glide = glide && moving && _at != null ? 0 : _glideSteps;
    }
    if (!moving) _glide = _glideSteps;
    _place();
    _shared = shared;
    _info = info;
    if (RiderPinArt.of(shared: shared) == null) {
      unawaited(
        RiderPinArt.draw(shared: shared).then((_) {
          if (_disposed || RiderPinArt.of(shared: shared) == null) return;
          onDrawn();
        }),
      );
    }
    if (moving) {
      _timer ??= Timer.periodic(RiderPinArt.tick, (_) {
        _step++;
        if (_glide < _glideSteps) _glide++;
        _place();
        _push();
      });
    } else {
      _timer?.cancel();
      _timer = null;
      _step = 0;
    }
    _push();
  }

  void _place() {
    final from = _from, to = _to;
    if (from == null || to == null || _glide >= _glideSteps) {
      _at = to;
      return;
    }
    final t = Curves.easeInOutSine.transform(_glide / _glideSteps);
    _at = LatLng(
      from.latitude + (to.latitude - from.latitude) * t,
      from.longitude + (to.longitude - from.longitude) * t,
    );
  }

  /// Off the map, and the place is forgotten.
  void hide() {
    _at = _from = _to = null;
    _timer?.cancel();
    _timer = null;
    _push();
  }

  void _push() {
    final at = _at;
    final art = RiderPinArt.of(shared: _shared);
    if (at == null || art == null) {
      if (value.isNotEmpty) value = const {};
      return;
    }
    Marker marker(String id, BitmapDescriptor icon, int z, InfoWindow info) =>
        Marker(
          markerId: MarkerId(id),
          position: at,
          icon: icon,
          anchor: const Offset(0.5, 0.5),
          zIndexInt: z,
          consumeTapEvents: info == InfoWindow.noText,
          infoWindow: info,
        );
    value = {
      if (_timer != null)
        marker(
          'rider-wave',
          art.waves[_step % RiderPinArt.waveSteps],
          9,
          InfoWindow.noText,
        ),
      marker(
        'rider-live',
        art.pins[_step ~/ RiderPinArt.ringHold % RiderPinArt.ringSteps],
        10,
        _info,
      ),
    };
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
