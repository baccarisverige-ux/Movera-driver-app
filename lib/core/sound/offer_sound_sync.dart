import 'package:flutter/foundation.dart';
import 'package:movera/core/settings/server_settings_sync.dart';
import 'package:movera/core/settings/settings_repository.dart';
import 'package:movera/core/sound/offer_sounds.dart';
import 'package:movera/core/sound/sound_settings.dart';

/// Contract 0.18.346 (the Fable's order ~20:30 UTC 30 Dec): the driver's
/// offer sound is kept on the server too (`DriverPreferences.offerSoundId`,
/// PUT /driver/preferences), so the offer push rings with it and a new
/// sign-in or a new phone gets it back.
///
/// - Sent only when GET /driver/config carries
///   `driverSound.offerSoundStart` ([serverKnows]): an older server refuses
///   the key; the choice then stays on the phone and plays in the app.
/// - A send that fails is kept ([section], on the phone) and sent again
///   ([flush]: each config, each sign-in). The picker never waits for it
///   (RULE NO BLOCK).
/// - After a sign-in the server's choice is read back ([signedIn]).
abstract final class OfferSoundSync {
  /// The unsent choice, on the phone: `{id}` (null = back to start).
  /// Not a kept device setting: a sign-out forgets it.
  static const String section = 'offerSoundUnsent';

  /// Fable check F1: `{readBack, sent}`. The server marks "this app has
  /// the picker" when a PUT carries offerSoundId, so the phone sends its
  /// own choice once (null = none) after it read the server's back.
  /// Not a kept device setting: a sign-out forgets it.
  static const String onceSection = 'offerSoundSent';

  /// GET /driver/config has `driverSound.offerSoundStart`.
  static bool serverKnows = false;

  static ServerSettingsSync? get _server {
    final remote = SettingsRepository.remote;
    return remote is ServerSettingsSync ? remote : null;
  }

  static Future<void> _queue = Future<void>.value();

  /// Runs [op] after the ones before it; never throws.
  static Future<void> _then(Future<void> Function() op) {
    // A failure keeps the choice on the phone; the next try sends it.
    final next = _queue.then((_) => op()).catchError((Object _) {});
    return _queue = next;
  }

  /// The driver picked [id] (null = back to the start sound): kept on the
  /// phone to send, then sent when the server can take it. Never waited
  /// for (RULE NO BLOCK).
  static Future<void> chosen(String? id, {SettingsRepository? repository}) {
    final debug = debugChosen;
    if (debug != null) {
      debug(id);
      return Future<void>.value();
    }
    return _then(() async {
      await (repository ?? SettingsRepository()).save(section, {'id': id});
      await send(repository);
    });
  }

  /// Widget tests see the picker's sends here.
  @visibleForTesting
  static void Function(String? id)? debugChosen;

  /// Sends a kept choice again (a new config, a sign-in).
  static Future<void> flush({SettingsRepository? repository}) =>
      _then(() => send(repository));

  /// Sends the kept choice, when there is one and the server can take it.
  static Future<void> send(SettingsRepository? repository) async {
    final server = _server;
    if (server == null || !serverKnows) return;
    final repo = repository ?? SettingsRepository();
    final kept = await repo.readOnPhone(section);
    final once = await repo.readOnPhone(onceSection);
    final String? id;
    if (kept.containsKey('id')) {
      id = kept['id'] as String?;
    } else if (once['readBack'] == true && once['sent'] != true) {
      // Never sent yet: the own choice once, so the server knows this app
      // has the picker (never before the read-back: it would hide another
      // phone's choice).
      id = _own(await repo.readOnPhone('sound'));
    } else {
      return;
    }
    final categories = await repo.readOnPhone(
      ServerSettingsSync.categoriesSection,
    );
    if (await server.saveOfferSound(
      id,
      ServerSettingsSync.offFromSelected(categories['selected']),
    )) {
      if (kept.isNotEmpty) await repo.save(section, const <String, dynamic>{});
      await repo.save(onceSection, {...once, 'sent': true});
    }
  }

  /// The driver's own offer sound in [sound] (the sound section); null =
  /// none (the start sound).
  static String? _own(Map<String, dynamic> sound) {
    final own = sound[SoundSettings.ownKey];
    final id = sound['offerSound'];
    return own is List && own.contains('offerSound') && OfferSounds.isKnown(id)
        ? id as String
        : null;
  }

  /// After a sign-in (and at start): a kept choice is sent; else the
  /// server's choice becomes the phone's (none saved = the start sound).
  static Future<void> signedIn({SettingsRepository? repository}) =>
      _then(() async {
        final server = _server;
        if (server == null) return;
        final repo = repository ?? SettingsRepository();
        if ((await repo.readOnPhone(section)).containsKey('id')) {
          return send(repository);
        }
        final id = await server.readOfferSound();
        if (identical(id, ServerSettingsSync.absent)) return;
        final saved = await repo.readOnPhone('sound');
        await repo.save(
          'sound',
          SoundSettings.ownOfferSound(
            saved,
            OfferSounds.isKnown(id) ? id as String : null,
          ),
        );
        await SoundSettings.restore(repository: repo);
        final once = await repo.readOnPhone(onceSection);
        if (once['readBack'] != true) {
          await repo.save(onceSection, {...once, 'readBack': true});
        }
        await send(repository);
      });

  /// Tests: a fresh start.
  static void debugReset() {
    serverKnows = false;
    debugChosen = null;
    _queue = Future<void>.value();
  }
}
