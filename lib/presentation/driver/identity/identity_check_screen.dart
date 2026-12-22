import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/identity/face_camera.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';

/// Job 33 (approved 2026-12-22), the virtual session: the story, the scan
/// with the ring, and the end. It opens only when the server's reminder says
/// the scan is needed; else the driver sees today's page.
///
/// The pictures of the scan live in this State's memory until the server has
/// answered. They are never written to a file or a log.
class IdentityCheckScreen extends StatefulWidget {
  const IdentityCheckScreen({
    super.key,
    this.api,
    this.camera = IdentityCheckScreen._noCamera,
    this.attest,
    this.openSettings = Geolocator.openAppSettings,
    this.support = supportScreen,
  });

  final ApiClient? api;
  final FaceCamera Function() camera;

  /// The app attestation made for a session id; without it the server sends
  /// the scan to support.
  final Future<String?> Function(String sessionId)? attest;
  final Future<bool> Function() openSettings;
  final Widget Function() support;

  static FaceCamera _noCamera() => const NoFaceCamera();

  @override
  State<IdentityCheckScreen> createState() => _IdentityCheckScreenState();
}

class _IdentityCheckScreenState extends State<IdentityCheckScreen> {
  @override
  Widget build(BuildContext context) => const Scaffold();
}
