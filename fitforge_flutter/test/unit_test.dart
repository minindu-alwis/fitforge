import 'dart:io';

import 'package:fitforge/core/config/app_config.dart';
import 'package:fitforge/core/models/enums.dart';
import 'package:fitforge/core/network/api_client.dart';
import 'package:fitforge/core/network/api_exception.dart';
import 'package:fitforge/core/utils/validators.dart';
import 'package:fitforge/features/dashboard/view_model/workout_stats.dart';
import 'package:fitforge/features/history/data/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

LoggedSet set(Muscle m, int reps, double kg, {String ex = 'e1', bool done = true}) =>
    LoggedSet(id: '$ex-$reps-$kg', exerciseId: ex, exerciseName: ex, muscle: m, order: 0, reps: reps, weightKg: kg, completed: done);

WorkoutSession session(DateTime start, List<LoggedSet> sets) =>
    WorkoutSession(id: start.toIso8601String(), title: 't', startedAt: start, endedAt: start.add(const Duration(hours: 1)), sets: sets, updatedAt: start);

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), 'Email is required');
      expect(Validators.email('bad@'), isNotNull);
      expect(Validators.email(' me@gym.lk '), isNull);
    });
    test('password needs 8 chars, a letter and a number', () {
      expect(Validators.password('short1'), 'Use at least 8 characters');
      expect(Validators.password('12345678'), 'Include at least one letter');
      expect(Validators.password('abcdefgh'), 'Include at least one number');
      expect(Validators.password('lift2026'), isNull);
    });
    test('number ranges', () {
      expect(Validators.intRange('11', 1, 10, label: 'Sets'), 'Sets must be between 1 and 10');
      expect(Validators.intRange('x', 1, 10), 'Enter a whole number');
      expect(Validators.decimalRange('72,5', 20, 400), isNull);
      expect(Validators.decimalRange('', 20, 400, required: false), isNull);
      expect(Validators.serverUrl('ftp://x'), isNotNull);
      expect(Validators.serverUrl('http://192.168.1.5:3000'), isNull);
    });
  });

  group('WeightUnit', () {
    test('converts kg and lb both ways', () {
      expect(WeightUnit.lb.fromKg(100), closeTo(220.46, 0.01));
      expect(WeightUnit.lb.toKg(WeightUnit.lb.fromKg(62.5)), closeTo(62.5, 1e-9));
      expect(WeightUnit.kg.fromKg(80), 80);
    });
  });

  group('WorkoutStats', () {
    final now = DateTime(2026, 12, 3, 18); // Thursday

    test('estimated one-rep max uses the Epley formula', () {
      expect(set(Muscle.chest, 10, 60).estimatedOneRepMax, closeTo(80, 0.001));
      expect(set(Muscle.chest, 1, 100).estimatedOneRepMax, 100);
      expect(set(Muscle.chest, 10, 0).estimatedOneRepMax, 0);
    });

    test('volume and sets per muscle ignore sets that were not completed', () {
      final s = session(now, [set(Muscle.chest, 10, 50), set(Muscle.chest, 10, 50, done: false), set(Muscle.back, 8, 40)]);
      expect(s.totalVolumeKg, 820);
      expect(WorkoutStats.setsPerMuscle([s]), {Muscle.chest: 1, Muscle.back: 1});
    });

    test('weekly volume puts sessions in the right week bucket', () {
      final sessions = [
        session(now, [set(Muscle.chest, 10, 100)]),
        session(now.subtract(const Duration(days: 7)), [set(Muscle.chest, 5, 100)]),
      ];
      final weeks = WorkoutStats.weeklyVolume(sessions, weeks: 4, now: now);
      expect(weeks, [0, 0, 500, 1000]);
    });

    test('days trained this week (Monday first)', () {
      final days = WorkoutStats.daysTrainedThisWeek([session(DateTime(2026, 11, 30, 7), []), session(now, [])], now: now);
      expect(days, [true, false, false, true, false, false, false]);
    });

    test('week streak counts consecutive weeks that hit the target', () {
      final sessions = [
        for (final weeksAgo in [1, 2, 3]) ...[
          session(now.subtract(Duration(days: 7 * weeksAgo)), []),
          session(now.subtract(Duration(days: 7 * weeksAgo + 1)), []),
        ],
      ];
      // This week has none yet, which does not break the streak.
      expect(WorkoutStats.weekStreak(sessions, 2, now: now), 3);
      expect(WorkoutStats.weekStreak(sessions, 3, now: now), 0);
    });

    test('personal records keep the best e1RM per exercise', () {
      final prs = WorkoutStats.personalRecords([
        session(now, [set(Muscle.chest, 5, 100, ex: 'bench'), set(Muscle.chest, 10, 80, ex: 'bench'), set(Muscle.quads, 5, 140, ex: 'squat')]),
      ]);
      expect(prs.map((p) => p.exerciseId), ['squat', 'bench']);
      // 100 × 5 (e1RM 116.7) beats 80 × 10 (e1RM 106.7).
      expect(prs.last.weightKg, 100);
      expect(prs.last.reps, 5);
    });
  });

  group('ApiClient error handling', () {
    late AppConfig config;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      config = AppConfig(await SharedPreferences.getInstance());
    });

    ApiClient client(Future<http.Response> Function(http.Request) handler) =>
        ApiClient(config: config, httpClient: MockClient(handler), timeout: const Duration(milliseconds: 200));

    test('400 with field details becomes fieldErrors', () async {
      final api = client((_) async => http.Response(
          '{"error":{"code":"VALIDATION_ERROR","message":"Some fields are invalid","details":[{"field":"email","message":"Enter a valid email address"}]}}',
          400));
      final e = await api.post('/x', {}).then<ApiException?>((_) => null, onError: (e) => e as ApiException);
      expect(e!.kind, ApiErrorKind.client);
      expect(e.fieldErrors['email'], 'Enter a valid email address');
    });

    test('500 becomes a server error with a friendly message', () async {
      final api = client((_) async => http.Response('<html>oops</html>', 500));
      expect(() => api.get('/x'),
          throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.server).having((e) => e.message, 'message', contains('server'))));
    });

    test('a 200 response that is not JSON is reported as invalid', () async {
      final api = client((_) async => http.Response('not json', 200));
      expect(() => api.get('/x'), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.invalidResponse)));
    });

    test('socket errors and timeouts become offline / timeout', () async {
      final down = client((_) async => throw const SocketException('no route'));
      expect(() => down.get('/x'), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.offline)));
      final slow = client((_) => Future.delayed(const Duration(seconds: 1), () => http.Response('{}', 200)));
      expect(() => slow.get('/x'), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.timeout)));
    });

    test('force offline blocks every request before it is sent', () async {
      var called = false;
      final api = client((_) async {
        called = true;
        return http.Response('{}', 200);
      });
      await config.setForceOffline(true);
      await expectLater(api.get('/x'), throwsA(isA<ApiException>().having((e) => e.isNetwork, 'isNetwork', true)));
      expect(called, isFalse);
    });

    test('sends the bearer token and calls onUnauthorized on 401', () async {
      String? auth;
      var expired = false;
      final api = client((req) async {
        auth = req.headers['Authorization'];
        return http.Response('{"error":{"code":"UNAUTHORIZED","message":"Session expired"}}', 401);
      })
        ..token = 'abc'
        ..onUnauthorized = () => expired = true;
      await expectLater(api.get('/x'), throwsA(isA<ApiException>()));
      expect(auth, 'Bearer abc');
      expect(expired, isTrue);
    });
  });
}
