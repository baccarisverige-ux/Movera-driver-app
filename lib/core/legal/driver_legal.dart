import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One legal document (`LegalDocument`): title and text in sv / fr / en,
/// paragraphs separated by a blank line.
class LegalDocument {
  const LegalDocument({required this.title, required this.text});

  factory LegalDocument.fromJson(Map<String, dynamic> json) => LegalDocument(
    title: _languages(json['title']),
    text: _languages(json['text']),
  );

  final Map<String, String> title;
  final Map<String, String> text;

  /// The title in [language], else English, else any.
  String titleIn(String language) => _pick(title, language);

  /// The text in [language], else English, else any.
  String textIn(String language) => _pick(text, language);

  /// The paragraphs of [textIn] ("\n\n" between them).
  List<String> paragraphsIn(String language) => [
    for (final part in textIn(language).split(RegExp(r'\n\s*\n')))
      if (part.trim().isNotEmpty) part.trim(),
  ];

  Map<String, dynamic> toJson() => {'title': title, 'text': text};

  static Map<String, String> _languages(Object? raw) => {
    if (raw is Map)
      for (final entry in raw.entries)
        if (entry.key is String && entry.value is String)
          entry.key as String: entry.value as String,
  };

  static String _pick(Map<String, String> values, String language) =>
      values[language] ?? values['en'] ?? values.values.firstOrNull ?? '';
}

/// Contract v0.18.5 `LegalTexts` (`GET /legal/{country}`).
class LegalTexts {
  const LegalTexts({
    required this.country,
    required this.version,
    required this.reaccept,
    required this.terms,
    required this.privacy,
    this.source = 'default',
    this.reacceptFrom,
    this.company = const {},
  });

  factory LegalTexts.fromJson(Map<String, dynamic> json) => LegalTexts(
    country: (json['country'] as String? ?? '').toUpperCase(),
    version: (json['version'] as num?)?.toInt() ?? 0,
    source: json['source'] as String? ?? 'default',
    reaccept: json['reaccept'] == true,
    reacceptFrom: (json['reacceptFrom'] as num?)?.toInt(),
    terms: LegalDocument.fromJson(
      Map<String, dynamic>.from(json['terms'] as Map? ?? const {}),
    ),
    privacy: LegalDocument.fromJson(
      Map<String, dynamic>.from(json['privacy'] as Map? ?? const {}),
    ),
    company: {
      for (final e in (json['company'] as Map? ?? const {}).entries)
        if (e.value is String) '${e.key}': e.value as String,
    },
  );

  final String country;

  /// 0 = Movera's draft texts (nothing published by the admin).
  final int version;
  final String source;

  /// The live version asks everyone to accept it again.
  final bool reaccept;

  /// Contract v0.18.5 (df2cc45) `legal.accept`: the newest version
  /// published with reaccept on, or null. A person must have accepted it
  /// or any later version (accepting v3 covers v2); a later publish
  /// without reaccept never lets off someone who did not accept it.
  final int? reacceptFrom;
  final LegalDocument terms;
  final LegalDocument privacy;

  /// v0.18.14 `LegalCompany` from admin Content › Legal (companyName,
  /// orgNumber, address, supportEmail, supportPhone): "Need help?" (BQ-V14).
  final Map<String, String> company;

  Map<String, dynamic> toJson() => {
    'country': country,
    'version': version,
    'source': source,
    'reaccept': reaccept,
    'reacceptFrom': reacceptFrom,
    'terms': terms.toJson(),
    'privacy': privacy.toJson(),
    'company': company,
  };
}

/// The terms box of the sign-in page: exactly the country and version the
/// person could open there when it was ticked. [driverId] once the account
/// is known (null between the sign-in and the first profile read).
class TermsTick {
  const TermsTick({
    required this.country,
    required this.version,
    this.driverId,
  });

  static TermsTick? fromJson(Object? json) {
    if (json is! Map) return null;
    final country = json['country'];
    final version = json['version'];
    final driverId = json['driverId'];
    if (country is! String || version is! num) return null;
    return TermsTick(
      country: country,
      version: version.toInt(),
      driverId: driverId is String ? driverId : null,
    );
  }

  final String country;
  final int version;
  final String? driverId;

  TermsTick of(String driverId) =>
      TermsTick(country: country, version: version, driverId: driverId);

  Map<String, dynamic> toJson() => {
    'country': country,
    'version': version,
    if (driverId != null) 'driverId': driverId,
  };
}

