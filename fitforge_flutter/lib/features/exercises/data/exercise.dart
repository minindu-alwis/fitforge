import '../../../core/models/enums.dart';

/// One exercise in the library. Built-in exercises come from the server and are read-only;
/// custom exercises are created by the user and sync like any other record.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.muscle,
    required this.equipment,
    this.instructions = '',
    this.isCustom = false,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final Muscle muscle;
  final Equipment equipment;
  final String instructions;
  final bool isCustom;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Exercise copyWith({String? name, Muscle? muscle, Equipment? equipment, String? instructions, DateTime? updatedAt}) =>
      Exercise(
        id: id,
        name: name ?? this.name,
        muscle: muscle ?? this.muscle,
        equipment: equipment ?? this.equipment,
        instructions: instructions ?? this.instructions,
        isCustom: isCustom,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt,
      );

  /// JSON as sent to / received from the API.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'muscle': muscle.name,
        'equipment': equipment.name,
        'instructions': instructions,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise(
        id: json['id'] as String,
        name: json['name'] as String,
        muscle: Muscle.parse(json['muscle'] as String?),
        equipment: Equipment.parse(json['equipment'] as String?),
        instructions: (json['instructions'] as String?) ?? '',
        isCustom: (json['isCustom'] as bool?) ?? false,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        deletedAt: json['deletedAt'] == null ? null : DateTime.parse(json['deletedAt'] as String),
      );

  /// Row in the local SQLite `exercises` table.
  Map<String, Object?> toRow() => {
        'id': id,
        'name': name,
        'muscle': muscle.name,
        'equipment': equipment.name,
        'instructions': instructions,
        'is_custom': isCustom ? 1 : 0,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory Exercise.fromRow(Map<String, Object?> row) => Exercise(
        id: row['id'] as String,
        name: row['name'] as String,
        muscle: Muscle.parse(row['muscle'] as String?),
        equipment: Equipment.parse(row['equipment'] as String?),
        instructions: (row['instructions'] as String?) ?? '',
        isCustom: row['is_custom'] == 1,
        updatedAt: DateTime.parse(row['updated_at'] as String),
      );
}
