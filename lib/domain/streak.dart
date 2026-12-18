/// Reine Streak-Logik (ohne Datenbank), damit sie gut testbar ist.
///
/// Regeln:
/// * Jeder Tag mit mindestens einer Einheit zählt +1 (auch Zusatztage).
/// * Ruhetage (keine geplanten Sporttage) unterbrechen den Streak nicht.
/// * Ein verpasster Sporttag verbraucht einen Streak-Schutz, sonst ist der
///   Streak weg.
/// * Alle 7 Streak-Tage gibt es einen Schutz dazu (max. [maxFreezes]).
library;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Wochentage als Bitmaske: Bit 0 = Montag … Bit 6 = Sonntag.
class TrainingDays {
  const TrainingDays(this.mask);
  final int mask;

  static TrainingDays fromWeekdays(Iterable<int> weekdays) {
    var m = 0;
    for (final w in weekdays) {
      m |= 1 << (w - 1);
    }
    return TrainingDays(m);
  }

  bool isTrainingDay(DateTime d) => (mask & (1 << (d.weekday - 1))) != 0;

  List<int> get weekdays => [
    for (var w = 1; w <= 7; w++)
      if ((mask & (1 << (w - 1))) != 0) w,
  ];

  int get perWeek => weekdays.length;
}

class StreakState {
  const StreakState({
    required this.current,
    required this.best,
    required this.freezes,
    required this.checkedUntil,
    this.lastWorkoutDay,
  });

  final int current;
  final int best;
  final int freezes;

  /// Bis einschließlich diesem Tag wurden verpasste Tage ausgewertet.
  final DateTime checkedUntil;
  final DateTime? lastWorkoutDay;

  StreakState copyWith({
    int? current,
    int? best,
    int? freezes,
    DateTime? checkedUntil,
    DateTime? lastWorkoutDay,
  }) => StreakState(
    current: current ?? this.current,
    best: best ?? this.best,
    freezes: freezes ?? this.freezes,
    checkedUntil: checkedUntil ?? this.checkedUntil,
    lastWorkoutDay: lastWorkoutDay ?? this.lastWorkoutDay,
  );
}

class ReconcileResult {
  const ReconcileResult(this.state, {this.frozenDays = const [], this.lost = 0});
  final StreakState state;

  /// Tage, die durch einen Schutz gerettet wurden.
  final List<DateTime> frozenDays;

  /// Länge des verlorenen Streaks (0 = nichts verloren).
  final int lost;
}

class WorkoutStreakResult {
  const WorkoutStreakResult(this.state, {required this.counted, required this.earnedFreeze});
  final StreakState state;

  /// false, wenn heute schon eine Einheit gezählt wurde.
  final bool counted;
  final bool earnedFreeze;
}

class StreakLogic {
  static const maxFreezes = 2;
  static const freezeEvery = 7;

  /// Wertet alle Tage zwischen dem letzten Check und gestern aus.
  static ReconcileResult reconcile({
    required StreakState state,
    required TrainingDays days,
    required Set<DateTime> workoutDays,
    required DateTime today,
  }) {
    final yesterday = dateOnly(today).subtract(const Duration(days: 1));
    var current = state.current;
    var freezes = state.freezes;
    var lost = 0;
    final frozen = <DateTime>[];
    var d = dateOnly(state.checkedUntil).add(const Duration(days: 1));
    while (!d.isAfter(yesterday)) {
      if (days.isTrainingDay(d) && !workoutDays.contains(d)) {
        if (current > 0) {
          if (freezes > 0) {
            freezes--;
            frozen.add(d);
          } else {
            lost = current;
            current = 0;
          }
        }
      }
      d = DateTime(d.year, d.month, d.day + 1);
    }
    final newCheckedUntil = yesterday.isAfter(state.checkedUntil)
        ? yesterday
        : state.checkedUntil;
    return ReconcileResult(
      state.copyWith(
        current: current,
        freezes: freezes,
        checkedUntil: newCheckedUntil,
      ),
      frozenDays: frozen,
      lost: lost,
    );
  }

  /// Bucht eine abgeschlossene Einheit am Tag [day].
  static WorkoutStreakResult registerWorkout(StreakState state, DateTime day) {
    final d = dateOnly(day);
    if (state.lastWorkoutDay != null && dateOnly(state.lastWorkoutDay!) == d) {
      return WorkoutStreakResult(state, counted: false, earnedFreeze: false);
    }
    final current = state.current + 1;
    var freezes = state.freezes;
    var earned = false;
    if (current % freezeEvery == 0 && freezes < maxFreezes) {
      freezes++;
      earned = true;
    }
    return WorkoutStreakResult(
      state.copyWith(
        current: current,
        best: current > state.best ? current : state.best,
        freezes: freezes,
        lastWorkoutDay: d,
      ),
      counted: true,
      earnedFreeze: earned,
    );
  }
}