/// Where the last answers and the accepted versions are kept on the phone
/// (`legal.read`: "keep the last answer offline").
abstract class DriverLegalCache {
  Future<Map<String, dynamic>?> read();
  Future<void> write(Map<String, dynamic> state);
}

class PrefsDriverLegalCache implements DriverLegalCache {
  const PrefsDriverLegalCache();

  static const key = 'movera_driver_legal_v1';

  @override
  Future<Map<String, dynamic>?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  }

  @override
  Future<void> write(Map<String, dynamic> state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(state));
  }
}

class MemoryDriverLegalCache implements DriverLegalCache {
  Map<String, dynamic>? state;

  @override
  Future<Map<String, dynamic>?> read() async => state;

  @override
  Future<void> write(Map<String, dynamic> state) async {
    this.state = jsonDecode(jsonEncode(state)) as Map<String, dynamic>;
  }
}

/// Contract v0.18.5 `legal` (owner G1-B2 "Real texts from admin
/// (Recommended)"): the terms of use and the privacy policy of the driver's
/// country (SE or FR), read with no token from `GET /legal/{country}` on
/// app start and when the app comes back, kept for offline use. A version
/// published with `reaccept` is shown at the next app start (never during
/// a trip) until the driver accepts it (`POST /account/legal/accept`);
/// until then the server refuses going online (`terms_not_accepted`).
class DriverLegal extends ChangeNotifier {
  DriverLegal({
    ApiClient? api,
    DriverLegalCache? cache,
    DateTime Function()? now,
  }) : _api = api,
       _cache = cache ?? const PrefsDriverLegalCache(),
       _now = now ?? DateTime.now;

  final DateTime Function() _now;

  /// The app's legal texts (main.dart gives the live build its API).
  static DriverLegal instance = DriverLegal();

  static const countries = <String>['SE', 'FR'];
  static const acceptPath = '/api/v1/account/legal/accept';
  static String pathOf(String country) =>
      '/api/v1/legal/${Uri.encodeComponent(country)}';

  ApiClient? _api;
  final DriverLegalCache _cache;
  final Map<String, LegalTexts> _texts = {};
  final Map<String, int> _accepted = {};
  final Map<String, Future<LegalTexts?>> _inFlight = {};
  String _country = 'SE';
  bool _asked = false;
  bool _failed = false;

  /// The tick of the last sign-in the server has not taken yet.
  TermsTick? _tick;
  bool _sendingTick = false;

  /// The signed-in driver (`Driver.driverId`); null before sign-in and
  /// after sign-out. Checker blocker 1: nothing is asked without one.
  String? _driverId;

  /// The server refused going online with `terms_not_accepted`: the
  /// screen shows whatever this phone remembers (checker HIGH 2).
  bool _forced = false;

  /// This app run already decided whether to ask at start.
  bool _startChecked = false;

  String? get driverId => _driverId;

  /// Acceptances are kept per driver and country, so a second account on
  /// the same phone is asked on its own (checker HIGH 2).
  String _acceptKey(String country) => '${_driverId ?? ''}|$country';

  /// A live build talks to the server; the demo has none.
  bool get live => _api != null;

  set api(ApiClient? api) => _api = api;

  /// The country whose texts the app shows: the start country before
  /// sign-in, the account's after (`legal.apps`).
  String get country => _country;

  /// The texts of [country], or null before the first answer.
  LegalTexts? get current => _texts[_country];

  /// The last read failed and nothing is kept: the page says so.
  bool get failed => _failed && current == null;

  /// The live version must be accepted (it asks for it and this phone has
  /// not accepted it).
  bool get due {
    final texts = current;
    if (_driverId == null || texts == null) return false;
    // `legal.accept`: reacceptFrom decides, not the live version's own
    // reaccept flag (v2 with reaccept, then v3 without: v2 still counts).
    final from = texts.reacceptFrom;
    if (from == null || from <= 0) return false;
    // Ticked at this sign-in and on its way: not asked for twice.
    final tick = _tick;
    if (tick != null &&
        tick.driverId == _driverId &&
        tick.country == texts.country &&
        tick.version >= from) {
      return false;
    }
    return (_accepted[_acceptKey(texts.country)] ?? -1) < from;
  }

  /// What a tick on the sign-in page stands for now; null when no published
  /// texts are known (version 0 = Movera's drafts, nothing to record).
  TermsTick? get tickable {
    final texts = current;
    if (texts == null || texts.version < 1) return null;
    return TermsTick(country: texts.country, version: texts.version);
  }

