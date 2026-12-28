import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/contracts/server_clock.dart';
import 'package:movera/core/api/net_failure.dart';
import 'package:movera/core/api/client_os_version.dart';
import 'package:movera/core/logging/crash_reports.dart' show driverAppVersion;
import 'package:movera/core/logging/crash_breadcrumbs.dart';
import 'package:movera/core/logging/trace_log.dart';
import 'package:movera/core/auth/signed_out_notice.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/logging/driver_log.dart';
import 'package:movera/core/preview/preview_mode.dart';

/// JSON calls to the Movera API with the contract's headers
/// (`contract.json#headers`): `Authorization: Bearer`, `X-Api-Version`,
/// `X-Request-Id` on every request and an `Idempotency-Key` on every
/// POST and PATCH.
///
/// A 401 on a signed request refreshes the session once
/// (`POST /api/v1/auth/refresh`) and retries; a 400, 401 or 403 from the
/// refresh ends the session (tokens cleared, [onSessionExpired] called).
/// Error answers become an [ApiError]; so do no answer at all
/// ([ApiError.network]) and a late one ([ApiError.timeout]).
class ApiClient {
  /// Fable review 2026-12-02 (S1, contract.json#biometricSignIn.deviceHeader):
  /// the install id, set by BiometricSignIn. Sent as `X-Movera-Device` on the
  /// SMS and Apple / Google sign-in only, so the server keeps this phone's
  /// Face ID and ends the other phones'.
  static String? installId;

  static Map<String, String> installHeader(String path) {
    final id = installId;
    if (id == null) return const {};
    final bare = path.split('?').first;
    return bare.endsWith('/auth/otp/verify') || bare.endsWith('/auth/provider')
        ? {'X-Movera-Device': id}
        : const {};
  }

  /// Contract v0.18.202 (`X-Movera-Client`, movera-contracts#237): on iOS
  /// and Android every request names the app and the phone's system, e.g.
  /// `MoveraDriver/1.4.0 (iOS 26.1)`, so the server can say "iPhone" or
  /// "Android phone" in a signed-in-elsewhere notice. Built only from the
  /// platform and the app version: nothing personal. Null on the web.
  static String? moveraClient = clientHeaderValue(
    platform: MinAppVersion.platform,
    appVersion: driverAppVersion,
    osVersion: clientOsVersion(),
  );

  static Map<String, String> get clientHeader {
    final value = moveraClient;
    return value == null ? const {} : {'X-Movera-Client': value};
  }

  /// The header's value (contract form; at most 120 characters), or null.
  static String? clientHeaderValue({
    required String? platform,
    required String appVersion,
    required String? osVersion,
  }) {
    final system = switch (platform) {
      'ios' => 'iOS',
      'android' => 'Android',
      _ => null,
    };
    if (system == null) return null;
    final core = appVersion.trim().split('+').first;
    final version = RegExp(r'^\d+\.\d+\.\d+$').hasMatch(core) ? core : 'dev';
    final os = osVersion == null
        ? null
        : RegExp(r'\d+(\.\d+){0,2}').firstMatch(osVersion)?.group(0);
    final value = 'MoveraDriver/$version ($system${os == null ? '' : ' $os'})';
    return value.length <= 120 ? value : null;
  }

  ApiClient({
    required http.Client client,
    required Uri baseUri,
    required TokenStore tokens,
    Future<void> Function()? onSessionExpired,
    String Function()? requestId,
    String Function()? idempotencyKey,
    Duration timeout = requestTimeout,
    PreviewMode? preview,
  }) : _preview = preview ?? PreviewMode.current,
       _client = client,
       _base = baseUri,
       _tokens = tokens,
       _onSessionExpired = onSessionExpired,
       _requestId = requestId ?? randomKey,
       _idempotencyKey = idempotencyKey ?? randomKey,
       _timeout = timeout;

  /// `X-Api-Version` on every request: contract v0.5.
  static const apiVersion = '0.5';

  /// `X-Contract-Version` on every request (contract v0.18.8
  /// `arrivedWaiting.pin.compat`): without it the server skips the PIN.
  /// G30 (v0.18.76): `GET /driver/reminders` sends the line
  /// `email_not_verified` only to apps at 0.18.76 or later.
  static const contractVersion = '0.18.252';

  /// The longest a request waits for the server's answer.
  static const requestTimeout = Duration(seconds: 15);

  static const refreshPath = '/api/v1/auth/refresh';

