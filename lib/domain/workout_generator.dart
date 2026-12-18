import 'dart:math';

import 'equipment.dart';
import 'exercise_catalog.dart';
import 'progression.dart';

class PlannedExercise {
  const PlannedExercise({
    required this.exercise,
    required this.role,
    required this.volume,
    required this.sets,
  });

  final Exercise exercise;
  final ExerciseRole role;
  final num volume;
  final int sets;

  String get volumeLabel {
    final side = exercise.perSide ? ' je Seite' : '';
    final prefix = sets > 1 ? '$sets × ' : '';
    return '$prefix$volume ${exercise.metric.unit}$side';
  }

  /// Grobe Dauer in Sekunden (für die Anzeige).
  int get estimatedSeconds {
    final sideFactor = exercise.perSide ? 2 : 1;
    final perSet = switch (exercise.metric) {
      Metric.seconds => volume.toInt(),
      Metric.minutes => volume.toInt() * 60,
      Metric.reps => volume.toInt() * 3,
      Metric.rounds => volume.toInt() * 120,
      Metric.meters => (volume / 1000 * 270).round(),
    };
    final rest = sets > 1 ? (sets - 1) * 45 : 0;
    return perSet * sideFactor * sets + rest;
  }
}

class Workout {
  const Workout(this.exercises);
  final List<PlannedExercise> exercises;

  Iterable<PlannedExercise> byRole(ExerciseRole r) =>
      exercises.where((e) => e.role == r);

  List<PlannedExercise> get main => byRole(ExerciseRole.main).toList();

  Set<ExerciseCategory> get trainedCategories =>
      main.map((e) => e.exercise.category).toSet();

  int get estimatedMinutes {
    final s = exercises.fold<int>(0, (a, e) => a + e.estimatedSeconds + 15);
    return max(1, (s / 60).round());
  }
}

class WorkoutGenerator {
  WorkoutGenerator({List<Exercise>? catalog})
    : catalog = catalog ?? exerciseCatalog;

  final List<Exercise> catalog;

  /// Erzeugt die Einheit für [date]. Gleiche Eingaben → gleiche Einheit.
  Workout generate({
    required Set<Equipment> equipment,
    required LevelMap levels,
    required DateTime date,
  }) {
    final dayIndex =
        DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    final rng = Random(dayIndex * 7919 + equipment.length);
    final available = catalog.where((e) => e.isAvailableWith(equipment));
    final avg = Progression.average(levels);
    final sets = Progression.setsFor(avg);
    final usedFamilies = <String>{};
    final result = <PlannedExercise>[];

    double levelOf(ExerciseCategory c) => levels[c] ?? Progression.minLevel;

    // --- Aufwärmen ---
    final warmups = available
        .where((e) => e.roles.contains(ExerciseRole.warmup))
        .toList();
    final warmupCount = avg < 6 ? 1 : 2;
    for (final e in _pickWeighted(warmups, warmupCount, rng)) {
      result.add(PlannedExercise(
        exercise: e,
        role: ExerciseRole.warmup,
        volume: Progression.volumeFor(e, 1),
        sets: 1,
      ));
    }

    // --- Hauptteil ---
    final mainCount = Progression.mainExerciseCount(avg);
    // Rotierende Reihenfolge der Kraftkategorien je Tag.
    const strength = [
      ExerciseCategory.unterkoerper,
      ExerciseCategory.oberkoerper,
      ExerciseCategory.core,
    ];
    final offset = dayIndex % strength.length;
    final slots = <ExerciseCategory>[ExerciseCategory.cardio];
    var i = 0;
    while (slots.length < mainCount) {
      // Ab 5 Übungen gibt es einen zweiten Ausdauerblock.
      if (slots.length == 4 && mainCount >= 5) {
        slots.add(ExerciseCategory.cardio);
      } else {
        slots.add(strength[(offset + i) % strength.length]);
        i++;
      }
    }

    for (final (slot, category) in slots.indexed) {
      final level = levelOf(category);
      var candidates = _bestVariantPerFamily(
        available.where(
          (e) =>
              e.category == category &&
              e.roles.contains(ExerciseRole.main) &&
              !usedFamilies.contains(e.familyKey),
        ),
        level,
      );
      // Erster Ausdauerblock: vorhandene Geräte (z.B. Rudermaschine) nutzen.
      if (slot == 0) {
        final withMachine = candidates.where((e) => e.equipment.isNotEmpty).toList();
        if (withMachine.isNotEmpty) candidates = withMachine;
      }
      final picked = _pickWeighted(candidates, 1, rng);
      if (picked.isEmpty) continue;
      final e = picked.first;
      usedFamilies.add(e.familyKey);
      final isCardio = category == ExerciseCategory.cardio;
      result.add(PlannedExercise(
        exercise: e,
        role: ExerciseRole.main,
        volume: Progression.volumeFor(e, level),
        sets: isCardio || e.metric == Metric.minutes ? 1 : sets,
      ));
    }

    // --- Cooldown ---
    final cooldowns = available
        .where((e) => e.roles.contains(ExerciseRole.cooldown))
        .where((e) => !result.any((r) => r.exercise.id == e.id))
        .toList();
    final cooldownCount = avg < 6 ? 1 : 2;
    for (final e in _pickWeighted(cooldowns, cooldownCount, rng)) {
      result.add(PlannedExercise(
        exercise: e,
        role: ExerciseRole.cooldown,
        volume: Progression.volumeFor(e, 1),
        sets: 1,
      ));
    }

    return Workout(result);
  }

  /// Pro Familie die schwerste freigeschaltete Variante.
  List<Exercise> _bestVariantPerFamily(Iterable<Exercise> list, double level) {
    final best = <String, Exercise>{};
    for (final e in list) {
      if (e.minLevel > level) continue;
      final current = best[e.familyKey];
      if (current == null || e.minLevel > current.minLevel) {
        best[e.familyKey] = e;
      }
    }
    return best.values.toList();
  }

  List<Exercise> _pickWeighted(List<Exercise> pool, int count, Random rng) {
    final remaining = List.of(pool);
    final picked = <Exercise>[];
    while (picked.length < count && remaining.isNotEmpty) {
      final total = remaining.fold<int>(0, (a, e) => a + e.weight);
      var roll = rng.nextInt(total);
      for (final e in remaining) {
        roll -= e.weight;
        if (roll < 0) {
          picked.add(e);
          remaining.remove(e);
          break;
        }
      }
    }
    return picked;
  }
}