  /// A sign-in succeeded with [tick] (null: none, as with Face ID). Kept on
  /// the phone and sent when the account is known ([useAccount]).
  Future<void> signedInWith(TermsTick? tick) async {
    if (tick == null) {
      // One without an account belongs to an earlier sign-in.
      if (_tick == null || _tick!.driverId != null) return;
    }
    _tick = tick;
    await _save();
  }

  /// The tick goes to this account only; another account's is dropped.
  void _tickFor(String driverId) {
    final tick = _tick;
    if (tick == null || tick.driverId == driverId) return;
    _tick = tick.driverId == null ? tick.of(driverId) : null;
    unawaited(_save());
  }

  /// Sends the kept tick, never twice at the same time. No answer or a
  /// server fault keeps it: the next profile read, text read or resume
  /// tries again. A version that is no longer live can never be taken: it
  /// is dropped and the newer one is never sent for it. Not valid as it is
  /// (400): the same answer every time, so it is dropped too.
  Future<void> _sendTick() async {
    final tick = _tick;
    final api = _api;
    if (tick == null || api == null || _sendingTick) return;
    if (_driverId == null || tick.driverId != _driverId) return;
    final key = _acceptKey(tick.country);
    if ((_accepted[key] ?? -1) >= tick.version) {
      _tick = null;
      await _save();
      return;
    }
    _sendingTick = true;
    var notLive = false;
    try {
      await api.post(
        acceptPath,
        body: {'country': tick.country, 'version': tick.version},
      );
      if (_driverId == tick.driverId) _accepted[key] = tick.version;
      if (identical(_tick, tick)) _tick = null;
    } on ApiError catch (error) {
      DriverLog.warn('legal.tick_failed: ${error.detail}');
      notLive = error.detail == 'terms_version_not_current';
      final dropped = notLive || error.statusCode == 400;
      if (dropped && identical(_tick, tick)) _tick = null;
    } catch (error) {
      DriverLog.warn('legal.tick_failed: ${error.runtimeType}');
    } finally {
      _sendingTick = false;
    }
    await _save();
    if (notLive) {
      await refresh();
      _startChecked = false;
      _checkAtStart();
    }
    notifyListeners();
  }

  /// The terms screen shows: only for a signed-in driver (never on the
  /// sign-in screen: "I accept" needs his token), due at this app start,
  /// or after the server refused going online for it. The gate never
  /// shows it during a trip.
  bool get screenWanted {
    final texts = current;
    if (_driverId == null || texts == null) return false;
    return _forced || (_asked && due);
  }

