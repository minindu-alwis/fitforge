import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'api_exception.dart';

/// Thin wrapper around `package:http` that:
///  - adds the base URL, JSON headers and the bearer token,
///  - applies a timeout to every request,
///  - turns sockets errors, timeouts, non-2xx statuses and bad JSON into [ApiException].
class ApiClient {
  ApiClient({required this.config, http.Client? httpClient, this.timeout = const Duration(seconds: 20)})
      : _http = httpClient ?? http.Client();

  final AppConfig config;
  final http.Client _http;
  final Duration timeout;

  /// Set by the auth repository after login; read on every request.
  String? token;

  /// Called when the server says the token is no longer valid (401 on an authenticated call).
  void Function()? onUnauthorized;

  Uri _uri(String path, [Map<String, String?>? query]) {
    final q = <String, String>{
      for (final e in (query ?? const <String, String?>{}).entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
    };
    return Uri.parse('${config.baseUrl}$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> get(String path, {Map<String, String?>? query, Duration? timeout}) =>
      _send(() => _http.get(_uri(path, query), headers: _headers), timeout);

  Future<Map<String, dynamic>> post(String path, Object body, {Duration? timeout}) =>
      _send(() => _http.post(_uri(path), headers: _headers, body: jsonEncode(body)), timeout);

  Future<Map<String, dynamic>> put(String path, Object body) =>
      _send(() => _http.put(_uri(path), headers: _headers, body: jsonEncode(body)), null);

  Future<Map<String, dynamic>> delete(String path, {Map<String, String?>? query}) =>
      _send(() => _http.delete(_uri(path, query), headers: _headers), null);

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request, Duration? customTimeout) async {
    if (config.forceOffline) {
      throw const ApiException(kind: ApiErrorKind.offline, message: 'Offline mode is switched on in Settings.');
    }
    final http.Response response;
    try {
      response = await request().timeout(customTimeout ?? timeout);
    } on TimeoutException {
      throw const ApiException(kind: ApiErrorKind.timeout, message: 'The server took too long to respond.');
    } on SocketException {
      throw const ApiException(kind: ApiErrorKind.offline, message: 'No internet connection.');
    } on http.ClientException {
      throw const ApiException(kind: ApiErrorKind.offline, message: 'Could not reach the server.');
    } on HandshakeException {
      throw const ApiException(kind: ApiErrorKind.offline, message: 'Secure connection to the server failed.');
    }
    return _decode(response);
  }

  Map<String, dynamic> _decode(http.Response res) {
    Map<String, dynamic> body = const {};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) body = decoded;
      } on FormatException {
        if (res.statusCode < 300) {
          throw ApiException(
              kind: ApiErrorKind.invalidResponse, statusCode: res.statusCode, message: 'The server sent an unreadable response.');
        }
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    final error = body['error'] is Map ? Map<String, dynamic>.from(body['error'] as Map) : const <String, dynamic>{};
    final message = (error['message'] as String?) ?? _defaultMessage(res.statusCode);
    if (res.statusCode == 401 && token != null) onUnauthorized?.call();
    throw ApiException(
      kind: res.statusCode >= 500 ? ApiErrorKind.server : ApiErrorKind.client,
      statusCode: res.statusCode,
      code: error['code'] as String?,
      message: message,
      details: error['details'],
    );
  }

  static String _defaultMessage(int status) => switch (status) {
        400 => 'Some of the information is not valid.',
        401 => 'Please log in again.',
        403 => 'You are not allowed to do that.',
        404 => 'That item could not be found.',
        409 => 'This item was changed somewhere else.',
        429 => 'Too many requests. Please wait a moment.',
        >= 500 => 'The server is having problems. Please try again later.',
        _ => 'Unexpected error ($status).',
      };
}
