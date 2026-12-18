import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'db.g.dart';

/// Ein-Zeilen-Tabelle mit dem Nutzerprofil (id = 1).
class Profiles extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  RealColumn get heightCm => real().nullable()();
  RealColumn get targetWeightKg => real().nullable()();
  TextColumn get fitnessStart => text()();

  /// Komma-getrennte Namen aus [Equipment].
  TextColumn get equipment => text().withDefault(const Constant(''))();

  /// Bit 0 = Montag … Bit 6 = Sonntag.
  IntColumn get trainingDaysMask => integer()();

  /// Minuten nach Mitternacht.
  IntColumn get reminderMinutes => integer().withDefault(const Constant(18 * 60))();
  BoolColumn get remindersEnabled => boolean().withDefault(const Constant(true))();
  BoolColumn get lateReminder => boolean().withDefault(const Constant(true))();
  IntColumn get xp => integer().withDefault(const Constant(0))();
  IntColumn get streakCurrent => integer().withDefault(const Constant(0))();
  IntColumn get streakBest => integer().withDefault(const Constant(0))();
  IntColumn get streakFreezes => integer().withDefault(const Constant(0))();
  DateTimeColumn get streakCheckedUntil => dateTime()();
  DateTimeColumn get lastWorkoutDay => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class CategoryLevels extends Table {
  TextColumn get category => text()();
  RealColumn get level => real()();

  @override
  Set<Column> get primaryKey => {category};
}

class WorkoutSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get day => dateTime()();
  DateTimeColumn get finishedAt => dateTime()();
  IntColumn get durationSeconds => integer()();
  IntColumn get xp => integer()();
  TextColumn get feedback => text().nullable()();
  BoolColumn get trainingDay => boolean()();
}

class SessionExercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(WorkoutSessions, #id)();
  TextColumn get exerciseId => text()();
  TextColumn get role => text()();
  RealColumn get volume => real()();
  IntColumn get sets => integer()();
  BoolColumn get completed => boolean()();
}

class WeightEntries extends Table {
  DateTimeColumn get day => dateTime()();
  RealColumn get kg => real()();

  @override
  Set<Column> get primaryKey => {day};
}

class UnlockedAchievements extends Table {
  TextColumn get id => text()();
  DateTimeColumn get unlockedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Tage, die durch einen Streak-Schutz gerettet wurden (für den Kalender).
class FrozenDays extends Table {
  DateTimeColumn get day => dateTime()();

  @override
  Set<Column> get primaryKey => {day};
}

@DriftDatabase(
  tables: [
    Profiles,
    CategoryLevels,
    WorkoutSessions,
    SessionExercises,
    WeightEntries,
    UnlockedAchievements,
    FrozenDays,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _open() => LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'duosporto.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
