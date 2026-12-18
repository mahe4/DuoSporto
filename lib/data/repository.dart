import 'package:drift/drift.dart';

import '../domain/achievements.dart';
import '../domain/equipment.dart';
import '../domain/exercise_catalog.dart';
import '../domain/progression.dart';
import '../domain/streak.dart';
import '../domain/workout_generator.dart';
import '../domain/xp.dart';
import 'db.dart';

class OnboardingData {
  OnboardingData({
    this.name = '',
    Set<Equipment>? equipment,
    this.fitness = FitnessStart.einsteiger,
    Set<int>? weekdays,
    this.reminderMinutes = 18 * 60,
    this.heightCm,
    this.weightKg,
    this.targetWeightKg,
  }) : equipment = equipment ?? {},
       weekdays = weekdays ?? {1, 3, 5};

  String name;
  Set<Equipment> equipment;
  FitnessStart fitness;
  Set<int> weekdays;
  int reminderMinutes;
  double? heightCm;
  double? weightKg;
  double? targetWeightKg;
}

/// Ergebnis einer abgeschlossenen Einheit – für den Feier-Bildschirm.
class FinishResult {
  const FinishResult({
    required this.xp,
    required this.streakBefore,
    required this.streakAfter,
    required this.streakCounted,
    required this.earnedFreeze,
    required this.levelBefore,
    required this.levelAfter,
    required this.newAchievements,
    required this.feedback,
  });

  final XpBreakdown xp;
  final int streakBefore;
  final int streakAfter;
  final bool streakCounted;
  final bool earnedFreeze;
  final int levelBefore;
  final int levelAfter;
  final List<Achievement> newAchievements;
  final WorkoutFeedback? feedback;
}

class WeightResult {
  const WeightResult(this.xp, this.newAchievements);
  final int xp;
  final List<Achievement> newAchievements;
}

/// Alles, was die Oberfläche zum Anzeigen braucht.
class AppSnapshot {
  const AppSnapshot({
    required this.profile,
    required this.equipment,
    required this.levels,
    required this.days,
    required this.today,
    required this.todayWorkout,
    required this.doneToday,
    required this.sessions,
    required this.workoutDays,
    required this.frozenDays,
    required this.weights,
    required this.unlocked,
    required this.stats,
    required this.lostStreak,
    required this.weekMuscles,
  });

  final Profile profile;
  final Set<Equipment> equipment;

  /// Effektive Level (inkl. Pausen-Rückstufung).
  final LevelMap levels;
  final TrainingDays days;
  final DateTime today;
  final Workout todayWorkout;
  final bool doneToday;
  final List<WorkoutSession> sessions;
  final Set<DateTime> workoutDays;
  final Set<DateTime> frozenDays;
  final List<WeightEntry> weights;
  final Map<String, DateTime> unlocked;
  final Stats stats;

  /// > 0, wenn beim Öffnen ein Streak verloren ging.
  final int lostStreak;

  /// Wie oft jede Muskelgruppe in den letzten 7 Tagen (inkl. heute) dran war.
  final Map<MuscleGroup, int> weekMuscles;

  bool get isTrainingDay => days.isTrainingDay(today);
  int get userLevel => Xp.levelFor(profile.xp);
}

class Repository {
  Repository(this.db, {WorkoutGenerator? generator})
    : generator = generator ?? WorkoutGenerator();

  final AppDatabase db;
  final WorkoutGenerator generator;

  static const _profileId = 1;

  Future<Profile?> profile() =>
      (db.select(db.profiles)..where((t) => t.id.equals(_profileId)))
          .getSingleOrNull();

  Future<void> createProfile(OnboardingData data, DateTime now) async {
    final today = dateOnly(now);
    await db.transaction(() async {
      await db.into(db.profiles).insertOnConflictUpdate(
        ProfilesCompanion.insert(
          id: const Value(_profileId),
          name: data.name.trim().isEmpty ? 'Sportskanone' : data.name.trim(),
          heightCm: Value(data.heightCm),
          targetWeightKg: Value(data.targetWeightKg),
          fitnessStart: data.fitness.name,
          equipment: Value(data.equipment.map((e) => e.name).join(',')),
          trainingDaysMask: TrainingDays.fromWeekdays(data.weekdays).mask,
          reminderMinutes: Value(data.reminderMinutes),
          streakCheckedUntil: today.subtract(const Duration(days: 1)),
          createdAt: now,
        ),
      );
      await _saveLevels(Progression.initialLevels(data.fitness));
      if (data.weightKg != null) {
        await db.into(db.weightEntries).insertOnConflictUpdate(
          WeightEntriesCompanion.insert(day: today, kg: data.weightKg!),
        );
      }
    });
  }