  /// Job 21 (G14): the cause of a renewal dropped because the driver
  /// signed out while it was on its way.
  static const signedOutCause = 'signed_out';

  /// The code of the local 401 for a call made with `requireSession` and no
  /// readable session (the call is not sent).
  static const noSession = 'no_session';

  /// Contract v0.18.25 `previewSession`: in an admin preview no write
  /// leaves the app.
  final PreviewMode _preview;
  final http.Client _client;
  final Uri _base;
  final TokenStore _tokens;
  final Future<void> Function()? _onSessionExpired;

  /// Told on every signed-in call the server refuses with 403
  /// account_suspended. The caller still gets the error; nothing is retried.
  void Function()? onAccountSuspended;
  final String Function() _requestId;
  final String Function() _idempotencyKey;
  final Duration _timeout;
  Future<_Refresh>? _refreshInFlight;
  String? _expiredAccess;

  static final math.Random _random = math.Random.secure();

  /// 32 hex characters, for `X-Request-Id` and `Idempotency-Key`.
  static String randomKey() => List<String>.generate(
    32,
    (_) => _random.nextInt(16).toRadixString(16),
  ).join();

  /// Contract v0.15.0 `auth.slowStart.waitSeconds` (owner 2026-10-29,
  /// decision 1): a sleeping server (Render free plan) answers its first
  /// request after about 50 s, so the sign-in calls wait up to 60 s.
  static const signInTimeout = Duration(seconds: 60);

  /// `GET path`. [timeout] replaces [requestTimeout] for this call.
  Future<Map<String, dynamic>> get(
    String path, {
    bool authenticated = true,
    Duration? timeout,
  }) => _send('GET', path, authenticated: authenticated, timeout: timeout);

