/// Every failure from the network layer is turned into one of these, so view-models only ever
/// deal with a single error type and a message that is safe to show to the user.
class ApiException implements Exception {
  const ApiException({
    required this.kind,
    required this.message,
    this.statusCode,
    this.code,
    this.details,
  });

  final ApiErrorKind kind;
  final String message;
  final int? statusCode;
  final String? code;
  final Object? details;

  bool get isNetwork => kind == ApiErrorKind.offline || kind == ApiErrorKind.timeout;
  bool get isConflict => statusCode == 409;
  bool get isNotFound => statusCode == 404;
  bool get isUnauthorized => statusCode == 401;

  /// Field errors from a 400 response: field path → message.
  Map<String, String> get fieldErrors {
    final list = details;
    if (list is! List) return const {};
    return {
      for (final d in list)
        if (d is Map && d['field'] != null) d['field'].toString(): (d['message'] ?? '').toString(),
    };
  }

  /// The newer server copy attached to a 409 Conflict response.
  Map<String, dynamic>? get conflictCurrent {
    final d = details;
    if (d is Map && d['current'] is Map) return Map<String, dynamic>.from(d['current'] as Map);
    return null;
  }

  @override
  String toString() => 'ApiException($kind, $statusCode, $code, $message)';
}

enum ApiErrorKind {
  /// No connection, DNS failure, or "force offline" is on.
  offline,

  /// The server did not answer in time.
  timeout,

  /// 4xx: the request was understood but refused.
  client,

  /// 5xx: something failed on the server.
  server,

  /// The response was not the JSON we expected.
  invalidResponse,
}
