import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Dark mode, owner 30 Dec: the phone's own start screen (drawn before
/// the app runs) is white by day as today and the dark ground 111518 when
/// the phone itself is set to dark. It cannot know the app's own choice.
void main() {
  const res = 'android/app/src/main/res';
  String read(String path) => File(path).readAsStringSync();

  test('Android: white by day, 111518 in the phone\'s night mode', () {
    expect(read('$res/values/colors.xml'), contains('#FFFFFFFF'));
    expect(read('$res/values-night/colors.xml'), contains('#FF111518'));
    for (final folder in ['drawable', 'drawable-v21']) {
      expect(
        read('$res/$folder/launch_background.xml'),
        contains('@color/movera_launch_ground'),
      );
    }
    final night = read('$res/values-night/styles.xml');
    expect(night, contains('@drawable/launch_background'));
    // The window behind the first frame is the same dark ground.
    expect(
      RegExp(
        r'NormalTheme[\s\S]*windowBackground">@drawable/launch_background',
      ).hasMatch(night),
      isTrue,
    );
  });

  test('iOS: the launch screen reads a colour with a dark look', () {
    final board = read('ios/Runner/Base.lproj/LaunchScreen.storyboard');
    expect(board, contains('name="LaunchBackground"'));
    final set =
        jsonDecode(
              read(
                'ios/Runner/Assets.xcassets/LaunchBackground.colorset/Contents.json',
              ),
            )
            as Map<String, dynamic>;
    final colours = [
      for (final c in set['colors'] as List)
        (
          dark: ((c as Map)['appearances'] as List?)?.isNotEmpty ?? false,
          rgb: [
            for (final k in ['red', 'green', 'blue'])
              ((c['color'] as Map)['components'] as Map)[k],
          ].join(','),
        ),
    ];
    expect(colours, contains((dark: false, rgb: '0xFF,0xFF,0xFF')));
    expect(colours, contains((dark: true, rgb: '0x11,0x15,0x18')));
  });
}