  /// `POST path` with a JSON [body] and an `Idempotency-Key`. Sign-in calls
  /// pass `authenticated: false`: no bearer token, and their 401 is a
  /// refusal, never an expired session.
  ///
  /// [bearer] sends that access token instead of the stored one, with no
  /// refresh on a 401 (a session already gone from this phone, told to
  /// the server: `AuthRepository.endSessionHereFirst`).
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    bool authenticated = true,
    Duration? timeout,
    String? bearer,
    bool requireSession = false,
  }) => _send(
    'POST',
    path,
    body: body,
    idempotencyKey: idempotencyKey ?? _idempotencyKey(),
    authenticated: authenticated,
    timeout: timeout,
    bearer: bearer,
    requireSession: requireSession,
  );

  /// `PATCH path` with a JSON [body] and an `Idempotency-Key`.
  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    bool authenticated = true,
  }) => _send(
    'PATCH',
    path,
    body: body,
    idempotencyKey: idempotencyKey ?? _idempotencyKey(),
    authenticated: authenticated,
  );

  /// `PUT path` with a JSON [body] and an `Idempotency-Key` (v0.18.17
  /// `PUT /driver/home-area`; v0.18.172 `PUT /driver/preferred-areas`,
  /// beside `GET /driver/areas/search` and `GET /driver/areas/at`).
  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    bool requireSession = false,
  }) => _send(
    'PUT',
    path,
    body: body,
    idempotencyKey: idempotencyKey ?? _idempotencyKey(),
    authenticated: true,
    requireSession: requireSession,
  );

  /// `DELETE path`.
  Future<Map<String, dynamic>> delete(
    String path, {
    bool authenticated = true,
  }) => _send('DELETE', path, authenticated: authenticated);

  /// `POST path` as `multipart/form-data`: the text [fields] and one file
  /// part named [fileField]. Same headers, `Idempotency-Key` and refresh
  /// handling as [post]; the body is built again for the retry. [timeout]
  /// replaces [requestTimeout] (a document upload waits up to 60 s).
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required Uint8List bytes,
    required String fileName,
    required String mediaType,
    String? idempotencyKey,
    Duration? timeout,
  }) => _send(
    'POST',
    path,
    idempotencyKey: idempotencyKey ?? _idempotencyKey(),
    authenticated: true,
    timeout: timeout,
    build: (uri) => http.MultipartRequest('POST', uri)
      ..fields.addAll(fields)
      ..files.add(
        http.MultipartFile.fromBytes(
          fileField,
          bytes,
          filename: fileName,
          contentType: MediaType.parse(mediaType),
        ),
      ),
  );

  /// [postMultipart] with several file parts under the same [fileField]
  /// (the cleaning claim's 1 to 4 `photos`, contract v0.18.259). Same
  /// headers, `Idempotency-Key` and refresh handling; the body is built again
  /// for the retry.
  Future<Map<String, dynamic>> postMultipartFiles(
    String path, {
    required Map<String, String> fields,
    required String fileField,
    required List<({Uint8List bytes, String fileName, String mediaType})> files,
    String? idempotencyKey,
    Duration? timeout,
  }) => _send(
    'POST',
    path,
    idempotencyKey: idempotencyKey ?? _idempotencyKey(),
    authenticated: true,
    timeout: timeout,
    build: (uri) => http.MultipartRequest('POST', uri)
      ..fields.addAll(fields)
      ..files.addAll([
        for (final file in files)
          http.MultipartFile.fromBytes(
            fileField,
            file.bytes,
            filename: file.fileName,
            contentType: MediaType.parse(file.mediaType),
          ),
      ]),
  );

  /// [path] under the base; a `?query` on it stays a query (a path's `?`
  /// would be escaped).
  /// `GET path` of a file (the driver's own document file): the raw bytes,
  /// or null when there is no file, no session, no network or a refusal.
  /// A 401 renews the access token once, like [get]; a failed renewal is
  /// left to the next JSON call (a picture never ends the session).
  Future<Uint8List?> getBytes(String path) async {
    if (_preview.active) return null;
    final uri = uriFor(path);
    final headers = <String, String>{
      'X-Request-Id': _requestId(),
      'X-Api-Version': apiVersion,
      'X-Contract-Version': contractVersion,
      ...clientHeader,
      ...MinAppVersion.headers,
    };
    try {
      final access = await _tokens.readAccess();
      if (access == null || access.isEmpty) return null;
      var response = await _request(
        'GET',
        uri,
        {...headers, 'Authorization': 'Bearer $access'},
        null,
        null,
      );
      if (response.statusCode == 401) {
        final replacement = (await _refreshAccess(access)).access;
        if (replacement == null) return null;
        response = await _request(
          'GET',
          uri,
          {...headers, 'Authorization': 'Bearer $replacement'},
          null,
          null,
        );
      }
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return null;
      }
      return response.bodyBytes;
    } on TimeoutException {
      return null;
    } on http.ClientException {
      return null;
    }
  }

  Uri uriFor(String path) {
    final split = path.indexOf('?');
    final plain = split < 0 ? path : path.substring(0, split);
    return _base.replace(
      path: '${_base.path.replaceFirst(RegExp(r'/$'), '')}$plain',
      query: split < 0 ? null : path.substring(split + 1),
    );
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    required bool authenticated,
    http.BaseRequest Function(Uri uri)? build,
    Duration? timeout,
    String? bearer,
    bool requireSession = false,
  }) async {
    if (_preview.active) {
      if (method != 'GET') {
        PreviewMode.blocked.value++;
        throw ApiError(
          code: 'forbidden',
          reason: PreviewMode.blockedReason,
          statusCode: 403,
          message: PreviewMode.notSentText(PreviewMode.deviceLanguage),
        );
      }
      path = _preview.withDraft(path);
    }
    final requestId = _requestId();
    final uri = uriFor(path);
    try {
      final access =
          bearer ?? (authenticated ? await _tokens.readAccess() : null);
      if (requireSession && (access == null || access.isEmpty)) {
        // D-B (2026-12-12): no session readable on this phone (signed out, or
        // a Keychain the OS kept locked). Sent anyway, the server answers 401
        // and nothing can be refreshed; a locked iPhone posted its position
        // that way every 10 s. The call is not sent; the caller sees the same
        // 401 it got before.
        DriverLog.warn('$method $path not sent: no session', name: 'api');
        throw ApiError(
          code: noSession,
          message: 'Not signed in on this phone.',
          statusCode: 401,
          requestId: requestId,
        );
      }
      final headers = <String, String>{
        'Accept': 'application/json',
        // A multipart request writes its own Content-Type (the boundary).
        if (build == null) 'Content-Type': 'application/json',
        'X-Request-Id': requestId,
        'X-Api-Version': apiVersion,
        'X-Contract-Version': contractVersion,
        ...clientHeader,
        ...installHeader(path),
        // v0.18.154 P16c: X-App-Version + X-App-Platform (Android / iOS).
        ...MinAppVersion.headers,
        if (access != null && access.isNotEmpty)
          'Authorization': 'Bearer $access',
        if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
      };
      // The token this call was sent with (see the 403 below).
      var used = access;
      var response = await _request(
        method,
        uri,
        headers,
        body,
        build,
        timeout: timeout,
      );
      if (response.statusCode == 401 &&
          bearer == null &&
          access != null &&
          access.isNotEmpty) {
        final refresh = await _refreshAccess(access);
        if (refresh.unavailable) {
          // Offline, timed out or a server fault: the refresh token may still
          // be good, so the driver stays signed in and the caller sees an
          // ordinary network error it can retry.
          throw ApiError(
            code: ApiError.network,
            message: 'Could not reach Movera to renew the session.',
            requestId: requestId,
          );
        }
        final replacement = refresh.access;
        if (replacement != null) {
          used = replacement;
          response = await _request(
            method,
            uri,
            {...headers, 'Authorization': 'Bearer $replacement'},
            body,
            build,
          );
        }
        // Job 21: a renewal dropped by a sign-out ends no session: the
        // driver already signed out, and may have signed in again since.
        if (refresh.cause == signedOutCause) {
          // The call fails with its own 401 below.
        } else if (replacement == null || response.statusCode == 401) {
          await _expireSession(
            replacement ?? access,
            cause: replacement == null ? refresh.cause : 'retry_401',
            reason: refresh.reason,
          );
        }
      }
      DriverLog.info(
        '$method $path -> ${response.statusCode} ($requestId)',
        name: 'api',
      );
      if (response.statusCode >= 400) {
        // v0.18.158: a failed call is a network breadcrumb (no body).
        CrashBreadcrumbs.instance.network(method, path, response.statusCode);
        // v0.18.154 P16c: 426 app_update_required shows "Update Movera to
        // continue" (never while a trip is active).
        if (response.statusCode == 426) {
          MinAppVersion.markServerSaid(_bodyMap(response.body));
        }
        final error = _errorFromResponse(response, requestId);
        // Job 19 (D11): only for the driver still signed in with the token
        // this call used; a late answer after sign-out marks nobody.
        if (authenticated &&
            error.isAccountSuspended &&
            used != null &&
            await _tokens.readAccess() == used) {
          onAccountSuspended?.call();
        }
        throw error;
      }
      if (response.body.trim().isEmpty) return {'requestId': requestId};
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'data': decoded, 'requestId': requestId};
    } on TimeoutException {
      DriverLog.warn('$method $path timed out ($requestId)', name: 'api');
      CrashBreadcrumbs.instance.network(method, path, null);
      throw ApiError(
        code: ApiError.timeout,
        message: 'Request timed out.',
        requestId: requestId,
      );
    } on http.ClientException catch (error) {
      DriverLog.warn(
        '$method $path failed: ${error.runtimeType} ($requestId)',
        name: 'api',
      );
      CrashBreadcrumbs.instance.network(method, path, 'offline');
      throw ApiError(
        code: ApiError.network,
        message: 'Could not reach Movera.',
        requestId: requestId,
      );
    } on FormatException {
      throw ApiError(
        code: 'bad_response',
        message: 'Movera sent an unreadable answer.',
        requestId: requestId,
      );
    }
  }

  /// v0.18.193 (contract.json#diagnosticTrace, area net): every call is
  /// traced as method, route template, status and ms (never a body).
  Future<http.Response> _request(
    String method,
    Uri uri,
    Map<String, String> headers,
    Map<String, dynamic>? body,
    http.BaseRequest Function(Uri uri)? build, {
    Duration? timeout,
  }) async {
    final watch = Stopwatch()..start();
    try {
      final response = await _requestRaw(
        method,
        uri,
        headers,
        body,
        build,
        timeout: timeout,
      );
      ServerClock.observeDateHeader(response.headers['date']);
      TraceLog.instance.net(
        method,
        uri.path,
        response.statusCode,
        watch.elapsedMilliseconds,
      );
      return response;
    } on TimeoutException {
      TraceLog.instance.net(
        method,
        uri.path,
        'timeout',
        watch.elapsedMilliseconds,
        kind: 'timeout',
      );
      rethrow;
    } catch (e) {
      final failure = netFailure(e);
      TraceLog.instance.net(
        method,
        uri.path,
        'offline',
        watch.elapsedMilliseconds,
        error: e,
        kind: failure.kind,
        code: failure.code,
      );
      rethrow;
    }
  }

  Future<http.Response> _requestRaw(
    String method,
    Uri uri,
    Map<String, String> headers,
    Map<String, dynamic>? body,
    http.BaseRequest Function(Uri uri)? build, {
    Duration? timeout,
  }) {
    final http.BaseRequest request;
    if (build != null) {
      request = build(uri)..headers.addAll(headers);
    } else {
      final plain = http.Request(method, uri)..headers.addAll(headers);
      if (method != 'GET' && method != 'DELETE') {
        plain.body = jsonEncode(body ?? <String, dynamic>{});
      }
      request = plain;
    }
    return _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(timeout ?? _timeout);
  }

  /// Renews the session after a `401` another transport saw (the offer
  /// feed, a trip stream): the same refresh as a 401 here, shared with any
  /// in flight. A refused refresh ends the session; no answer keeps it.
  Future<void> renewAccess() async {
    final access = await _tokens.readAccess();
    if (access == null || access.isEmpty) return;
    final refresh = await _refreshAccess(access);
    if (!refresh.unavailable &&
        refresh.access == null &&
        refresh.cause != signedOutCause) {
      await _expireSession(
        access,
        cause: refresh.cause,
        reason: refresh.reason,
      );
    }
  }

  /// One refresh at a time: a burst of concurrent 401s shares it.
  Future<_Refresh> _refreshAccess(String failedAccess) async {
    final active = _refreshInFlight;
    if (active != null) return active;
    final pending = _performRefresh(failedAccess);
    _refreshInFlight = pending;
    try {
      return await pending;
    } finally {
      _refreshInFlight = null;
    }
  }

  /// Only a definitive answer from the refresh endpoint ends the session.
  /// Anything that says nothing about the token itself (no network, timeout,
  /// 5xx, 429, an unreadable 200) keeps the tokens for a later retry.
  Future<_Refresh> _performRefresh(String failedAccess) async {
    // Job 21 (G14) / job 24: a sign-out after this point drops the answer.
    // Read first, before the token reads: a sign-out during them counts.
    final signOutsBefore = signOutsOf(_tokens);
    final current = await _tokens.readAccess();
    if (current != null && current.isNotEmpty && current != failedAccess) {
      // Another request already renewed the session.
      return _Refresh.refreshed(current);
    }
    final refresh = await _tokens.readRefresh();
    if (refresh == null || refresh.isEmpty) {
      return const _Refresh.rejected('no_refresh_token');
    }
    try {
      final response = await _postRefresh(refresh);
      final status = response.statusCode;
      if (status == 400 || status == 401 || status == 403) {
        return _Refresh.rejected(
          'refresh_$status',
          reason: status == 401 ? _reasonOf(response) : null,
        );
      }
      if (status != 200) return const _Refresh.unavailable();
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) return const _Refresh.unavailable();
      final access = payload['accessToken'];
      final nextRefresh = payload['refreshToken'];
      if (access is! String ||
          access.isEmpty ||
          nextRefresh is! String ||
          nextRefresh.isEmpty) {
        return const _Refresh.unavailable();
      }
      // Job 21 (G14): the driver signed out while this renewal was on its
      // way. Its pair is not saved (that would sign them in again at the
      // next start); the waiting call fails.
      if (signOutsOf(_tokens) != signOutsBefore) {
        DriverLog.warn('refresh after sign-out dropped', name: 'api');
        return const _Refresh.rejected(signedOutCause);
      }
      await _tokens.save(access: access, refresh: nextRefresh);
      return _Refresh.refreshed(access);
    } catch (error) {
      DriverLog.warn('refresh unavailable: ${error.runtimeType}', name: 'api');
      return const _Refresh.unavailable();
    }
  }

  /// Contract v0.18.5 `auth.tokens.refreshRetry` (G1-B6): the answer to a
  /// refresh can be lost on a bad connection after the server already
  /// used the token. The same refresh token sent again within
  /// [refreshRetryWindow] still gets a fresh pair; later, the server ends
  /// the session (`refresh_token_reused`). So a lost answer is retried at
  /// once, with the same token, while the window is open.
  static const refreshRetryWindow = Duration(seconds: 60);

  Future<http.Response> _postRefresh(String refresh) async {
    final started = DateTime.now();
    while (true) {
      try {
        return await _client
            .post(
              uriFor(refreshPath),
              headers: {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
                'X-Request-Id': _requestId(),
                'X-Api-Version': apiVersion,
                'X-Contract-Version': contractVersion,
                ...clientHeader,
              },
              body: jsonEncode({'refreshToken': refresh}),
            )
            .timeout(_timeout);
      } catch (error) {
        final spent = DateTime.now().difference(started);
        // One retry, and only while the server still takes the token.
        if (spent + const Duration(seconds: 1) >= refreshRetryWindow ||
            !_firstRefreshTry(started)) {
          rethrow;
        }
        DriverLog.warn(
          'refresh answer lost (${error.runtimeType}); sending it again',
          name: 'api',
        );
      }
    }
  }

  DateTime? _retried;

  /// True the first time a refresh started at [started] fails.
  bool _firstRefreshTry(DateTime started) {
    if (_retried == started) return false;
    _retried = started;
    return true;
  }

  static String? _reasonOf(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['reason'] is String) {
        return decoded['reason'] as String;
      }
    } on FormatException {
      // No body: the reason is unknown.
    }
    return null;
  }

  /// Runs once per rejected access token, so a burst of concurrent 401s
  /// does not clear the session and open Sign in several times.
  Future<void> _expireSession(
    String failedAccess, {
    required String? cause,
    String? reason,
  }) async {
    if (_expiredAccess == failedAccess) return;
    _expiredAccess = failedAccess;
    // Contract v0.18.5 `auth.signedOut`: the sign-in screen says why.
    if (cause == 'refresh_401') SignedOutNotice.sessionRefused(reason);
    // Why the driver was signed out (never the tokens).
    DriverLog.warn('session expired: ${cause ?? 'unknown'}', name: 'auth');
    await _tokens.clear();
    await _onSessionExpired?.call();
  }

  ApiError _errorFromResponse(http.Response response, String requestId) {
    var code = 'http_${response.statusCode}';
    var message = 'Request failed.';
    String? reason;
    Map<String, dynamic>? projection;
    Map<String, dynamic>? preview;
    var details = const <String>[];
    int? bodyRetrySeconds;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final rawCode = decoded['code'] ?? decoded['error'];
        final rawMessage = decoded['message'];
        final rawReason = decoded['reason'];
        if (rawCode is String && rawCode.trim().isNotEmpty) {
          code = rawCode.trim();
        }
        if (rawMessage is String && rawMessage.trim().isNotEmpty) {
          message = rawMessage.trim();
        }
        if (rawReason is String && rawReason.trim().isNotEmpty) {
          reason = rawReason.trim();
        }
        final rawDetails = decoded['details'];
        if (rawDetails is List) {
          details = [
            for (final item in rawDetails)
              if (item is String && item.trim().isNotEmpty) item.trim(),
          ];
        }
        final rawProjection = decoded['projection'];
        if (rawProjection is Map) {
          projection = Map<String, dynamic>.from(rawProjection);
        }
        // Contract v0.18.8 `pin_locked` (and the OTP limits) also carry
        // the wait in the body as whole seconds.
        final rawRetry = decoded['retryAfterSeconds'];
        if (rawRetry is num && rawRetry.isFinite && rawRetry >= 0) {
          bodyRetrySeconds = rawRetry.ceil();
        }
        final rawPreview = decoded['preview'];
        if (rawPreview is Map) {
          preview = Map<String, dynamic>.from(rawPreview);
        }
      }
    } on FormatException {
      // A non-JSON error body still keeps the HTTP status and request id.
    }
    final retrySeconds =
        int.tryParse(response.headers['retry-after']?.trim() ?? '') ??
        bodyRetrySeconds;
    return ApiError(
      code: code,
      message: message,
      reason: reason,
      requestId: requestId,
      statusCode: response.statusCode,
      retryAfter: retrySeconds == null ? null : Duration(seconds: retrySeconds),
      projection: projection,
      details: details,
      preview: preview,
    );
  }
}

class _Refresh {
  const _Refresh.refreshed(String this.access)
    : unavailable = false,
      cause = null,
      reason = null;
  const _Refresh.rejected(String this.cause, {this.reason})
    : access = null,
      unavailable = false;
  const _Refresh.unavailable()
    : access = null,
      unavailable = true,
      cause = null,
      reason = null;

  final String? access;

  /// Why the refresh was refused (`refresh_401`, `no_refresh_token`, …).
  final String? cause;

  /// The server's reason on a 401 (`session_expired`, `session_ended`,
  /// `refresh_token_reused`, `refresh_token_unknown`).
  final String? reason;

  /// The refresh endpoint could not answer; the tokens are kept.
  final bool unavailable;
}

/// The JSON object of [body], or null.
Map<String, dynamic>? _bodyMap(String body) {
  try {
    final decoded = jsonDecode(body);
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}
