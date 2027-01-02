/// A failed API call, as the contract's error shape describes it
/// (`contract.json#errors`): a `code`, a `message`, and sometimes a more
/// specific `reason` beside the code.
class ApiError implements Exception {
  const ApiError({
    required this.code,
    required this.message,
    this.reason,
    this.requestId,
    this.statusCode,
    this.retryAfter,
    this.projection,
    this.details = const [],
    this.preview,
  });

  /// Client code for a request that never got an answer from the server.
  static const network = 'NETWORK';

  /// Client code for a request whose answer did not arrive in time.
  static const timeout = 'TIMEOUT';

  /// The contract error code (`invalid_request`, `otp_expired`,
  /// `rate_limited`, …, lower case), or [network] / [timeout] for a
  /// failure that never reached the server.
  final String code;
  final String message;

  /// The server's more specific reason beside [code], when it sends one
  /// (`invalid_otp_code`, `sign_in_restricted`, …).
  final String? reason;

  /// The `X-Request-Id` the app sent, for support.
  final String? requestId;
  final int? statusCode;

  /// `Retry-After` of a 429, when the server sent one.
  final Duration? retryAfter;

  /// The contract error's `projection`: the object as the server has it now
  /// (a `409 version_mismatch` or `invalid_transition` sends it), so the
  /// caller can retry with its version.
  final Map<String, dynamic>? projection;

  /// Contract v0.14.0 `details`: for `documents_not_approved`, the missing
  /// required documents as `<scope>:<type>` (`driver:terms`,
  /// `fleet:company_registration`, `vehicle:insurance`).
  final List<String> details;

  /// Contract v0.18.1 §26: with `409 price_changed` on complete, the fresh
  /// frozen price (`CompletePreview`) to show and collect.
  final Map<String, dynamic>? preview;

  /// The document types of [details], without their scope.
  List<String> get missingDocumentTypes => [
    for (final item in details)
      if (item.contains(':')) item.substring(item.indexOf(':') + 1) else item,
  ];

  /// `409 documents_not_approved`: required documents are not approved.
  bool get documentsNotApproved =>
      code.trim().toLowerCase() == 'documents_not_approved' ||
      detail == 'vehicle_documents_not_approved';

  /// True when the request never got an answer (offline, timed out).
  bool get neverReachedServer => code == network || code == timeout;

  /// True when nobody said whether the server did it: no answer, or one
  /// that only says the server was in trouble (408, 5xx).
  bool get isUnanswered =>
      neverReachedServer ||
      statusCode == 408 ||
      (statusCode != null && statusCode! >= 500);

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;

  /// The account is suspended (contract v0.18.231
  /// `supportDesk.releaseConditions`): it says nothing about the thing asked
  /// for, e.g. the ride that is going.
  bool get isAccountSuspended =>
      isForbidden && reason?.trim().toLowerCase() == 'account_suspended';

  /// [reason] when the server sent one, else [code], in lower case: what
  /// screens match on.
  String get detail => (reason ?? code).trim().toLowerCase();

  bool get isRetryable =>
      neverReachedServer ||
      statusCode == 408 ||
      statusCode == 429 ||
      (statusCode != null && statusCode! >= 500);

  @override
  String toString() => 'ApiError($code, $statusCode, $message, $requestId)';
}
