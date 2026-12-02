import 'package:uuid/uuid.dart';

import '../../../core/models/enums.dart';
import '../../../core/network/api_client.dart';
import '../../plans/data/plan.dart';

class AiPlanRequest {
  const AiPlanRequest({
    required this.goal,
    required this.experience,
    required this.daysPerWeek,
    required this.minutesPerSession,
    required this.equipment,
    this.focus = '',
    this.limitations = '',
  });

  final Goal goal;
  final Experience experience;
  final int daysPerWeek;
  final int minutesPerSession;
  final List<Equipment> equipment;
  final String focus;
  final String limitations;

  Map<String, dynamic> toJson() => {
        'goal': goal.api,
        'experience': experience.name,
        'daysPerWeek': daysPerWeek,
        'minutesPerSession': minutesPerSession,
        'equipment': equipment.map((e) => e.name).toList(),
        'focus': focus.trim(),
        'limitations': limitations.trim(),
      };
}

class AiPlanDraft {
  const AiPlanDraft({required this.plan, required this.mode, required this.model, required this.warnings});

  final Plan plan;

  /// `gemini` when the real model answered, `mock` when the server has no API key.
  final String mode;
  final String model;
  final List<String> warnings;

  bool get isGemini => mode == 'gemini';
}

/// Calls POST /api/v1/ai/plan. The Gemini key is on the server, never in the app.
class AiCoachRepository {
  AiCoachRepository(this._api);

  final ApiClient _api;

  Future<AiPlanDraft> generate(AiPlanRequest request) async {
    // The server gives Gemini (and its backup models when Google is busy) up to 80 s in total, so allow 100 s here.
    final res = await _api.post('/api/v1/ai/plan', request.toJson(), timeout: const Duration(seconds: 100));
    final json = Map<String, dynamic>.from(res['plan'] as Map);
    final meta = Map<String, dynamic>.from((res['meta'] as Map?) ?? const {});
    final now = DateTime.now().toUtc();
    final plan = Plan.fromJson({
      ...json,
      'id': const Uuid().v4(),
      'createdAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
    });
    return AiPlanDraft(
      plan: plan,
      mode: (meta['mode'] as String?) ?? 'mock',
      model: (meta['model'] as String?) ?? '',
      warnings: ((meta['warnings'] as List?) ?? const []).map((w) => w.toString()).toList(),
    );
  }
}
