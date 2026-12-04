import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// An in-memory copy of the FitForge API, implementing the same rules as the Node server
/// (last-write-wins with 409, soft deletes, GET /sync with a server-time cursor). It lets the
/// sync tests run the real ApiClient and SyncService without a network.
class FakeServer {
  final Map<String, Map<String, Map<String, dynamic>>> data = {'exercises': {}, 'plans': {}, 'sessions': {}};
  final List<String> log = [];
  bool down = false;
  int _clock = 0;

  /// Server clock: strictly increasing so the sync cursor behaves like the real one.
  String _now() => DateTime.utc(2026, 1, 1).add(Duration(seconds: ++_clock)).toIso8601String();

  void seed(String entity, Map<String, dynamic> item) => data[entity]![item['id'] as String] = {...item, 'syncedAt': _now()};

  late final http.Client client = MockClient((req) async {
    log.add('${req.method} ${req.url.path}');
    if (down) throw http.ClientException('connection refused');
    final segments = req.url.pathSegments; // api, v1, <entity>, [id]
    if (segments.length >= 3 && segments[2] == 'sync') return _sync(req);
    final entity = segments[2];
    final id = segments.length > 3 ? segments[3] : null;
    final store = data[entity]!;

    switch (req.method) {
      case 'PUT':
        final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
        final existing = store[id];
        if (existing != null && DateTime.parse(existing['updatedAt'] as String).isAfter(DateTime.parse(body['updatedAt'] as String))) {
          return _json(409, {
            'error': {'code': 'CONFLICT', 'message': 'newer version on server', 'details': {'current': existing}}
          });
        }
        store[id!] = {...body, 'id': id, 'deletedAt': null, 'syncedAt': _now()};
        return _json(existing == null ? 201 : 200, {'item': store[id]});
      case 'DELETE':
        final existing = store[id];
        if (existing == null) return _json(404, {'error': {'code': 'NOT_FOUND', 'message': 'not found'}});
        final at = req.url.queryParameters['updatedAt']!;
        existing.addAll({'deletedAt': at, 'updatedAt': at, 'syncedAt': _now()});
        return http.Response('', 204);
    }
    return _json(404, {'error': {'code': 'ROUTE_NOT_FOUND', 'message': 'no route'}});
  });

  http.Response _sync(http.Request req) {
    final since = req.url.queryParameters['since'];
    final serverTime = _now();
    bool changed(Map<String, dynamic> item) => since == null || (item['syncedAt'] as String).compareTo(since) > 0;
    return _json(200, {
      'serverTime': serverTime,
      for (final e in data.entries) e.key: e.value.values.where(changed).toList(),
    });
  }

  static http.Response _json(int status, Object body) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
}
