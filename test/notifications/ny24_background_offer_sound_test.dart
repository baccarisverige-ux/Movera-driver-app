// New Year design 24 (owner 29 Dec 2026): the driver is online but in
// another app: the offer comes as a notification AND with the same trip
// offer sound as on Home (today's radar_offer sound).
//
// The server already sends every new offer as a push (contract
// driverOffers.push, server src/dispatch/offerPush.ts): Exclusive and
// hand-sent with sound "offer" on the Android channel androidChannel
// (sound soundFile) and iOS aps.sound iosSound. These checks keep the
// app's side of it: the channel, the files, and the same sound.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _native() {
  final contract =
      jsonDecode(File('contracts/contract.json').readAsStringSync())
          as Map<String, dynamic>;
  final offers = contract['driverOffers'] as Map<String, dynamic>;
  final push = offers['push'] as Map<String, dynamic>;
  return push['native'] as Map<String, dynamic>;
}

void main() {
  final native = _native();
  final soundFile = native['soundFile'] as String;
  final iosSound = native['iosSound'] as String;
  final channel = native['androidChannel'] as String;

  test('NY-24 Android: the offer push sound is the Home offer sound', () {
    final raw = File('android/app/src/main/res/raw/$soundFile.mp3');
    expect(raw.existsSync(), isTrue);
    expect(
      raw.readAsBytesSync(),
      File('assets/sounds/radar_offer.mp3').readAsBytesSync(),
      reason: 'the same trip offer sound as on Home',
    );
  });

  test('NY-24 Android: the loud offer channel plays that sound', () {
    final main = File(
      'android/app/src/main/kotlin/se/movera/driver/MainActivity.kt',
    ).readAsStringSync();
    expect(main, contains('"$channel"'));
    expect(main, contains('R.raw.$soundFile'));
    expect(main, contains('NotificationManager.IMPORTANCE_HIGH'));
    // SOUND-VOICE offer sound picker (owner GO 30 Dec): every loud
    // channel is made by one helper that puts its sound on it; Movera's is
    // still "movera_offers" with R.raw.movera_offer.
    expect(main, contains('channel.setSound(Uri.parse('));
    expect(main, contains('loud("$channel", title, R.raw.$soundFile)'));
  });

  test('NY-24 iOS: the offer push sound is in the app', () {
    final caf = File('ios/Runner/$iosSound');
    expect(caf.existsSync(), isTrue);
    final bytes = caf.readAsBytesSync();
    expect(ascii.decode(bytes.sublist(0, 4)), 'caff');
    final project = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    expect(project, contains('$iosSound in Resources'));
  });

  test('NY-24 iOS: offer pushes may sound while the phone is in use '
      '(time-sensitive) and come in the background', () {
    final entitlements = File(
      'ios/Runner/Runner.entitlements',
    ).readAsStringSync();
    expect(
      entitlements,
      contains('com.apple.developer.usernotifications.time-sensitive'),
    );
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('<string>remote-notification</string>'));
  });
}
