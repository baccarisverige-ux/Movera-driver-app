import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/settings/server_settings_sync.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/offer_sound_sync.dart';
import 'package:movera/core/sound/offer_sounds.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contract 0.18.346 (the Fable's order ~20:30 UTC 30 Dec): the offer
/// sound goes to the server (DriverPreferences.offerSoundId) only when the
/// config serves offerSoundStart; null = back to start; read back after a
/// sign-in; a failed send is kept and sent again; the PUT never changes
/// the Ride preferences. And the names match the contract copy.
void main() {
  late Map<String, dynamic> onServer;
  late List<Map<String, dynamic>> puts;
  late int gets;
  late bool fail;
  late bool failGet;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SoundSettings.debugReset();
    OfferSoundSync.debugReset();
    onServer = {
      'categoriesOff': ['premium'],
      'updatedAt': '2026-12-01T10:00:00Z',
    };
    puts = [];
    gets = 0;
    fail = false;
    failGet = false;
    SettingsRepository.remote = ServerSettingsSync(
      signedIn: () async => true,
      api: ApiClient(
        client: MockClient((request) async {
          if (fail || (failGet && request.method == 'GET')) {
            return http.Response(
              jsonEncode({
                'code': 'unavailable',
                'message': 'x',
                'requestId': 'r',
                'retryable': true,
              }),
              503,
            );
          }
          if (request.method == 'PUT') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            puts.add(body);
            onServer = {...onServer, ...body, 'updatedAt': '2026-12-30T20:00Z'};
          } else {
            gets++;
          }
          return http.Response(jsonEncode(onServer), 200);
        }),
        baseUri: Uri.parse('https://api.example.test'),
        tokens: MemoryTokenStore()..save(access: 'a1', refresh: 'r1'),
      ),
    );
  });
  tearDown(() {
    SettingsRepository.remote = null;
    SoundSettings.debugReset();
    OfferSoundSync.debugReset();
  });

  Future<Map<String, dynamic>> unsent() =>
      SettingsRepository().readOnPhone(OfferSoundSync.section);

  test('sent only when the config has offerSoundStart', () async {
    SoundSettings.acceptConfig(<String, Object?>{'tripVoice': true});
    await OfferSoundSync.chosen('sonar');
    expect(puts, isEmpty, reason: 'an older server refuses the key');
    expect((await unsent())['id'], 'sonar', reason: 'kept on the phone');
    SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
    await OfferSoundSync.flush();
    expect(puts, [
      {
        'categoriesOff': ['premium'],
        'offerSoundId': 'sonar',
      },
    ], reason: 'the server\'s own Ride preferences, unchanged');
    expect(await unsent(), isEmpty);
    // Each later config: nothing more to send.
    SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
    await OfferSoundSync.flush();
    expect(puts, hasLength(1));
  });

  test('movera is sent as movera; back to start is null', () async {
    SoundSettings.acceptConfig({'offerSoundStart': 'echo'});
    await OfferSoundSync.chosen('movera');
    expect(puts.last['offerSoundId'], 'movera');
    await OfferSoundSync.chosen(null);
    expect(puts.last.containsKey('offerSoundId'), isTrue);
    expect(puts.last['offerSoundId'], isNull);
  });

  test(
    'a server that never saved preferences: the phone\'s categories',
    () async {
      onServer = {'categoriesOff': <String>[], 'updatedAt': null};
      // The phone's own Ride preferences (saved before the server had any).
      final remote = SettingsRepository.remote;
      SettingsRepository.remote = null;
      await SettingsRepository().save(ServerSettingsSync.categoriesSection, {
        'selected': [true, false, true, true, true, true, true, true],
      });
      SettingsRepository.remote = remote;
      final phoneOff = ServerSettingsSync.offFromSelected(
        (await SettingsRepository().readOnPhone(
          ServerSettingsSync.categoriesSection,
        ))['selected'],
      );
      SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
      await OfferSoundSync.chosen('wave');
      expect(phoneOff, isNotEmpty);
      expect(puts.single['categoriesOff'], phoneOff);
      expect(puts.single['offerSoundId'], 'wave');
    },
  );

  test('a failed send is kept and sent again; it never throws', () async {
    SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
    fail = true;
    await OfferSoundSync.chosen('knock');
    expect(puts, isEmpty);
    expect((await unsent())['id'], 'knock');
    await OfferSoundSync.flush();
    expect((await unsent())['id'], 'knock', reason: 'still kept');
    fail = false;
    await OfferSoundSync.flush();
    expect(puts.single['offerSoundId'], 'knock');
    expect(await unsent(), isEmpty);
    // A sign-in after it: nothing kept, the server's choice is read.
    await OfferSoundSync.signedIn();
    expect(SoundSettings.offerSound.value, 'knock');
  });

  test(
    'the GET before the PUT fails: no PUT at all, the choice kept',
    () async {
      // The Fable's check ~21:35 UTC: never a PUT with empty or the phone's
      // categories over the server's saved ones.
      SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
      failGet = true;
      await OfferSoundSync.chosen('signal');
      await OfferSoundSync.flush();
      expect(puts, isEmpty);
      expect(onServer['categoriesOff'], ['premium']);
      expect((await unsent())['id'], 'signal', reason: 'kept to send again');
      failGet = false;
      await OfferSoundSync.flush();
      expect(puts.single, {
        'categoriesOff': ['premium'],
        'offerSoundId': 'signal',
      });
      expect(await unsent(), isEmpty);
    },
  );

  test('restored at sign-in: the server\'s choice, else the start', () async {
    SoundSettings.acceptConfig({'offerSoundStart': 'wave'});
    onServer = {...onServer, 'offerSoundId': 'glide'};
    await OfferSoundSync.signedIn();
    expect(SoundSettings.offerSound.value, 'glide');
    final sound = await SettingsRepository().readOnPhone('sound');
    expect(sound['offerSound'], 'glide');
    expect(sound[SoundSettings.ownKey], contains('offerSound'));
    // Another driver with none saved: the zone's start sound.
    onServer = {...onServer, 'offerSoundId': null};
    await OfferSoundSync.signedIn();
    expect(SoundSettings.offerSound.value, 'wave');
    expect(
      (await SettingsRepository().readOnPhone('sound'))[SoundSettings.ownKey],
      isNot(contains('offerSound')),
    );
    // An id the app does not know: the start sound.
    onServer = {...onServer, 'offerSoundId': 'chord'};
    await OfferSoundSync.signedIn();
    expect(SoundSettings.offerSound.value, 'wave');
    // F1: the first read-back is echoed once (the server's own choice),
    // so the server knows this app has the picker; never again after.
    expect(puts, [
      {
        'categoriesOff': ['premium'],
        'offerSoundId': 'glide',
      },
    ]);
  });

  test('F1: sent once with null when there is no own choice', () async {
    SoundSettings.acceptConfig({'offerSoundStart': 'sonar'});
    onServer = {...onServer, 'offerSoundId': null};
    await OfferSoundSync.signedIn();
    expect(puts, [
      {
        'categoriesOff': ['premium'],
        'offerSoundId': null,
      },
    ]);
    expect(puts.single.containsKey('offerSoundId'), isTrue);
    // Not sent again: later sign-ins and configs.
    await OfferSoundSync.signedIn();
    SoundSettings.acceptConfig({'offerSoundStart': 'sonar'});
    await OfferSoundSync.flush();
    expect(puts, hasLength(1));
  });

  test('F1: not sent again after a successful pick', () async {
    SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
    await OfferSoundSync.chosen('sonar');
    expect(puts.single['offerSoundId'], 'sonar');
    await OfferSoundSync.signedIn();
    await OfferSoundSync.flush();
    expect(puts, hasLength(1), reason: 'the pick already told the server');
  });

  test(
    'F1: the once-send waits for the read-back, is kept and resent',
    () async {
      onServer = {...onServer, 'offerSoundId': null};
      // Config first, before any read-back: nothing (it would hide another
      // phone's choice).
      SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
      await OfferSoundSync.flush();
      expect(puts, isEmpty);
      OfferSoundSync.debugReset();
      await OfferSoundSync.signedIn(); // read back, before the config came
      fail = true;
      SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
      await OfferSoundSync.flush();
      expect(puts, isEmpty);
      fail = false;
      await OfferSoundSync.flush();
      expect(puts.single, {
        'categoriesOff': ['premium'],
        'offerSoundId': null,
      });
      await OfferSoundSync.flush();
      expect(puts, hasLength(1));
    },
  );

  test(
    'an older server (no offerSoundId key): the phone keeps its pick',
    () async {
      SoundSettings.choose('sound', 'offerSound', 'hop');
      await SettingsRepository().save(
        'sound',
        Map<String, dynamic>.of(SoundSettings.shown('sound'))
          ..[SoundSettings.ownKey] = ['offerSound'],
      );
      await OfferSoundSync.signedIn();
      expect(SoundSettings.offerSound.value, 'hop');
    },
  );

  test('a kept choice wins at sign-in: it is sent, not overwritten', () async {
    await OfferSoundSync.chosen('twin');
    expect(puts, isEmpty);
    onServer = {...onServer, 'offerSoundId': 'blip'};
    SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
    await OfferSoundSync.signedIn();
    expect(puts.last['offerSoundId'], 'twin');
    expect(await unsent(), isEmpty);
  });

  test('no server (demo) or signed out: nothing is called', () async {
    SettingsRepository.remote = null;
    SoundSettings.acceptConfig({'offerSoundStart': 'movera'});
    await OfferSoundSync.chosen('sonar');
    await OfferSoundSync.signedIn();
    expect(gets + puts.length, 0);
    expect((await unsent())['id'], 'sonar');
  });

  test('the names match the contract copy exactly', () {
    final contract =
        jsonDecode(File('contracts/contract.json').readAsStringSync())
            as Map<String, dynamic>;
    final sounds =
        (contract['driverSound'] as Map<String, dynamic>)['offerSounds']
            as Map<String, dynamic>;
    expect(OfferSounds.ids, sounds['ids']);
    final names = sounds['names'] as Map<String, dynamic>;
    for (final id in OfferSounds.ids) {
      expect(OfferSounds.name(id), names[id]);
    }
    final native =
        ((contract['driverOffers'] as Map<String, dynamic>)['push']
                as Map<String, dynamic>)['native']
            as Map<String, dynamic>;
    // Movera keeps the old native values.
    expect(OfferSounds.androidChannel('movera'), native['androidChannel']);
    expect(OfferSounds.iosSound('movera'), native['iosSound']);
    expect(native['soundFile'], 'movera_offer');
    final others = native['offerSounds'] as Map<String, dynamic>;
    expect(others.keys, OfferSounds.ids.skip(1));
    final kt = File(
      'android/app/src/main/kotlin/se/movera/driver/MainActivity.kt',
    ).readAsStringSync();
    final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    for (final MapEntry(key: id, value: v as Map<String, dynamic>)
        in others.entries) {
      expect(OfferSounds.androidChannel(id), v['androidChannel']);
      expect(OfferSounds.iosSound(id), v['iosSound']);
      final file = v['soundFile'] as String;
      expect(
        File('android/app/src/main/res/raw/$file.mp3').existsSync(),
        isTrue,
      );
      expect(kt, contains('"$id" to R.raw.$file'));
      expect('movera_offers_$id', v['androidChannel'], reason: 'Kotlin name');
      expect(File('ios/Runner/${v['iosSound']}').existsSync(), isTrue);
      expect(pbx, contains('path = ${v['iosSound']};'));
    }
    // The start value: configDefaults.driverSound.offerSoundStart.
    expect(
      ((contract['configDefaults'] as Map<String, dynamic>)['driverSound']
          as Map<String, dynamic>)['offerSoundStart'],
      DriverSoundDefaults.standard.offerSoundStart,
    );
  });
}
