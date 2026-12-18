import 'dart:math';

class XpBreakdown {
  const XpBreakdown(this.items);
  final List<(String, int)> items;
  int get total => items.fold(0, (a, e) => a + e.$2);
}

class Xp {
  static const perWorkout = 20;
  static const perExercise = 3;
  static const feedbackBonus = 2;
  static const extraDayBonus = 10;
  static const weightEntry = 5;

  static XpBreakdown forWorkout({
    required int completedExercises,
    required int totalExercises,
    required bool gaveFeedback,
    required bool isTrainingDay,
    required int newStreak,
    required bool streakCounted,
  }) {
    final items = <(String, int)>[
      ('Einheit geschafft', perWorkout),
      ('$completedExercises Übungen', completedExercises * perExercise),
    ];
    if (completedExercises == totalExercises && totalExercises > 0) {
      items.add(('Alles durchgezogen', 10));
    }
    if (gaveFeedback) items.add(('Feedback gegeben', feedbackBonus));
    if (!isTrainingDay && streakCounted) {
      items.add(('Bonustag!', extraDayBonus));
    }
    if (streakCounted && newStreak > 1) {
      items.add(('Streak $newStreak', min(25, newStreak * 2)));
    }
    return XpBreakdown(items);
  }

  /// XP, die für Level [level] insgesamt nötig sind (Level 1 = 0 XP).
  static int thresholdFor(int level) => 25 * (level - 1) * level;

  static int levelFor(int xp) {
    var level = 1;
    while (thresholdFor(level + 1) <= xp) {
      level++;
    }
    return level;
  }

  /// Fortschritt (0..1) innerhalb des aktuellen Levels.
  static double progressInLevel(int xp) {
    final l = levelFor(xp);
    final start = thresholdFor(l);
    final end = thresholdFor(l + 1);
    return (xp - start) / (end - start);
  }
}
