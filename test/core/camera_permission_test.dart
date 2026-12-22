import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/device/camera_permission.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/document_upload.dart';
import 'package:movera/core/vehicle/local_vehicle_store.dart';
import 'package:movera/presentation/driver/add vehicle/add_vehicle.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/presentation/driver/documents/document_scanner.dart';

class _Cars extends LocalVehicleStore {
  @override
  Future<List<Map<String, dynamic>>> list() async => [
    Map.of(LocalVehicleStore.demo),
  ];
}

/// Job 33: with CAMERA in the Android manifest, the scanner and the photo
/// buttons ask first and never open without a yes.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const picker = MethodChannel('plugins.flutter.io/image_picker');
  const scanner = MethodChannel('cunning_document_scanner');
  const ask = MethodChannel(CameraPermission.channelName);

  late List<String> calls;
  late Object? answer;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls = [];
    answer = true;
    final messenger = binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(ask, (call) async {
      calls.add('ask');
      if (answer case final Exception error) throw error;
      return answer;
    });
    messenger.setMockMethodCallHandler(picker, (call) async {
      calls.add('photo ${(call.arguments as Map)['source']}');
      return null;
    });
    messenger.setMockMethodCallHandler(scanner, (call) async {
      calls.add('scanner');
      return null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    for (final channel in [ask, picker, scanner]) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    }
  });

  final blocked = throwsA(predicate((Object error) => isCameraBlocked(error)));
  const files = DeviceDocumentFilePicker();
  const scan = DeviceDocumentScanner();

  test('allowed: asks first, then opens', () async {
    await scan.scanOnePage();
    await files.takePhoto();
    expect(calls, ['ask', 'scanner', 'ask', 'photo 0']);
  });

  test('refused: "camera blocked", nothing opens', () async {
    answer = false;
    await expectLater(scan.scanOnePage(), blocked);
    await expectLater(files.takePhoto(), blocked);
    expect(calls, ['ask', 'ask']);
  });

  test('no answer from the phone is a no', () async {
    answer = PlatformException(code: 'x');
    await expectLater(scan.scanOnePage(), blocked);
    expect(calls, ['ask']);
  });

  test('the photo library needs no camera', () async {
    answer = false;
    await files.choosePhoto();
    expect(calls, ['photo 1']);
  });

  test('the iPhone asks by itself', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await files.takePhoto();
    expect(calls, ['photo 0']);
  });

  testWidgets('the car document page: refused says how to allow it', (
    tester,
  ) async {
    const off = 'Camera access is off for Movera. Turn it on in Settings.';
    answer = false;
    await tester.pumpWidget(
      MaterialApp(
        home: VehicleDocuments(
          vehicleId: LocalVehicleStore.demo['id'] as String,
          make: 'Mercedes-Benz',
          model: 'E 220',
          year: '2022',
          plate: 'MVR 418',
          store: _Cars(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.text('Vehicle Registration Certificate (Front Page)'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr.takePhoto));
    await tester.pumpAndSettle();
    expect(calls, ['ask']);
    expect(find.text(off), findsOneWidget);

    answer = true;
    await tester.tap(find.text(tr.takePhoto));
    await tester.pumpAndSettle();
    expect(calls, ['ask', 'ask', 'photo 0']);
    expect(find.text(off), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  test('nothing in the app opens the camera without asking', () {
    final opens = RegExp(
      r'ImageSource\.camera|CunningDocumentScanner\.scanDocuments',
    );
    for (final file
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      if (!opens.hasMatch(source)) continue;
      expect(
        source,
        contains('CameraPermission.instance.ensure()'),
        reason: file.path,
      );
    }
  });
}