  Future<void> _saveLevels(LevelMap levels) async {
    for (final e in levels.entries) {
      await db.into(db.categoryLevels).insertOnConflictUpdate(
        CategoryLevelsCompanion.insert(category: e.key.name, level: e.value),
      );
    }
  }

  Future<LevelMap> _storedLevels() async {
    final rows = await db.select(db.categoryLevels).get();
    final map = <ExerciseCategory, double>{
      for (final c in ExerciseCategory.trainable) c: Progression.minLevel,
    };
    for (final r in rows) {
      map[ExerciseCategory.byName(r.category)] = r.level;
    }
    return map;
  }

  static Set<Equipment> parseEquipment(String csv) => csv
      .split(',')
      .map(Equipment.byName)
      .whereType<Equipment>()
      .toSet();

  StreakState _streakOf(Profile p) => StreakState(
    current: p.streakCurrent,
    best: p.streakBest,
    freezes: p.streakFreezes,
    checkedUntil: dateOnly(p.streakCheckedUntil),
    lastWorkoutDay: p.lastWorkoutDay == null ? null : dateOnly(p.lastWorkoutDay!),
  );

  Future<void> _saveStreak(StreakState s) =>
      (db.update(db.profiles)..where((t) => t.id.equals(_profileId))).write(
        ProfilesCompanion(
          streakCurrent: Value(s.current),
          streakBest: Value(s.best),
          streakFreezes: Value(s.freezes),
          streakCheckedUntil: Value(s.checkedUntil),
          lastWorkoutDay: Value(s.lastWorkoutDay),
        ),
      );

  Future<Set<DateTime>> _workoutDays() async {
    final rows = await db.select(db.workoutSessions).get();
    return rows.map((r) => dateOnly(r.day)).toSet();
  }

  LevelMap _effectiveLevels(LevelMap stored, Profile p, DateTime today) {
    final last = p.lastWorkoutDay;
    if (last == null) return stored;
    final days = today.difference(dateOnly(last)).inDays;
    return Progression.applyDeload(stored, days);
  }

  /// Lädt alles und wertet dabei verpasste Tage aus.
  Future<AppSnapshot?> load(DateTime now) async {
    var p = await profile();
    if (p == null) return null;
    final today = dateOnly(now);
    final days = TrainingDays(p.trainingDaysMask);
    final workoutDays = await _workoutDays();

    final reconcile = StreakLogic.reconcile(
      state: _streakOf(p),
      days: days,
      workoutDays: workoutDays,
      today: today,
    );
    if (reconcile.state.checkedUntil != dateOnly(p.streakCheckedUntil) ||
        reconcile.state.current != p.streakCurrent) {
      await _saveStreak(reconcile.state);
      for (final d in reconcile.frozenDays) {
        await db.into(db.frozenDays).insertOnConflictUpdate(
          FrozenDaysCompanion.insert(day: d),
        );
      }
      p = (await profile())!;
    }

    final equipment = parseEquipment(p.equipment);
    final levels = _effectiveLevels(await _storedLevels(), p, today);
    final sessions = await (db.select(db.workoutSessions)
          ..orderBy([(t) => OrderingTerm.desc(t.finishedAt)]))
        .get();
    final weights = await (db.select(db.weightEntries)
          ..orderBy([(t) => OrderingTerm.asc(t.day)]))
        .get();
    final unlocked = {
      for (final a in await db.select(db.unlockedAchievements).get())
        a.id: a.unlockedAt,
    };
    final frozen = (await db.select(db.frozenDays).get())
        .map((f) => dateOnly(f.day))
        .toSet();

    return AppSnapshot(
      profile: p,
      equipment: equipment,
      levels: levels,
      days: days,
      today: today,
      todayWorkout: generator.generate(
        equipment: equipment,
        levels: levels,
        date: today,
        // Nur Tage vor heute: so bleibt die heutige Einheit stabil.
        recentMuscles: await muscleCounts(
          today.subtract(const Duration(days: 7)),
          today.subtract(const Duration(days: 1)),
        ),
      ),
      doneToday: workoutDays.contains(today),
      sessions: sessions,
      workoutDays: workoutDays,
      frozenDays: frozen,
      weights: weights,
      unlocked: unlocked,
      stats: await _stats(p, weights),
      lostStreak: reconcile.lost,
      weekMuscles: await muscleCounts(
        today.subtract(const Duration(days: 6)),
        today,
      ),
    );
  }