  /// Kept answers and accepted versions.
  Future<void> restore() async {
    try {
      final state = await _cache.read();
      final texts = state?['texts'];
      if (texts is Map) {
        for (final entry in texts.entries) {
          if (entry.value is Map) {
            _texts[entry.key as String] = LegalTexts.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            );
          }
        }
      }
      _tick ??= TermsTick.fromJson(state?['tick']);
      final accepted = state?['accepted'];
      if (accepted is Map) {
        for (final entry in accepted.entries) {
          if (entry.value is num) {
            _accepted[entry.key as String] = (entry.value as num).toInt();
          }
        }
      }
    } catch (error) {
      DriverLog.warn('legal.cache_read_failed: ${error.runtimeType}');
    }
    notifyListeners();
  }

  /// Picks the country to show ([countries] only; others keep Sweden's).
  void useCountry(String? country) {
    final code = country?.trim().toUpperCase();
    if (code == null || !countries.contains(code) || code == _country) return;
    _country = code;
    notifyListeners();
  }

  /// The account's country after sign-in (`legal.apps`): its texts are
  /// read when it differs from the one shown.
  void useAccountCountry(String? country) {
    final before = _country;
    useCountry(country);
    if (_country != before && live) unawaited(refresh());
  }

  /// The signed-in account (`GET /driver/profile`): its driver and
  /// country. The first time this run that the texts and the driver are
  /// both known, a due version is asked for (the "app start" check).
  void useAccount({required String driverId, String? country}) {
    if (driverId.isEmpty) return;
    final changed = _driverId != driverId;
    _driverId = driverId;
    if (changed) {
      _startChecked = false;
      _asked = false;
      _forced = false;
    }
    _tickFor(driverId);
    useAccountCountry(country);
    _checkAtStart();
    notifyListeners();
    unawaited(_sendTick());
  }

  /// Sign-out (own or ended by Movera): this driver's acceptances leave
  /// the phone and nothing is asked until the next sign-in.
  Future<void> signedOut() async {
    final id = _driverId;
    _driverId = null;
    _asked = false;
    _forced = false;
    _startChecked = false;
    // A tick whose account was never known is nobody's now.
    final loose = _tick != null && _tick!.driverId == null;
    if (loose) _tick = null;
    if (id != null) {
      _accepted.removeWhere((key, _) => key.startsWith('$id|'));
    }
    if (id != null || loose) await _save();
    notifyListeners();
  }

  void _checkAtStart() {
    if (_startChecked || _driverId == null || current == null) return;
    _startChecked = true;
    if (due) _asked = true;
  }

  /// App start: the kept answer, then the server's; a due version is
  /// asked for at this start.
  Future<void> start({String? country}) async {
    useCountry(country);
    await restore();
    await refresh();
    _checkAtStart();
    notifyListeners();
  }

  /// G27: a resume reads the texts again only after this long; a changed
  /// country and a refused go-online (`terms_not_accepted`) still read at
  /// once.
  static const resumeAfter = Duration(seconds: 60);

  /// When each country's texts were last read (answered).
  final Map<String, DateTime> _readAt = {};

  /// G27: [refresh] unless the shown country's texts were read in the last
  /// [resumeAfter] (a failed read does not count).
  Future<LegalTexts?> refreshIfStale() {
    final read = _readAt[_country];
    if (read != null && _now().difference(read) < resumeAfter) {
      return Future<LegalTexts?>.value(current);
    }
    return refresh();
  }

  /// `GET /legal/{country}` (no token). Concurrent calls share one.
  Future<LegalTexts?> refresh() {
    final country = _country;
    return _inFlight[country] ??= _fetch(country).whenComplete(() {
      // A block body: returning the removed future would make this wait
      // for itself.
      _inFlight.remove(country);
    });
  }

  Future<LegalTexts?> _fetch(String country) async {
    final api = _api;
    if (api == null) return null;
    try {
      final answer = await api.get(pathOf(country), authenticated: false);
      final texts = LegalTexts.fromJson(answer);
      _texts[country] = texts;
      _readAt[country] = _now();
      _failed = false;
      _checkAtStart();
      notifyListeners();
      await _save();
      unawaited(_sendTick());
      return texts;
    } catch (error) {
      DriverLog.warn('legal.fetch_failed: ${_describe(error)}');
      _failed = true;
      notifyListeners();
      return null;
    }
  }

  /// A refused go-online (`terms_not_accepted`): ask again (not during a
  /// trip; the gate decides). Reads the live version first.
  Future<void> askAgain() async {
    await refresh();
    // The server knows better than this phone: forget the acceptance and
    // show the screen (checker HIGH 2).
    final texts = current;
    if (texts != null) _accepted.remove(_acceptKey(texts.country));
    _asked = true;
    _forced = _driverId != null;
    notifyListeners();
  }

  /// `POST /account/legal/accept { country, version }` with an
  /// Idempotency-Key. A version that is no longer live (409
  /// `terms_version_not_current`) reloads the texts and stays due.
  Future<bool> accept() async {
    final texts = current;
    final api = _api;
    // Checker blocker 1: never without a signed-in driver.
    if (texts == null || api == null || _driverId == null) return false;
    try {
      await api.post(
        acceptPath,
        body: {'country': texts.country, 'version': texts.version},
      );
      _accepted[_acceptKey(texts.country)] = texts.version;
      _asked = false;
      _forced = false;
      notifyListeners();
      await _save();
      return true;
    } on ApiError catch (error) {
      DriverLog.warn('legal.accept_failed: ${error.detail}');
      if (error.detail == 'terms_version_not_current') await refresh();
      return false;
    } catch (error) {
      DriverLog.warn('legal.accept_failed: ${error.runtimeType}');
      return false;
    }
  }

  Future<void> _save() async {
    try {
      await _cache.write({
        'texts': {
          for (final entry in _texts.entries) entry.key: entry.value.toJson(),
        },
        'accepted': _accepted,
        if (_tick case final tick?) 'tick': tick.toJson(),
      });
    } catch (error) {
      DriverLog.warn('legal.cache_write_failed: ${error.runtimeType}');
    }
  }

  static String _describe(Object error) =>
      error is ApiError ? error.detail : '${error.runtimeType}';

  @visibleForTesting
  void reset() {
    _texts.clear();
    _readAt.clear();
    _accepted.clear();
    _inFlight.clear();
    _tick = null;
    _sendingTick = false;
    _country = 'SE';
    _asked = false;
    _failed = false;
    _forced = false;
    _startChecked = false;
    _driverId = null;
    _api = null;
    notifyListeners();
  }
}
