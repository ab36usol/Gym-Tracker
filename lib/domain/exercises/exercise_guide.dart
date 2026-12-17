import 'dart:convert';

/// Asset with the built-in exercise guides, keyed by `exercises.seed_key`.
///
/// Guides are static app content (not stored in the database), so app
/// updates can improve the texts without a migration.
const String kExerciseGuideAsset = 'assets/seed/exercise_guides.json';

/// Step-by-step instructions for one exercise.
class ExerciseGuide {
  const ExerciseGuide({
    required this.steps,
    this.tips = const [],
    this.mistakes = const [],
  });

  final List<String> steps;
  final List<String> tips;
  final List<String> mistakes;
}

/// Parses the guide asset. Throws a [FormatException] on invalid content.
Map<String, ExerciseGuide> parseExerciseGuides(String source) {
  final root = jsonDecode(source);
  if (root is! Map<String, dynamic> || root['guides'] is! Map) {
    throw const FormatException('Anleitungen: "guides" fehlt');
  }
  final guides = root['guides'] as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in guides.entries)
      key: _parseGuide(key, value),
  };
}

ExerciseGuide _parseGuide(String key, Object? json) {
  if (json is! Map<String, dynamic>) {
    throw FormatException('Anleitung "$key" ist kein Objekt');
  }
  final steps = _stringList(key, json, 'steps');
  if (steps.isEmpty) {
    throw FormatException('Anleitung "$key" hat keine Schritte');
  }
  return ExerciseGuide(
    steps: steps,
    tips: _stringList(key, json, 'tips'),
    mistakes: _stringList(key, json, 'mistakes'),
  );
}

List<String> _stringList(String key, Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value == null) return const [];
  if (value is! List || value.any((e) => e is! String || e.trim().isEmpty)) {
    throw FormatException('Anleitung "$key": "$field" ist ungültig');
  }
  return List.unmodifiable(value.cast<String>());
}
