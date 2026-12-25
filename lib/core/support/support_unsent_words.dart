import 'dart:convert';

import 'package:movera/core/storage/local_write_session.dart';
import 'package:movera/core/support/local_support_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SC-9: the words he wrote to support and has not sent, kept on the phone
/// per chat, as the rider app keeps them. They go when they are sent, when
/// he empties the field and at sign-out. One for each page: a page still
/// open after a sign-out writes nothing any more ([LocalWriteSession]).
///
/// Never an error to the page: without the phone's storage he writes and
/// sends as before.
class SupportUnsentWords {
  /// One JSON map, chat -> words.
  static const key = 'movera_driver_support_unsent';

  /// The writes go one after the other; null: none under way.
  static Future<void>? _pending;

  final int _generation = LocalWriteSession.generation;

  /// Waits for the writes under way (sign-out, before it clears).
  static Future<void> settle() async => _pending;

  /// The reply on ticket [id].
  static String ticket(String id) => 'ticket:$id';

  /// A new message on [topic] about [tripId].
  static String newMessage(String? topic, String? tripId) =>
      'new:${topic ?? '-'}:${tripId ?? '-'}';

  /// His changes in the message an older version kept on the phone.
  static String phoneDraft(SupportPhoneDraft draft) =>
      'phone:${draft.subject}\n${draft.text}';

  /// The words kept for [chat]; empty when none.
  Future<String> read(String chat) async {
    try {
      await _pending;
      LocalWriteSession.check(_generation);
      return _words(await SharedPreferences.getInstance())[chat] ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Keeps [words] for [chat]; empty words forget it.
  Future<void> write(String chat, String words) {
    final before = _pending;
    final done = before == null
        ? _write(chat, words)
        : before.then((_) => _write(chat, words));
    _pending = done;
    return done.whenComplete(() {
      if (identical(_pending, done)) _pending = null;
    });
  }

  Future<void> _write(String chat, String words) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      LocalWriteSession.check(_generation);
      final kept = _words(prefs);
      if (words.trim().isEmpty) {
        if (kept.remove(chat) == null) return;
      } else {
        if (kept[chat] == words) return;
        kept[chat] = words;
      }
      kept.isEmpty
          ? await prefs.remove(key)
          : await prefs.setString(key, jsonEncode(kept));
    } catch (_) {
      // Signed out meanwhile, or the phone could not save.
    }
  }

  static Map<String, String> _words(SharedPreferences prefs) {
    try {
      final kept = jsonDecode(prefs.getString(key) ?? '{}');
      return {
        if (kept is Map)
          for (final MapEntry(key: chat, value: words) in kept.entries)
            if (words is String) '$chat': words,
      };
    } on FormatException {
      return {}; // Words that cannot be read are no words.
    }
  }
}