  /// Zählt je Muskelgruppe, in wie vielen Einheiten zwischen [from] und
  /// [to] (jeweils einschließlich) sie im Hauptteil trainiert wurde.
  Future<Map<MuscleGroup, int>> muscleCounts(DateTime from, DateTime to) async {
    final sessions = await (db.select(db.workoutSessions)
          ..where((t) => t.day.isBetweenValues(dateOnly(from), dateOnly(to))))
        .get();
    if (sessions.isEmpty) return {};
    final ids = sessions.map((s) => s.id).toList();
    final rows = await (db.select(db.sessionExercises)
          ..where(
            (t) =>
                t.sessionId.isIn(ids) &
                t.completed.equals(true) &
                t.role.equals(ExerciseRole.main.name),
          ))
        .get();
    final perSession = <int, Set<MuscleGroup>>{};
    for (final r in rows) {
      final ex = exercisesById[r.exerciseId];
      if (ex == null) continue;
      perSession.putIfAbsent(r.sessionId, () => {}).addAll(ex.muscles);
    }
    final counts = <MuscleGroup, int>{};
    for (final set in perSession.values) {
      for (final m in set) {
        counts[m] = (counts[m] ?? 0) + 1;
      }
    }
    return counts;
  }

  Future<Stats> _stats(Profile p, List<WeightEntry> weights) async {
    final sessions = await db.select(db.workoutSessions).get();
    final exercises = await (db.select(db.sessionExercises)
          ..where((t) => t.completed.equals(true)))
        .get();
    var rowingMinutes = 0.0, rowingMeters = 0.0, reps = 0.0, squats = 0.0, plank = 0.0;
    for (final row in exercises) {
      final ex = exercisesById[row.exerciseId];
      if (ex == null) continue;
      final amount = row.volume * row.sets * (ex.perSide ? 2 : 1);
      final isRowing = ex.equipment.contains(Equipment.rudermaschine);
      if (isRowing && ex.metric == Metric.minutes) rowingMinutes += amount;
      if (isRowing && ex.metric == Metric.rounds) rowingMinutes += amount * 2;
      if (isRowing && ex.metric == Metric.meters) {
        rowingMeters += amount;
        rowingMinutes += amount / 1000 * 4.5;
      }
      if (ex.metric == Metric.reps) reps += amount;
      if (ex.family == 'kniebeuge' || ex.family == 'goblet') squats += amount;
      if (ex.family == 'plank' && ex.metric == Metric.seconds) plank += amount;
    }
    final weightLost = weights.length < 2
        ? 0.0
        : weights.first.kg - weights.last.kg;
    return Stats(
      totalWorkouts: sessions.length,
      bestStreak: p.streakBest,
      userLevel: Xp.levelFor(p.xp),
      rowingMinutes: rowingMinutes.round(),
      rowingMeters: rowingMeters.round(),
      totalReps: reps.round(),
      squatReps: squats.round(),
      plankSeconds: plank.round(),
      weightEntries: weights.length,
      weightLost: weightLost,
      tooHardButDone: sessions
          .where((s) => s.feedback == WorkoutFeedback.zuSchwer.name)
          .length,
      extraDays: sessions.where((s) => !s.trainingDay).length,
    );
  }

  Future<List<Achievement>> _unlockNew(DateTime now) async {
    final p = (await profile())!;
    final weights = await (db.select(db.weightEntries)
          ..orderBy([(t) => OrderingTerm.asc(t.day)]))
        .get();
    final stats = await _stats(p, weights);
    final already = (await db.select(db.unlockedAchievements).get())
        .map((a) => a.id)
        .toSet();
    final fresh = newlyUnlocked(stats, already);
    for (final a in fresh) {
      await db.into(db.unlockedAchievements).insert(
        UnlockedAchievementsCompanion.insert(id: a.id, unlockedAt: now),
      );
    }
    return fresh;
  }

  Future<void> _addXp(int amount) async {
    await db.customUpdate(
      'UPDATE profiles SET xp = xp + ? WHERE id = ?',
      variables: [Variable.withInt(amount), Variable.withInt(_profileId)],
      updates: {db.profiles},
    );
  }

