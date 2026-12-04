import 'package:flutter/material.dart';

/// Muscle groups. The `name` of each value is exactly the string the API uses.
enum Muscle {
  chest('Chest'),
  back('Back'),
  shoulders('Shoulders'),
  biceps('Biceps'),
  triceps('Triceps'),
  forearms('Forearms'),
  abs('Abs'),
  glutes('Glutes'),
  quads('Quads'),
  hamstrings('Hamstrings'),
  calves('Calves'),
  cardio('Cardio');

  const Muscle(this.label);
  final String label;

  static Muscle parse(String? value) =>
      Muscle.values.firstWhere((m) => m.name == value, orElse: () => Muscle.cardio);
}

enum Equipment {
  barbell('Barbell', Icons.fitness_center),
  dumbbell('Dumbbell', Icons.sports_gymnastics),
  machine('Machine', Icons.precision_manufacturing_outlined),
  cable('Cable', Icons.cable),
  bodyweight('Bodyweight', Icons.accessibility_new),
  kettlebell('Kettlebell', Icons.sports_handball),
  band('Band', Icons.linear_scale),
  other('Other', Icons.category_outlined);

  const Equipment(this.label, this.icon);
  final String label;
  final IconData icon;

  static Equipment parse(String? value) =>
      Equipment.values.firstWhere((e) => e.name == value, orElse: () => Equipment.other);
}

enum Goal {
  strength('Strength', 'Lift heavier with low reps'),
  hypertrophy('Muscle gain', 'Build size with moderate reps'),
  fatLoss('Fat loss', 'Higher reps and short rests'),
  endurance('Endurance', 'Light loads, many reps'),
  generalFitness('General fitness', 'A bit of everything');

  const Goal(this.label, this.description);
  final String label;
  final String description;

  /// API value, e.g. `fat_loss`.
  String get api => switch (this) {
        Goal.fatLoss => 'fat_loss',
        Goal.generalFitness => 'general_fitness',
        _ => name,
      };

  static Goal parse(String? value) =>
      Goal.values.firstWhere((g) => g.api == value, orElse: () => Goal.generalFitness);
}

enum Experience {
  beginner('Beginner'),
  intermediate('Intermediate'),
  advanced('Advanced');

  const Experience(this.label);
  final String label;

  static Experience parse(String? value) =>
      Experience.values.firstWhere((e) => e.name == value, orElse: () => Experience.beginner);
}

enum WeightUnit {
  kg('kg'),
  lb('lb');

  const WeightUnit(this.label);
  final String label;

  static const double _kgPerLb = 0.45359237;

  double fromKg(double kg) => this == WeightUnit.kg ? kg : kg / _kgPerLb;
  double toKg(double value) => this == WeightUnit.kg ? value : value * _kgPerLb;

  static WeightUnit parse(String? value) => value == 'lb' ? WeightUnit.lb : WeightUnit.kg;
}
