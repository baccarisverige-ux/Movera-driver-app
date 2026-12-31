import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/chat/chat_message_alert.dart';
import 'package:movera/core/chat/chat_speech_io.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/geo/geo_point.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/navigation/navigation_voice.dart';
import 'package:movera/core/navigation/route_progress.dart';
import 'package:movera/core/ride/active_ride_repository.dart';
import 'package:movera/core/routing/route_instruction.dart';
import 'package:movera/core/routing/route_repository.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/app_tones.dart';
import 'package:movera/core/sound/low_battery_watch.dart';
import 'package:movera/core/sound/man_voices.dart';
import 'package:movera/core/sound/radar_offer_sound.dart';
import 'package:movera/core/sound/sound_settings.dart';
import 'package:movera/core/sound/trip_voice.dart';
import 'package:movera/core/sound/voice_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sound_fakes.dart';

/// Records what the offer sound's player is asked to play.
class _Audio implements AudioPlayer {
  final List<(double?, AudioContext?)> plays = [];
  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async => plays.add((volume, ctx));

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeVoiceEngine engine;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SoundSettings.debugReset();
    TripVoice.debugReset();
    TripAnnouncer.debugReset();
    CallPresence.debugReset();
    FlashAlert.debugReset();
    engine = FakeVoiceEngine();
    TripVoice.debugEngine = engine;
    DriverAppTexts.language = 'en';
  });
  tearDown(() {
    SoundSettings.debugReset();
    TripVoice.debugReset();
    TripAnnouncer.debugReset();
    CallPresence.debugReset();
    FlashAlert.debugReset();
    DriverAppTexts.language = 'en';
  });

  group('start values (contract v0.18.346 driverSound)', () {
    test('an older server (no driverSound) gives the plan 4a values', () {
      SoundSettings.acceptConfig(null);
      final d = SoundSettings.defaults;
      expect(d.tripVoice, isTrue);
      expect(d.tripEvents, isTrue);
      expect(d.deviceIssues, isTrue);
      expect(d.navigationVoice, isFalse);
      expect(d.navigationLower, isFalse);
      expect(d.alwaysPlayRequests, isTrue);
      expect(d.flash, isFalse);
      expect(d.torch, isTrue);
      expect(d.vibrate, isTrue);
      expect(d.volume, .7);
      expect(d.batteryWarnFirst, 25);
      expect(d.batteryWarnSecond, 15);
      expect(d.batteryWarnCritical, 5);
      expect(SoundSettings.volume.value, .7);
      expect(SoundSettings.navigationVoice.value, isFalse);
    });

    test('the contract copy\'s configDefaults.driverSound reads as the '
        'same values', () {
      final file = File('contracts/contract.json');
      final doc = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final served = (doc['configDefaults'] as Map?)?['driverSound'];
      // The copy on main has none until 0.18.346 is merged: the same
      // values then (an older server).
      final d = DriverSoundDefaults.fromJson(served);
      expect(d.tripVoice, DriverSoundDefaults.standard.tripVoice);
      expect(d.volume, DriverSoundDefaults.standard.volume);
      expect(d.navigationVoice, DriverSoundDefaults.standard.navigationVoice);
    });

    test('a served value is used; a bad key is its start value', () {
      SoundSettings.acceptConfig({
        'tripVoice': false,
        'tripEvents': false,
        'navigationVoice': true,
        'flash': 'yes',
        'volume': 1.5,
        'batteryWarnFirst': 30,
        'batteryWarnSecond': 40,
      });
      expect(SoundSettings.tripVoice.value, isFalse);
      expect(SoundSettings.tripEvents.value, isFalse);
      expect(SoundSettings.navigationVoice.value, isTrue);
      expect(SoundSettings.flash.value, isFalse);
      expect(SoundSettings.volume.value, .7);
      // The second level must be below the first: both start values.
      expect(SoundSettings.defaults.batteryWarnFirst, 25);
      expect(SoundSettings.defaults.batteryWarnSecond, 15);
      SoundSettings.acceptConfig({'tripVoice': 'off'});
      expect(SoundSettings.tripVoice.value, isTrue);
    });

    test('the red last level: served when it is below the second, else '
        'all three start values', () {
      SoundSettings.acceptConfig({
        'batteryWarnFirst': 30,
        'batteryWarnSecond': 20,
        'batteryWarnCritical': 3,
      });
      expect(SoundSettings.defaults.batteryWarnFirst, 30);
      expect(SoundSettings.defaults.batteryWarnSecond, 20);
      expect(SoundSettings.defaults.batteryWarnCritical, 3);
      for (final bad in <Object?>[20, 21, 25, 0, -1, 51, 'five', null]) {
        SoundSettings.acceptConfig({
          'batteryWarnFirst': 30,
          'batteryWarnSecond': 20,
          'batteryWarnCritical': bad,
        });
        final d = SoundSettings.defaults;
        if (bad == 20) {
          // Not below the second: all three start values. Out of the
          // contract's range (1-20) is just its own start value, 5.
          expect([d.batteryWarnFirst, d.batteryWarnSecond], [25, 15]);
        } else {
          expect([d.batteryWarnFirst, d.batteryWarnSecond], [30, 20]);
        }
        expect(d.batteryWarnCritical, 5, reason: '$bad');
      }
    });

    test('the driver\'s own choice always wins over the start value', () async {
      final repo = SettingsRepository();
      SoundSettings.acceptConfig({'volume': .4, 'tripEvents': true});
      await repo.save(
        'sound',
        Map<String, dynamic>.of(
          SoundSettings.choose('sound', 'tripEvents', false),
        ),
      );
      SoundSettings.reset();
      await SoundSettings.restore(repository: repo);
      SoundSettings.acceptConfig({'volume': .4, 'tripEvents': true});
      expect(SoundSettings.tripEvents.value, isFalse);
      // Not changed by him: the start value.
      expect(SoundSettings.volume.value, .4);
    });

    test('sections the old screens saved whole: the volume never counts '
        '(CRITICAL C); hidden rows never did', () async {
      final repo = SettingsRepository();
      await repo.save('sound', {
        'generalVolume': .35,
        'alwaysPlayRequests': true,
        'voiceNavigation': true,
        'readRiderMessages': false,
      });
      await repo.save('accessibility', {'flash': false, 'vibration': true});
      await SoundSettings.restore(repository: repo);
      expect(SoundSettings.volume.value, .7, reason: 'never dragged');
      expect(SoundSettings.navigationVoice.value, isFalse, reason: 'hidden');
      expect(SoundSettings.readRiderMessagesOwn, isFalse);
      await repo.save('sound', {'generalVolume': .9});
      await repo.save('accessibility', {'flash': true, 'vibration': false});
      await SoundSettings.restore(repository: repo);
      // CRITICAL C: an old saved volume is never his choice now.
      expect(SoundSettings.volume.value, .7);
      expect(SoundSettings.flash.value, isTrue);
      expect(OfferAlertSettings.vibrate.value, isFalse);
    });
  });

  group('the trip voice', () {
    test('ONE man voice: the gender the phone gives first', () {
      const phone = [
        PhoneVoice(name: 'Alva', locale: 'sv-SE', gender: 'female'),
        PhoneVoice(name: 'Klara', locale: 'sv-SE', gender: 'male'),
        PhoneVoice(name: 'Oskar', locale: 'sv-SE', gender: 'female'),
        PhoneVoice(name: 'Daniel', locale: 'en-GB', gender: 'male'),
      ];
      // The gender field wins over the name list.
      expect(bestManVoice(phone, 'sv-SE')?.name, 'Klara');
      expect(isManVoice(phone[2], 'sv'), isFalse);
    });

    test('no gender: the name list (iOS, Google, Edge names)', () {
      const phone = [
        PhoneVoice(name: 'sv-se-x-cfs-local', locale: 'sv-SE'),
        PhoneVoice(name: 'sv-se-x-dmc-local', locale: 'sv-SE'),
        PhoneVoice(name: 'Amélie', locale: 'fr-CA'),
        PhoneVoice(name: 'Microsoft Henri Online', locale: 'fr-FR'),
        PhoneVoice(name: 'Google UK English Female', locale: 'en-GB'),
        PhoneVoice(name: 'Google UK English Male', locale: 'en-GB'),
      ];
      expect(bestManVoice(phone, 'sv-SE')?.name, 'sv-se-x-dmc-local');
      expect(bestManVoice(phone, 'fr-FR')?.name, 'Microsoft Henri Online');
      expect(bestManVoice(phone, 'en-GB')?.name, 'Google UK English Male');
      expect(isManVoice(phone[4], 'en'), isFalse, reason: 'Female');
    });

    test('the best man voice: exact locale, premium / enhanced first, on '
        'the phone before the network', () {
      const phone = [
        PhoneVoice(name: 'Thomas', locale: 'fr-CA', quality: 'premium'),
        PhoneVoice(name: 'Thomas', locale: 'fr-FR', quality: 'default'),
        PhoneVoice(name: 'Nicolas', locale: 'fr-FR', quality: 'enhanced'),
        PhoneVoice(name: 'fr-fr-x-frb-network', locale: 'fr-FR'),
        PhoneVoice(name: 'fr-fr-x-frd-local', locale: 'fr-FR'),
      ];
      expect(bestManVoice(phone, 'fr-FR')?.name, 'Nicolas');
      expect(
        bestManVoice(phone.skip(3).toList(), 'fr-FR')?.name,
        'fr-fr-x-frd-local',
      );
      expect(bestManVoice(phone.take(1).toList(), 'fr-FR')?.name, 'Thomas');
    });

    test('no female voice is chosen when a man voice exists; normal pitch '
        'and speed, at the volume; navigation 30 % lower', () async {
      engine = FakeVoiceEngine(const [
        PhoneVoice(name: 'Alva', locale: 'sv-SE', gender: 'female'),
        PhoneVoice(name: 'Oskar', locale: 'sv-SE'),
      ]);
      TripVoice.debugEngine = engine;
      SoundSettings.acceptConfig({'volume': .8});
      TripVoice.speak('Hej', kind: VoiceKind.message, language: 'sv');
      TripVoice.speak('Sväng', kind: VoiceKind.navigation, language: 'sv');
      await pumpEventQueue();
      expect(engine.said.map((l) => l.text), ['Hej', 'Sväng']);
      for (final line in engine.said) {
        expect(line.voice?.name, 'Oskar');
        expect(line.locale, 'sv-SE');
        expect(line.pitch, 1);
        expect(line.rate, .5);
        expect(line.volume, .8);
      }
      expect(TripVoice.noManVoice.value, isFalse);
      SoundSettings.acceptConfig({'volume': .8, 'navigationLower': true});
      expect(TripVoice.volumeFor(VoiceKind.navigation), closeTo(.56, 1e-9));
      expect(TripVoice.volumeFor(VoiceKind.event), .8);
    });

    test('no man voice: the phone\'s voice made deeper, and the hint '
        '(owner V1)', () async {
      engine = FakeVoiceEngine(const [
        PhoneVoice(name: 'Alva', locale: 'sv-SE', gender: 'female'),
        PhoneVoice(name: 'Daniel', locale: 'en-GB'),
      ]);
      TripVoice.debugEngine = engine;
      TripVoice.speak('Hej', kind: VoiceKind.event, language: 'sv');
      await pumpEventQueue();
      expect(engine.said.single.voice, isNull, reason: "the phone's own");
      expect(engine.said.single.pitch, TripVoice.deeperPitch);
      expect(TripVoice.deeperPitch, .85);
      expect(TripVoice.noManVoice.value, isTrue);
      // In English this phone has one: the hint goes.
      await TripVoice.manVoice('en');
      expect(TripVoice.noManVoice.value, isFalse);
    });

    test('Trip voice OFF: nothing is said by any path', () async {
      SoundSettings.choose('sound', 'tripVoice', false);
      for (final kind in VoiceKind.values) {
        expect(TripVoice.speak('x', kind: kind), isFalse, reason: '$kind');
      }
      expect(deviceSpeak('Bonjour', 'fr'), isFalse);
      SoundSettings.choose('sound', 'tripEvents', true);
      SoundSettings.choose('sound', 'deviceIssues', true);
      SoundSettings.choose('sound', 'voiceNavigation', true);
      TripAnnouncer.event(TripEvent.newRequest);
      TripAnnouncer.device(DeviceIssue.noInternet);
      TripAnnouncer.navigation('Turn right');
      await pumpEventQueue();
      expect(engine.said, isEmpty);
      SoundSettings.choose('sound', 'tripVoice', true);
      TripAnnouncer.event(TripEvent.tripStarted);
      await pumpEventQueue();
      expect(engine.said, hasLength(1));
    });

    test('one at a time; a new turn replaces one not yet said; a sample '
        'replaces all', () async {
      final hold = Completer<void>();
      engine.hold = hold.future;
      TripVoice.speak('first', kind: VoiceKind.event);
      await pumpEventQueue();
      TripVoice.speak('turn 1', kind: VoiceKind.navigation);
      TripVoice.speak('event', kind: VoiceKind.event);
      TripVoice.speak('turn 2', kind: VoiceKind.navigation);
      expect(engine.said.map((l) => l.text), ['first']);
      engine.hold = null;
      hold.complete();
      await pumpEventQueue();
      expect(engine.said.map((l) => l.text), ['first', 'event', 'turn 2']);
      final stops = engine.stops;
      TripVoice.speak('sample', kind: VoiceKind.test);
      await pumpEventQueue();
      expect(engine.stops, stops + 1);
      expect(engine.said.last.text, 'sample');
    });

    test('never during a call', () async {
      final call = Object();
      CallPresence.update(call, true);
      expect(TripVoice.speak('Hej', kind: VoiceKind.message), isFalse);
      await pumpEventQueue();
      expect(engine.said, isEmpty);
      CallPresence.update(call, false);
      expect(TripVoice.speak('Hej', kind: VoiceKind.message), isTrue);
      await pumpEventQueue();
      expect(engine.said, hasLength(1));
    });

    test('a call that starts stops the voice and drops what waits', () async {
      final hold = Completer<void>();
      engine.hold = hold.future;
      TripVoice.speak('a', kind: VoiceKind.event);
      TripVoice.speak('b', kind: VoiceKind.event);
      await pumpEventQueue();
      CallPresence.update(Object(), true);
      expect(engine.stops, 1);
      hold.complete();
      await pumpEventQueue();
      expect(engine.said.map((l) => l.text), ['a']);
    });

    test(
      'rider messages go through it (Read rider messages keeps working)',
      () async {
        SoundSettings.acceptConfig({'volume': .5});
        expect(deviceSpeak('Bonjour', 'fr'), isTrue);
        await pumpEventQueue();
        expect(engine.said.single.text, 'Bonjour');
        expect(engine.said.single.locale, 'fr-FR');
        expect(engine.said.single.volume, .5);
      },
    );
  });

  group('trip events, device issues, navigation', () {
    late List<String> said;
    setUp(() {
      said = [];
      TripAnnouncer.debugSaid = said.add;
    });

    test('the 8 trip events only with Announce trip events on', () {
      for (final e in TripEvent.values) {
        expect(TripAnnouncer.event(e), isTrue);
      }
      expect(said, [for (final e in TripEvent.values) 'event:${e.name}']);
      said.clear();
      SoundSettings.choose('sound', 'tripEvents', false);
      expect(TripAnnouncer.event(TripEvent.arrived), isFalse);
      expect(said, isEmpty);
    });

    test('once per trip when the server repeats it', () {
      expect(TripAnnouncer.event(TripEvent.riderCancelled, once: 't1'), isTrue);
      expect(
        TripAnnouncer.event(TripEvent.riderCancelled, once: 't1'),
        isFalse,
      );
      expect(TripAnnouncer.event(TripEvent.riderCancelled, once: 't2'), isTrue);
    });

    test('the 4 device issues only with Announce device issues on, the same '
        'one not again within a minute', () {
      var now = DateTime(2026, 12, 30, 18);
      TripAnnouncer.debugClock = () => now;
      for (final i in DeviceIssue.values) {
        expect(TripAnnouncer.device(i, percent: 25), isTrue);
      }
      expect(TripAnnouncer.device(DeviceIssue.gpsLost), isFalse);
      now = now.add(const Duration(seconds: 61));
      expect(TripAnnouncer.device(DeviceIssue.gpsLost), isTrue);
      SoundSettings.choose('sound', 'deviceIssues', false);
      now = now.add(const Duration(minutes: 5));
      expect(TripAnnouncer.device(DeviceIssue.noInternet), isFalse);
    });

    test('the words in the app language', () {
      TripAnnouncer.debugSaid = null;
      for (final lang in const ['sv', 'fr', 'en']) {
        DriverAppTexts.language = lang;
        expect(tr.soundSayBattery(15), contains('15'));
        expect(tr.soundSayNewRequest, isNotEmpty);
      }
    });

    test('navigation: each turn at 600 m and again at 100 m, only with Voice '
        'navigation on; 1 minute left; arrived', () {
      const at = GeoPoint(59.33, 18.06);
      const turn = RouteInstruction(
        type: RouteManeuverType.turn,
        modifier: 'right',
        text: 'Turn right',
        distanceMeters: 300,
        maneuverLocation: at,
      );
      const arrive = RouteInstruction(
        type: RouteManeuverType.arrive,
        modifier: '',
        text: 'Arrive',
        distanceMeters: 0,
        maneuverLocation: at,
      );
      const route = RoadRoute(
        points: [at, at],
        distanceMeters: 6000,
        durationSeconds: 600,
      );
      RouteProgress p(
        int i,
        RouteInstruction? next,
        double toTurn,
        double left,
      ) => RouteProgress(
        closestIndex: 0,
        distanceFromRouteMeters: 0,
        remainingMeters: left,
        instructionIndex: i,
        nextInstruction: next,
        distanceToManeuverMeters: toTurn,
        offRoute: false,
      );
      // As the controller builds it for a turn (livePrimary and the cue).
      const banner = NavigationBanner(
        primary: 'Turn right in 300 m',
        instruction: 'Turn right',
        distanceLabel: '300 m',
      );
      final voice = NavigationVoice();
      void go(RouteProgress progress) => voice.update(
        stage: ActiveRideStage.onTrip,
        progress: progress,
        banner: banner,
        route: route,
      );
      go(p(1, turn, 900, 5000));
      expect(said, isEmpty, reason: 'off by default (owner Q7)');
      SoundSettings.choose('sound', 'voiceNavigation', true);
      go(p(1, turn, 900, 5000));
      expect(said, isEmpty, reason: 'still far');
      // Owner ~18:26 UTC 30 Dec: "before like 600 meters. And repeat
      // before 100 meters."
      go(p(1, turn, 601, 4700));
      expect(said, isEmpty, reason: 'not before 600 m');
      go(p(1, turn, 600, 4600));
      expect(said, [
        'nav:Turn right in 600 metres',
      ], reason: 'the 600 m call, the unit in full (owner V2 a)');
      go(p(1, turn, 450, 4500));
      go(p(1, turn, 101, 4300));
      expect(said, hasLength(1), reason: 'nothing between the two calls');
      go(p(1, turn, 100, 4300));
      expect(said, hasLength(2), reason: 'the 100 m call');
      expect(said.last, 'nav:Turn right in 100 metres');
      go(p(1, turn, 60, 4260));
      go(p(1, turn, 5, 4205));
      expect(said, hasLength(2), reason: 'each call once per turn');
      // A short street: the next turn is already closer than 600 m, so
      // only the 100 m call.
      go(p(3, turn, 350, 3900));
      go(p(3, turn, 200, 3750));
      expect(said, hasLength(2), reason: 'no 600 m call on a short street');
      go(p(3, turn, 90, 3640));
      expect(said, hasLength(3));
      go(p(3, turn, 30, 3580));
      expect(said, hasLength(3));
      // Far, then straight to under 100 m (a GPS gap): one near call.
      go(p(4, turn, 900, 3500));
      go(p(4, turn, 80, 2680));
      expect(said, hasLength(4));
      go(p(4, turn, 20, 2620));
      expect(said, hasLength(4));
      // A turn first seen under 100 m is said at once.
      go(p(5, turn, 40, 2500));
      expect(said, hasLength(5));
      go(p(2, arrive, 400, 400));
      expect(said.last, 'event:oneMinute');
      go(p(2, arrive, 300, 300));
      expect(said.where((s) => s == 'event:oneMinute'), hasLength(1));
      go(p(2, arrive, 10, 10));
      expect(said.last, 'event:arrived');
      go(p(2, arrive, 5, 5));
      expect(said.where((s) => s == 'event:arrived'), hasLength(1));
    });
  });

  group('the spoken words (owner V2, ~19:15 UTC 30 Dec)', () {
    const at = GeoPoint(59.33, 18.06);
    const turn = RouteInstruction(
      type: RouteManeuverType.turn,
      modifier: 'right',
      text: 'Turn right',
      distanceMeters: 600,
      maneuverLocation: at,
    );
    const arrive = RouteInstruction(
      type: RouteManeuverType.arrive,
      modifier: '',
      text: 'Arrive',
      distanceMeters: 600,
      maneuverLocation: at,
    );
    String say(String primary, String? cue, RouteInstruction next, double m) =>
        NavigationVoice.spokenWords(
          NavigationBanner(
            primary: primary,
            instruction: cue,
            distanceLabel: '',
          ),
          next,
          m,
        );

    for (final (lang, turn600, turn100, pickup600, now) in const [
      (
        'fr',
        'Tournez à droite dans 600 mètres',
        'Tournez à droite dans 100 mètres',
        'Lieu de prise en charge dans 600 mètres',
        'Prise en charge juste devant',
      ),
      (
        'sv',
        'Sväng höger om 600 meter',
        'Sväng höger om 100 meter',
        'Upphämtning om 600 meter',
        null,
      ),
      (
        'en',
        'Turn right in 600 metres',
        'Turn right in 100 metres',
        'Pickup in 600 metres',
        null,
      ),
    ]) {
      test('$lang: the unit in full, the last step with its distance', () {
        DriverAppTexts.language = lang;
        final right = tr.navTurnRight;
        // a) the unit in full in speech; the screen keeps "m".
        expect(say(tr.navActionIn(right, '597 m'), right, turn, 597), turn600);
        expect(say(tr.navActionIn(right, '98 m'), right, turn, 98), turn100);
        // c) the last step at 600 m: the point and its distance.
        if (lang == 'fr') {
          expect(say(tr.pickup, null, arrive, 600), pickup600);
          expect(
            say(tr.dropOff, null, arrive, 600),
            'Destination dans 600 mètres',
          );
          // Under 25 m: the banner's own words.
          expect(say(tr.navPickupAhead, null, arrive, 10), now);
          expect(say(tr.navDropOffAhead, null, arrive, 10), tr.navDropOffAhead);
        }
        expect(
          say(tr.pickup, null, arrive, 600),
          tr.navActionIn(tr.pickup, tr.soundSayMeters('600')),
        );
        // A roundabout has no distance on its banner; en says "At the
        // roundabout" (owner ~19:25 UTC 30 Dec), the screen keeps its words.
        final round = tr.navRoundaboutTakeExit('2');
        expect(
          NavigationVoice.spokenWords(
            NavigationBanner(
              primary: round,
              instruction: round,
              distanceLabel: '',
              exitNumber: '2',
            ),
            turn,
            300,
          ),
          {
            'fr': 'Au rond-point, prenez la sortie 2',
            'sv': 'Ta avfart 2 i rondellen',
            'en': 'At the roundabout, take exit 2',
          }[lang],
        );
        if (lang == 'en') expect(round, 'At roundabout, take exit 2');
        // From 1 km: kilometres in full.
        expect(
          NavigationVoice.spokenDistance(1240),
          tr.soundSayKilometers(lang == 'en' ? '1.2' : '1,2'),
        );
        expect(NavigationVoice.spokenDistance(42), tr.soundSayMeters('40'));
      });
    }

    test('b) a rider message is read after "Message du passager :"', () async {
      DriverAppTexts.language = 'fr';
      await ChatMessageAlert.forMessage(
        'Je suis devant',
        sound: false,
        readAloudDefault: true,
      );
      await pumpEventQueue();
      expect(engine.said.single.text, 'Message du passager : Je suis devant');
      DriverAppTexts.language = 'sv';
      await ChatMessageAlert.forMessage(
        'Jag står utanför',
        sound: false,
        readAloudDefault: true,
      );
      await pumpEventQueue();
      expect(
        engine.said.last.text,
        'Meddelande från resenären: Jag står utanför',
      );
    });
  });

  group('flash and torch', () {
    test('off: nothing blinks', () {
      expect(FlashAlert.blink(), isFalse);
      expect(FlashAlert.lit.value, isFalse);
    });

    testWidgets('3 blinks, 180 ms on / 180 ms off, the torch with each', (
      t,
    ) async {
      final torch = FakeTorch();
      FlashAlert.torch = torch;
      SoundSettings.choose('accessibility', 'flash', true);
      final seen = <bool>[];
      void note() => seen.add(FlashAlert.lit.value);
      FlashAlert.lit.addListener(note);
      addTearDown(() => FlashAlert.lit.removeListener(note));
      expect(FlashAlert.blink(), isTrue);
      expect(FlashAlert.blink(), isFalse, reason: 'the same blink');
      await t.pump();
      expect(FlashAlert.lit.value, isTrue);
      await t.pump(const Duration(milliseconds: 179));
      expect(FlashAlert.lit.value, isTrue);
      await t.pump(const Duration(milliseconds: 2));
      expect(FlashAlert.lit.value, isFalse);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(seen, [true, false, true, false, true, false]);
      expect(torch.log, ['on', 'off', 'on', 'off', 'on', 'off']);
      expect(FlashAlert.blink(), isTrue, reason: 'the next request');
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    });

    for (final busy in [false, true]) {
      testWidgets('no torch, or the camera busy ($busy): the screen still '
          'blinks, no error', (t) async {
        final torch = busy ? FakeTorch(busy: true) : FakeTorch(has: false);
        FlashAlert.torch = torch;
        SoundSettings.choose('accessibility', 'flash', true);
        var blinks = 0;
        void count() {
          if (FlashAlert.lit.value) blinks++;
        }

        FlashAlert.lit.addListener(count);
        addTearDown(() => FlashAlert.lit.removeListener(count));
        FlashAlert.blink();
        for (var i = 0; i < 20; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(blinks, 3);
        expect(torch.log.where((l) => l == 'on'), isEmpty);
      });
    }
  });

  group('low battery', () {
    late FakeBattery battery;
    late LowBatteryWatch watch;
    late List<String> said;
    setUp(() {
      battery = FakeBattery();
      watch = LowBatteryWatch(reader: battery);
      said = [];
      TripAnnouncer.debugSaid = said.add;
    });

    test('25 % then 15 %, X until the next level, said once each', () async {
      await watch.check();
      expect(watch.banner, isNull);
      battery.percent = 25;
      await watch.check();
      expect(watch.banner, 25);
      expect(said, ['device:battery']);
      watch.close();
      expect(watch.banner, isNull);
      battery.percent = 20;
      await watch.check();
      expect(watch.banner, isNull, reason: 'closed until the next level');
      battery.percent = 15;
      await watch.check();
      expect(watch.banner, 15);
      expect(said, ['device:battery', 'device:battery']);
      battery.percent = 12;
      await watch.check();
      expect(watch.banner, 12);
      expect(said, hasLength(2));
    });

    test('5 %: the RED last warning, said once, X until it charges', () async {
      battery.percent = 15;
      await watch.check();
      expect(watch.banner, 15);
      expect(watch.critical, isFalse);
      watch.close();
      battery.percent = 6;
      await watch.check();
      expect(watch.banner, isNull, reason: 'closed until the next level');
      battery.percent = 5;
      await watch.check();
      expect(watch.banner, 5);
      expect(watch.critical, isTrue);
      expect(said, ['device:battery', 'device:battery']);
      battery.percent = 3;
      await watch.check();
      expect(watch.banner, 3);
      expect(said, hasLength(2), reason: 'once per level');
      watch.close();
      expect(watch.banner, isNull);
      expect(watch.critical, isFalse);
      battery.percent = 2;
      await watch.check();
      expect(watch.banner, isNull, reason: 'no level after the last');
      battery.plugged = true;
      battery.percent = 4;
      await watch.check();
      expect(watch.banner, isNull, reason: 'nothing while charging');
      expect(said, hasLength(2));
    });

    test('not while charging; all again once above the first level', () async {
      battery
        ..percent = 20
        ..plugged = true;
      await watch.check();
      expect(watch.banner, isNull);
      expect(said, isEmpty);
      battery.plugged = false;
      await watch.check();
      expect(watch.banner, 20);
      watch.close();
      battery.percent = 40;
      await watch.check();
      battery.percent = 24;
      await watch.check();
      expect(watch.banner, 24);
      expect(said, hasLength(2));
    });

    test('the banner shows with the voice off', () async {
      SoundSettings.choose('sound', 'deviceIssues', false);
      TripAnnouncer.debugSaid = null;
      battery.percent = 10;
      await watch.check();
      expect(watch.banner, 10);
      await pumpEventQueue();
      expect(engine.said, isEmpty);
    });
  });

  group('volume and Always play on the sounds', () {
    test('the offer sound plays at the volume, with the alarm context while '
        'Always play is on; off = today\'s (then the default once)', () async {
      final audio = _Audio();
      final player = AudioRadarSound(create: () => audio);
      SoundSettings.acceptConfig({'volume': .6});
      await player.startLoop();
      expect(audio.plays.last.$1, .6);
      expect(audio.plays.last.$2, same(AudioRadarSound.alwaysContext));
      expect(
        AudioRadarSound.alwaysContext.android.usageType,
        AndroidUsageType.alarm,
      );
      expect(
        AudioRadarSound.alwaysContext.iOS.category,
        AVAudioSessionCategory.playback,
      );
      SoundSettings.choose('sound', 'alwaysPlayRequests', false);
      await player.startLoop();
      expect(audio.plays.last.$2, isNotNull, reason: 'back to the default');
      expect(audio.plays.last.$2, isNot(same(AudioRadarSound.alwaysContext)));
      await player.playOnce();
      expect(audio.plays.last.$2, isNull, reason: 'today\'s sound');
      await player.dispose();
    });

    test('the app tones play at the volume', () async {
      final audio = _Audio();
      final tones = AudioTonePlayer(create: () => audio);
      SoundSettings.choose('sound', 'generalVolume', .3);
      await tones.playOnce(AppTones.chatMessage);
      await tones.loop(AppTones.callRing);
      expect(audio.plays.map((p) => p.$1), [.3, .3]);
      await tones.dispose();
    });

    // CRITICAL C (release checker; owner ~01:40 UTC 31 Dec "Always ring,
    // at least 30% (Recommended)"): a ride must never be lost to a
    // General volume of 0.
    test('C: volume 0, the offer sound still plays at 0.30 (loop and Test '
        'alerts); above 0.30 it follows the slider', () async {
      final audio = _Audio();
      final player = AudioRadarSound(create: () => audio);
      SoundSettings.choose('sound', 'generalVolume', 0.0);
      await player.startLoop();
      await player.playOnce();
      await player.playOnce(id: 'sonar');
      expect(audio.plays.map((p) => p.$1), [.3, .3, .3]);
      SoundSettings.choose('sound', 'generalVolume', .8);
      await player.startLoop();
      expect(audio.plays.last.$1, .8);
      await player.dispose();
    });

    test('C: volume 0, the incoming call still rings at 0.30; the notice '
        'tones follow the slider', () async {
      final audio = _Audio();
      final tones = AudioTonePlayer(create: () => audio);
      SoundSettings.choose('sound', 'generalVolume', 0.0);
      await tones.loop(AppTones.callRing);
      await tones.playOnce(AppTones.chatMessage);
      expect(audio.plays.map((p) => p.$1), [.3, 0.0]);
      await tones.dispose();
    });

    test('C: a General volume saved before this version (no own mark) is '
        'not the driver\'s choice: the start value', () async {
      final repo = SettingsRepository();
      for (final old in [0, 0.0, .9, .35]) {
        await repo.save('sound', {'generalVolume': old});
        await SoundSettings.restore(repository: repo);
        expect(SoundSettings.volume.value, .7, reason: 'old saved $old');
      }
      // Moved in this version: his choice, 0 included.
      SoundSettings.choose('sound', 'generalVolume', 0.0);
      await repo.save(
        'sound',
        SoundSettings.shown('sound')
          ..[SoundSettings.ownKey] = ['generalVolume'],
      );
      await SoundSettings.restore(repository: repo);
      expect(SoundSettings.volume.value, 0.0);
    });

    test('Test alerts plays the offer sound once', () async {
      var played = 0;
      RadarOfferSound.debugTest = () => played++;
      addTearDown(() => RadarOfferSound.debugTest = null);
      await RadarOfferSound.playTest();
      expect(played, 1);
    });
  });
}
