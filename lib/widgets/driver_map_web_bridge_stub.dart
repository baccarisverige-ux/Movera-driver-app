import 'dart:typed_data';

import 'package:movera/widgets/web_map_legal.dart';

bool get ready => true;
String? get cloudMapId => null;
void requestMaps() {}
String? createBlobUrl(Uint8List bytes) => null;
void revokeBlobUrl(String url) {}
void applyAnchor(int mapId) {}
void claim(int mapId, {bool anchored = true, double? lead}) {}
void gestures(int mapId, bool enabled) {}

/// Tests: the last place given to Google's logo and legal text.
void Function(int mapId, WebMapLegal legal, double up, double top)? onLegal;
void legal(
  int mapId,
  WebMapLegal legal, {
  required double up,
  double top = 0,
}) => onLegal?.call(mapId, legal, up, top);
void tiltFollowsZoom(int mapId, bool enabled) {}
void vehicle(int mapId, double heading) {}
void configure(int mapId, double top, double bottom, double anchor) {}
void Function() listen(int mapId, void Function() onGesture) => () {};

bool supports3D(int mapId) => true;
void Function() listenRenderer(int mapId, void Function() onChanged) => () {};
