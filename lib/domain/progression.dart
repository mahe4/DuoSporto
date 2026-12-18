import 'dart:math';

import 'exercise_catalog.dart';

/// Wie anstrengend die letzte Einheit war.
enum WorkoutFeedback {
  zuLeicht('Zu leicht', '😎'),
  passend('Genau richtig', '👍'),
  zuSchwer('Zu schwer', '🥵');

  const WorkoutFeedback(this.label, this.emoji);
  final String label;
  final String emoji;

  static WorkoutFeedback? byName(String? name) {
    for (final f in WorkoutFeedback.values) {
      if (f.name == name) return f;
    }
    return null;
  }
}

/// Selbsteinschätzung beim Einrichten.
enum FitnessStart {
  einsteiger('Einsteiger', 'Ich mache seit langem keinen Sport', 1),
  etwas('Ein bisschen fit', 'Ich bewege mich ab und zu', 3),
  fit('Fit', 'Ich trainiere regelmäßig', 6);

  const FitnessStart(this.label, this.description, this.startLevel);
  final String label;
  final String description;
  final double startLevel;
}

typedef LevelMap = Map<ExerciseCategory, double>;

class Progression {
  static const double minLevel = 1;
  static const double maxLevel = 30;

  /// Gesamte Volumensteigerung pro WorkoutFeedback (Level-Änderung).
  static double deltaFor(WorkoutFeedback feedback) => switch (feedback) {
    WorkoutFeedback.zuLeicht => 1.0,
    WorkoutFeedback.passend => 0.5,
    WorkoutFeedback.zuSchwer => -0.5,
  };

  static LevelMap initialLevels(FitnessStart start) => {
    for (final c in ExerciseCategory.trainable) c: start.startLevel,
  };

  /// Passt die Level der trainierten Kategorien an das WorkoutFeedback an.
  static LevelMap applyFeedback(
    LevelMap levels,
    Iterable<ExerciseCategory> trained,
    WorkoutFeedback feedback,
  ) {
    final result = Map<ExerciseCategory, double>.of(levels);
    final delta = deltaFor(feedback);
    for (final c in trained.toSet()) {
      if (!ExerciseCategory.trainable.contains(c)) continue;
      final current = result[c] ?? minLevel;
      result[c] = (current + delta).clamp(minLevel, maxLevel).toDouble();
    }
    return result;
  }

  /// Nach längerer Pause etwas zurückfahren, damit der Wiedereinstieg klappt.
  /// Bis 7 Tage Pause: nichts. Danach pro angefangener Woche −1 Level, max. −4.
  static LevelMap applyDeload(LevelMap levels, int daysSinceLast) {
    if (daysSinceLast <= 7) return Map.of(levels);
    final weeks = ((daysSinceLast - 7) / 7).ceil();
    final drop = min(4, weeks).toDouble();
    return {
      for (final e in levels.entries)
        e.key: max(minLevel, e.value - drop),
    };
  }

  /// Volumen einer Übung auf dem gegebenen Kategorie-Level.
  static num volumeFor(Exercise e, double level) {
    final steps = max(0.0, level - e.minLevel);
    final raw = e.base * (1 + e.growth * steps);
    switch (e.metric) {
      case Metric.seconds:
        return max(5, (raw / 5).round() * 5);
      case Metric.meters:
        return max(100, (raw / 100).round() * 100);
      case Metric.minutes:
      case Metric.reps:
      case Metric.rounds:
        return max(1, raw.round());
    }
  }

  /// Tempo-/Steigungsvorgabe für Laufband-Übungen, sonst null.
  /// Steigt langsam mit dem Ausdauer-Level.
  static String? intensityHint(Exercise e, double level) {
    String kmh(double v) =>
        '${((v * 2).round() / 2).toStringAsFixed(1).replaceAll('.', ',')} km/h';
    final steps = max(0.0, level - e.minLevel);
    switch (e.id) {
      case 'laufband_gehen':
        final speed = min(6.5, 5.0 + 0.15 * steps);
        final incline = min(8, 1 + (steps / 2).floor());
        return '${kmh(speed)} · $incline % Steigung';
      case 'laufband_joggen':
        final speed = min(10.0, 7.0 + 0.25 * steps);
        return '${kmh(speed)} · 1 % Steigung';
      default:
        return null;
    }
  }

  /// Anzahl Sätze für Kraftübungen.
  static int setsFor(double averageLevel) {
    if (averageLevel < 6) return 1;
    if (averageLevel < 12) return 2;
    return 3;
  }

  /// Anzahl Hauptübungen: 3 zu Beginn, bis maximal 6.
  static int mainExerciseCount(double averageLevel) =>
      min(6, 3 + ((averageLevel - 1) / 4).floor());

  static double average(LevelMap levels) {
    final values = ExerciseCategory.trainable
        .map((c) => levels[c] ?? minLevel)
        .toList();
    return values.reduce((a, b) => a + b) / values.length;
  }
}
