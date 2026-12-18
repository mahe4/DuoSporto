import 'package:duosporto/domain/equipment.dart';
import 'package:duosporto/domain/exercise_catalog.dart';
import 'package:duosporto/domain/progression.dart';
import 'package:duosporto/domain/streak.dart';
import 'package:duosporto/domain/workout_generator.dart';
import 'package:duosporto/domain/xp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WorkoutGenerator', () {
    final gen = WorkoutGenerator();
    const owned = {Equipment.matte, Equipment.rudermaschine};

    test('Level 1: genau 3 Hauptübungen, nur passende Geräte', () {
      for (var i = 0; i < 60; i++) {
        final w = gen.generate(
          equipment: owned,
          levels: Progression.initialLevels(FitnessStart.einsteiger),
          date: DateTime(2026, 1, 1).add(Duration(days: i)),
        );
        expect(w.main.length, 3);
        for (final p in w.exercises) {
          expect(owned.containsAll(p.exercise.equipment), isTrue,
              reason: p.exercise.id);
          expect(p.exercise.minLevel <= 1, isTrue, reason: p.exercise.id);
        }
        expect(w.main.first.exercise.category, ExerciseCategory.cardio);
        expect(w.main.first.exercise.family, 'rudern');
        expect(w.byRole(ExerciseRole.warmup), isNotEmpty);
        expect(w.byRole(ExerciseRole.cooldown), isNotEmpty);
        expect(w.estimatedMinutes, lessThanOrEqualTo(15));
      }
    });

    test('ohne Geräte gibt es trotzdem eine vollständige Einheit', () {
      final w = gen.generate(
        equipment: {},
        levels: Progression.initialLevels(FitnessStart.einsteiger),
        date: DateTime(2026, 3, 3),
      );
      expect(w.main.length, 3);
      expect(w.exercises.every((p) => p.exercise.equipment.isEmpty), isTrue);
    });

    test('gleicher Tag -> gleiche Einheit', () {
      final a = gen.generate(equipment: owned, levels: Progression.initialLevels(FitnessStart.etwas), date: DateTime(2026, 5, 5, 8));
      final b = gen.generate(equipment: owned, levels: Progression.initialLevels(FitnessStart.etwas), date: DateTime(2026, 5, 5, 20));
      expect(a.exercises.map((e) => e.exercise.id), b.exercises.map((e) => e.exercise.id));
    });

    test('höheres Level -> mehr Übungen, schwerere Varianten', () {
      final levels = {for (final c in ExerciseCategory.trainable) c: 14.0};
      final w = gen.generate(equipment: owned, levels: levels, date: DateTime(2026, 2, 2));
      expect(w.main.length, 6);
      final families = w.main.map((e) => e.exercise.familyKey).toList();
      expect(families.toSet().length, families.length);
      final rowing = w.main.where((e) => e.exercise.family == 'rudern');
      for (final r in rowing) {
        expect(r.exercise.id, 'rudern_distanz');
      }
    });
  });

  group('Progression', () {
    test('WorkoutFeedback ändert nur trainierte Kategorien', () {
      final start = Progression.initialLevels(FitnessStart.einsteiger);
      final easy = Progression.applyFeedback(start, [ExerciseCategory.cardio], WorkoutFeedback.zuLeicht);
      expect(easy[ExerciseCategory.cardio], 2.0);
      expect(easy[ExerciseCategory.core], 1.0);
      final ok = Progression.applyFeedback(start, [ExerciseCategory.core], WorkoutFeedback.passend);
      expect(ok[ExerciseCategory.core], 1.5);
      final hard = Progression.applyFeedback(start, [ExerciseCategory.core], WorkoutFeedback.zuSchwer);
      expect(hard[ExerciseCategory.core], 1.0, reason: 'nie unter 1');
    });

    test('Volumen steigt mit dem Level', () {
      final row = exercisesById['rudern_locker']!;
      expect(Progression.volumeFor(row, 1), 5);
      expect(Progression.volumeFor(row, 5), 7);
      final plank = exercisesById['knie_plank']!;
      expect(Progression.volumeFor(plank, 1), 15);
      expect(Progression.volumeFor(plank, 3) % 5, 0);
    });

    test('Deload nach langer Pause', () {
      final l = {for (final c in ExerciseCategory.trainable) c: 6.0};
      expect(Progression.applyDeload(l, 5)[ExerciseCategory.core], 6.0);
      expect(Progression.applyDeload(l, 10)[ExerciseCategory.core], 5.0);
      expect(Progression.applyDeload(l, 100)[ExerciseCategory.core], 2.0);
    });
  });

  group('Streak', () {
    // Mo, Mi, Fr
    final days = TrainingDays.fromWeekdays([1, 3, 5]);
    // 2026-01-05 ist ein Montag
    final mon = DateTime(2026, 1, 5);

    StreakState fresh() => StreakState(current: 0, best: 0, freezes: 0, checkedUntil: mon.subtract(const Duration(days: 1)));

    test('Ruhetage unterbrechen den Streak nicht', () {
      var s = StreakLogic.registerWorkout(fresh(), mon).state; // Mo
      s = StreakLogic.reconcile(state: s, days: days, workoutDays: {mon}, today: mon.add(const Duration(days: 2))).state; // Mi, Di war Ruhetag
      expect(s.current, 1);
    });

    test('Verpasster Sporttag ohne Schutz setzt Streak zurück', () {
      var s = StreakLogic.registerWorkout(fresh(), mon).state;
      final r = StreakLogic.reconcile(state: s, days: days, workoutDays: {mon}, today: mon.add(const Duration(days: 3))); // Do, Mi verpasst
      expect(r.state.current, 0);
      expect(r.lost, 1);
    });

    test('Schutz rettet den Streak', () {
      var s = fresh().copyWith(freezes: 1);
      s = StreakLogic.registerWorkout(s, mon).state;
      final r = StreakLogic.reconcile(state: s, days: days, workoutDays: {mon}, today: mon.add(const Duration(days: 3)));
      expect(r.state.current, 1);
      expect(r.state.freezes, 0);
      expect(r.frozenDays, [DateTime(2026, 1, 7)]);
    });

    test('Zweite Einheit am selben Tag zählt nicht doppelt, 7er gibt Schutz', () {
      var s = fresh();
      for (var i = 0; i < 7; i++) {
        s = StreakLogic.registerWorkout(s, mon.add(Duration(days: i))).state;
      }
      expect(s.current, 7);
      expect(s.freezes, 1);
      final again = StreakLogic.registerWorkout(s, mon.add(const Duration(days: 6)));
      expect(again.counted, isFalse);
      expect(again.state.current, 7);
    });
  });

  test('XP-Level-Kurve', () {
    expect(Xp.levelFor(0), 1);
    expect(Xp.levelFor(49), 1);
    expect(Xp.levelFor(50), 2);
    expect(Xp.levelFor(150), 3);
    expect(Xp.progressInLevel(100), closeTo(0.5, 0.001));
  });

  group('Muskelgruppen', () {
    final gen = WorkoutGenerator();
    final start = Progression.initialLevels(FitnessStart.einsteiger);
    List<DateTime> days() =>
        [for (var i = 0; i < 60; i++) DateTime(2026, 1, 1).add(Duration(days: i))];

    test('jede Haupt- und Ausdauerübung hat Muskelgruppen', () {
      for (final e in exerciseCatalog.where((e) => e.roles.contains(ExerciseRole.main))) {
        expect(e.muscles, isNotEmpty, reason: e.id);
      }
    });

    test('Ausdauer bleibt eigener Block, zählt aber zur Abdeckung', () {
      for (final d in days()) {
        final w = gen.generate(equipment: {Equipment.matte, Equipment.rudermaschine}, levels: start, date: d);
        expect(w.main.first.exercise.category, ExerciseCategory.cardio);
        expect(w.main.skip(1).every((p) => p.exercise.isStrength), isTrue);
        final row = w.main.first.exercise.muscles;
        expect(w.coveredMuscles.containsAll(row), isTrue);
        // Jede Kraftübung bringt mindestens eine neue Gruppe dazu.
        final seen = {...row};
        for (final p in w.main.skip(1)) {
          expect(p.exercise.muscles.difference(seen), isNotEmpty, reason: '${d.day}.${d.month}: ${p.exercise.id}');
          seen.addAll(p.exercise.muscles);
        }
      }
    });

    test('Rudern + 2 Kraftübungen decken viele Gruppen ab', () {
      for (final d in days()) {
        final w = gen.generate(equipment: {Equipment.matte, Equipment.rudermaschine}, levels: start, date: d);
        expect(w.coveredMuscles.length, greaterThanOrEqualTo(7), reason: w.main.map((p) => p.exercise.id).join(','));
      }
    });

    test('lange nicht trainierte Gruppen werden bevorzugt', () {
      int hits(Map<MuscleGroup, int> recent) => days().where((d) {
        final w = gen.generate(equipment: {Equipment.matte, Equipment.rudermaschine}, levels: start, date: d, recentMuscles: recent);
        return w.coveredMuscles.contains(MuscleGroup.seitlicherRumpf) ||
            w.coveredMuscles.contains(MuscleGroup.waden);
      }).length;
      final neutral = hits({});
      final pushed = hits({
        for (final m in MuscleGroup.values)
          if (m != MuscleGroup.seitlicherRumpf && m != MuscleGroup.waden) m: 5,
      });
      expect(pushed, greaterThan(neutral));
    });
  });

  test('Laufband: Tempo steigt mit dem Level, lockeres Gehen ohne Vorgabe', () {
    final gehen = exercisesById['laufband_gehen']!;
    expect(Progression.intensityHint(gehen, 1), '5,0 km/h · 1 % Steigung');
    expect(Progression.intensityHint(gehen, 9), '6,0 km/h · 5 % Steigung');
    expect(Progression.intensityHint(gehen, 30), '6,5 km/h · 8 % Steigung');
    expect(Progression.intensityHint(exercisesById['laufband_joggen']!, 10), '8,0 km/h · 1 % Steigung');
    expect(Progression.intensityHint(exercisesById['laufband_einlaufen']!, 10), isNull);
    final w = WorkoutGenerator().generate(
      equipment: {Equipment.laufband},
      levels: Progression.initialLevels(FitnessStart.einsteiger),
      date: DateTime(2026, 12, 18),
    );
    expect(w.main.first.exercise.id, 'laufband_gehen');
    expect(w.main.first.hint, isNotNull);
  });
}
