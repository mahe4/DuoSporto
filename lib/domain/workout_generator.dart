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
    this.hint,
  });

  final Exercise exercise;

  /// Zusätzliche Vorgabe, z.B. Laufband-Tempo und Steigung.
  final String? hint;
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

  /// Alle Muskelgruppen, die der Hauptteil anspricht (Ausdauer inklusive).
  Set<MuscleGroup> get coveredMuscles =>
      {for (final p in main) ...p.exercise.muscles};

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
    Map<MuscleGroup, int> recentMuscles = const {},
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
    // Ausdauer kommt immer als eigener Block; ihre Muskelgruppen zählen
    // aber bei der Abdeckung mit. Die Kraftübungen werden danach so
    // gewählt, dass sie möglichst viele noch offene Muskelgruppen treffen.
    final mainCount = Progression.mainExerciseCount(avg);
    final cardioCount = mainCount >= 5 ? 2 : 1;
    final covered = <MuscleGroup>{};

    PlannedExercise plan(Exercise e) {
      final level = levelOf(e.category);
      final isCardio = e.category == ExerciseCategory.cardio;
      return PlannedExercise(
        exercise: e,
        role: ExerciseRole.main,
        volume: Progression.volumeFor(e, level),
        sets: isCardio || e.metric == Metric.minutes ? 1 : sets,
        hint: Progression.intensityHint(e, level),
      );
    }

    final mainPicks = <PlannedExercise>[];
    for (var c = 0; c < cardioCount; c++) {
      var candidates = _bestVariantPerFamily(
        available.where(
          (e) =>
              e.category == ExerciseCategory.cardio &&
              e.roles.contains(ExerciseRole.main) &&
              !usedFamilies.contains(e.familyKey),
        ),
        levelOf(ExerciseCategory.cardio),
      );
      // Erster Ausdauerblock: vorhandene Geräte (z.B. Rudermaschine) nutzen.
      if (c == 0) {
        final withMachine = candidates.where((e) => e.equipment.isNotEmpty).toList();
        if (withMachine.isNotEmpty) candidates = withMachine;
      }
      final picked = _pickWeighted(candidates, 1, rng);
      if (picked.isEmpty) continue;
      usedFamilies.add(picked.first.familyKey);
      covered.addAll(picked.first.muscles);
      mainPicks.add(plan(picked.first));
    }

    final strengthPicks = <PlannedExercise>[];
    while (strengthPicks.length < mainCount - cardioCount) {
      final candidates = _bestVariantPerFamily(
        available.where(
          (e) =>
              e.isStrength &&
              e.roles.contains(ExerciseRole.main) &&
              !usedFamilies.contains(e.familyKey),
        ),
        0, // Level je Übung prüfen (Kategorie-Level), siehe unten
        levelFor: (e) => levelOf(e.category),
      );
      if (candidates.isEmpty) break;
      double score(Exercise e) => e.muscles
          .where((m) => !covered.contains(m))
          .fold(0.0, (a, m) => a + _muscleWeight(m, recentMuscles));
      final best = candidates.map(score).reduce(max);
      final top = candidates.where((e) => score(e) >= best - 1e-9).toList();
      final e = _pickWeighted(top, 1, rng).first;
      usedFamilies.add(e.familyKey);
      covered.addAll(e.muscles);
      strengthPicks.add(plan(e));
    }

    // Reihenfolge: erster Ausdauerblock, Kraft, ggf. zweiter Ausdauerblock.
    result.addAll(mainPicks.take(1));
    result.addAll(strengthPicks);
    result.addAll(mainPicks.skip(1));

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

  /// Gewicht einer noch offenen Muskelgruppe: Gruppen, die in den letzten
  /// Einheiten selten dran waren, zählen mehr (2,0 → 1,5 → 1,33 …).
  static double _muscleWeight(MuscleGroup m, Map<MuscleGroup, int> recent) =>
      1 + 1 / (1 + (recent[m] ?? 0));

  /// Pro Familie die schwerste freigeschaltete Variante.
  List<Exercise> _bestVariantPerFamily(
    Iterable<Exercise> list,
    double level, {
    double Function(Exercise e)? levelFor,
  }) {
    final best = <String, Exercise>{};
    for (final e in list) {
      if (e.minLevel > (levelFor?.call(e) ?? level)) continue;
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