  /// Speichert eine abgeschlossene Einheit, passt Level, Streak und XP an.
  Future<FinishResult> completeWorkout({
    required AppSnapshot snapshot,
    required Workout workout,
    required List<bool> completed,
    required int durationSeconds,
    required WorkoutFeedback? feedback,
    required DateTime now,
  }) async {
    final today = dateOnly(now);
    return db.transaction(() async {
      final p = (await profile())!;
      final levelBefore = Xp.levelFor(p.xp);
      final isTrainingDay = TrainingDays(p.trainingDaysMask).isTrainingDay(today);

      final streakResult = StreakLogic.registerWorkout(_streakOf(p), today);
      final done = completed.where((c) => c).length;
      final xp = Xp.forWorkout(
        completedExercises: done,
        totalExercises: workout.exercises.length,
        gaveFeedback: feedback != null,
        isTrainingDay: isTrainingDay,
        newStreak: streakResult.state.current,
        streakCounted: streakResult.counted,
      );

      final sessionId = await db.into(db.workoutSessions).insert(
        WorkoutSessionsCompanion.insert(
          day: today,
          finishedAt: now,
          durationSeconds: durationSeconds,
          xp: xp.total,
          feedback: Value(feedback?.name),
          trainingDay: isTrainingDay,
        ),
      );
      for (var i = 0; i < workout.exercises.length; i++) {
        final pe = workout.exercises[i];
        await db.into(db.sessionExercises).insert(
          SessionExercisesCompanion.insert(
            sessionId: sessionId,
            exerciseId: pe.exercise.id,
            role: pe.role.name,
            volume: pe.volume.toDouble(),
            sets: pe.sets,
            completed: completed[i],
          ),
        );
      }

      // Level: Ausgangspunkt sind die effektiven Level (inkl. Rückstufung).
      final trained = [
        for (var i = 0; i < workout.exercises.length; i++)
          if (completed[i] && workout.exercises[i].role == ExerciseRole.main)
            workout.exercises[i].exercise.category,
      ];
      final newLevels = Progression.applyFeedback(
        snapshot.levels,
        trained,
        feedback ?? WorkoutFeedback.passend,
      );
      // Nicht trainierte Kategorien behalten die effektiven Level.
      await _saveLevels(newLevels);

      await _saveStreak(streakResult.state);
      await _addXp(xp.total);
      final newAchievements = await _unlockNew(now);
      final after = (await profile())!;

      return FinishResult(
        xp: xp,
        streakBefore: p.streakCurrent,
        streakAfter: streakResult.state.current,
        streakCounted: streakResult.counted,
        earnedFreeze: streakResult.earnedFreeze,
        levelBefore: levelBefore,
        levelAfter: Xp.levelFor(after.xp),
        newAchievements: newAchievements,
        feedback: feedback,
      );
    });
  }

  /// Gewicht eintragen (ein Wert pro Tag, überschreibbar).
  Future<WeightResult> saveWeight(DateTime day, double kg, DateTime now) async {
    final d = dateOnly(day);
    return db.transaction(() async {
      final existing = await (db.select(db.weightEntries)
            ..where((t) => t.day.equals(d)))
          .getSingleOrNull();
      await db.into(db.weightEntries).insertOnConflictUpdate(
        WeightEntriesCompanion.insert(day: d, kg: kg),
      );
      var xp = 0;
      if (existing == null && d == dateOnly(now)) {
        xp = Xp.weightEntry;
        await _addXp(xp);
      }
      return WeightResult(xp, await _unlockNew(now));
    });
  }

  Future<void> deleteWeight(DateTime day) =>
      (db.delete(db.weightEntries)..where((t) => t.day.equals(dateOnly(day))))
          .go();

  Future<void> updateSettings({
    String? name,
    Set<Equipment>? equipment,
    Set<int>? weekdays,
    int? reminderMinutes,
    bool? remindersEnabled,
    bool? lateReminder,
    double? heightCm,
    double? targetWeightKg,
    bool clearTarget = false,
  }) =>
      (db.update(db.profiles)..where((t) => t.id.equals(_profileId))).write(
        ProfilesCompanion(
          name: name == null ? const Value.absent() : Value(name),
          equipment: equipment == null
              ? const Value.absent()
              : Value(equipment.map((e) => e.name).join(',')),
          trainingDaysMask: weekdays == null
              ? const Value.absent()
              : Value(TrainingDays.fromWeekdays(weekdays).mask),
          reminderMinutes: reminderMinutes == null
              ? const Value.absent()
              : Value(reminderMinutes),
          remindersEnabled: remindersEnabled == null
              ? const Value.absent()
              : Value(remindersEnabled),
          lateReminder:
              lateReminder == null ? const Value.absent() : Value(lateReminder),
          heightCm: heightCm == null ? const Value.absent() : Value(heightCm),
          targetWeightKg: clearTarget
              ? const Value(null)
              : targetWeightKg == null
              ? const Value.absent()
              : Value(targetWeightKg),
        ),
      );

  /// Alle Daten löschen (Neustart).
  Future<void> resetAll() => db.transaction(() async {
    for (final t in db.allTables.toList().reversed) {
      await db.delete(t).go();
    }
  });
}
