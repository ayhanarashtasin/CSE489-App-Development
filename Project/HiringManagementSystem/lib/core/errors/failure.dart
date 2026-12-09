/// Canonical failure categories mapped across repositories, APIs, and native bridges.
enum FailureCode {
  validation,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  expired,
  rateLimited,
  network,
  uncertainOutcome,
  server,
  unsupported,
  permissionDenied,
  cancelled,
  storage,
  unknown,
}

/// Typed, user-safe failure carrying optional field errors and correlation ID.
///
/// Never expose raw server stack traces, secrets, or sensitive PII in [message].
class AppFailure implements Exception {
  const AppFailure({
    required this.code,
    required this.message,
    this.requestId,
    this.fieldErrors = const <String, String>{},
    this.retryAfterSeconds,
  });

  final FailureCode code;
  final String message;
  final String? requestId;
  final Map<String, String> fieldErrors;
  final int? retryAfterSeconds;

  bool get isRetryable => switch (code) {
    FailureCode.network ||
    FailureCode.uncertainOutcome ||
    FailureCode.rateLimited ||
    FailureCode.server => true,
    _ => false,
  };

  factory AppFailure.fromHttpStatus(
    int statusCode, {
    required String message,
    String? requestId,
    Map<String, String> fieldErrors = const <String, String>{},
    int? retryAfterSeconds,
  }) {
    final mapped = switch (statusCode) {
      400 || 422 => FailureCode.validation,
      401 => FailureCode.unauthorized,
      403 => FailureCode.forbidden,
      404 => FailureCode.notFound,
      409 => FailureCode.conflict,
      410 => FailureCode.expired,
      429 => FailureCode.rateLimited,
      >= 500 => FailureCode.server,
      _ => FailureCode.unknown,
    };
    return AppFailure(
      code: mapped,
      message: message,
      requestId: requestId,
      fieldErrors: Map<String, String>.unmodifiable(fieldErrors),
      retryAfterSeconds: retryAfterSeconds,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code.name,
    'message': message,
    if (requestId != null) 'requestId': requestId,
    if (fieldErrors.isNotEmpty) 'fieldErrors': fieldErrors,
    if (retryAfterSeconds != null) 'retryAfterSeconds': retryAfterSeconds,
  };

  factory AppFailure.fromJson(Map<String, Object?> json) {
    final rawCode = json['code'] as String? ?? 'unknown';
    final code = FailureCode.values.firstWhere(
      (c) => c.name == rawCode,
      orElse: () => FailureCode.unknown,
    );
    final rawFields = json['fieldErrors'];
    final fields = <String, String>{};
    if (rawFields is Map<Object?, Object?>) {
      for (final entry in rawFields.entries) {
        if (entry.key is String && entry.value is String) {
          fields[entry.key! as String] = entry.value! as String;
        }
      }
    }
    return AppFailure(
      code: code,
      message: json['message'] as String? ?? 'Unexpected error.',
      requestId: json['requestId'] as String?,
      fieldErrors: Map<String, String>.unmodifiable(fields),
      retryAfterSeconds: (json['retryAfterSeconds'] as num?)?.toInt(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AppFailure) return false;
    if (code != other.code ||
        message != other.message ||
        requestId != other.requestId ||
        retryAfterSeconds != other.retryAfterSeconds ||
        fieldErrors.length != other.fieldErrors.length) {
      return false;
    }
    for (final entry in fieldErrors.entries) {
      if (other.fieldErrors[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    code,
    message,
    requestId,
    retryAfterSeconds,
    Object.hashAllUnordered(
      fieldErrors.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() =>
      'AppFailure(code: ${code.name}, message: $message'
      '${requestId != null ? ', requestId: $requestId' : ''})';
}
