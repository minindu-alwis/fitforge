import '../../../core/models/enums.dart';

class UserProfile {
  const UserProfile({
    this.goal = Goal.generalFitness,
    this.experience = Experience.beginner,
    this.weeklyTarget = 3,
    this.units = WeightUnit.kg,
    this.bodyWeightKg,
    this.equipment = const [Equipment.bodyweight, Equipment.dumbbell],
  });

  final Goal goal;
  final Experience experience;
  final int weeklyTarget;
  final WeightUnit units;
  final double? bodyWeightKg;
  final List<Equipment> equipment;

  UserProfile copyWith({
    Goal? goal,
    Experience? experience,
    int? weeklyTarget,
    WeightUnit? units,
    double? bodyWeightKg,
    bool clearBodyWeight = false,
    List<Equipment>? equipment,
  }) =>
      UserProfile(
        goal: goal ?? this.goal,
        experience: experience ?? this.experience,
        weeklyTarget: weeklyTarget ?? this.weeklyTarget,
        units: units ?? this.units,
        bodyWeightKg: clearBodyWeight ? null : (bodyWeightKg ?? this.bodyWeightKg),
        equipment: equipment ?? this.equipment,
      );

  Map<String, dynamic> toJson() => {
        'goal': goal.api,
        'experience': experience.name,
        'weeklyTarget': weeklyTarget,
        'units': units.name,
        'bodyWeightKg': bodyWeightKg,
        'equipment': equipment.map((e) => e.name).toList(),
      };

  factory UserProfile.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const UserProfile();
    return UserProfile(
      goal: Goal.parse(j['goal'] as String?),
      experience: Experience.parse(j['experience'] as String?),
      weeklyTarget: (j['weeklyTarget'] as num?)?.toInt() ?? 3,
      units: WeightUnit.parse(j['units'] as String?),
      bodyWeightKg: (j['bodyWeightKg'] as num?)?.toDouble(),
      equipment: ((j['equipment'] as List?) ?? const ['bodyweight']).map((e) => Equipment.parse(e as String)).toList(),
    );
  }
}

class AppUser {
  const AppUser({required this.id, required this.email, required this.name, this.profile = const UserProfile()});

  final String id;
  final String email;
  final String name;
  final UserProfile profile;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  AppUser copyWith({String? name, UserProfile? profile}) =>
      AppUser(id: id, email: email, name: name ?? this.name, profile: profile ?? this.profile);

  Map<String, dynamic> toJson() => {'id': id, 'email': email, 'name': name, 'profile': profile.toJson()};

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        email: j['email'] as String,
        name: j['name'] as String,
        profile: UserProfile.fromJson(j['profile'] == null ? null : Map<String, dynamic>.from(j['profile'] as Map)),
      );
}
