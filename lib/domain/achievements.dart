/// Kennzahlen, aus denen Abzeichen berechnet werden.
class Stats {
  const Stats({
    this.totalWorkouts = 0,
    this.bestStreak = 0,
    this.userLevel = 1,
    this.rowingMinutes = 0,
    this.rowingMeters = 0,
    this.totalReps = 0,
    this.squatReps = 0,
    this.plankSeconds = 0,
    this.weightEntries = 0,
    this.weightLost = 0,
    this.tooHardButDone = 0,
    this.extraDays = 0,
  });

  final int totalWorkouts;
  final int bestStreak;
  final int userLevel;
  final int rowingMinutes;
  final int rowingMeters;
  final int totalReps;
  final int squatReps;
  final int plankSeconds;
  final int weightEntries;
  final double weightLost;
  final int tooHardButDone;
  final int extraDays;
}

class Achievement {
  const Achievement(this.id, this.emoji, this.title, this.description, this.check);
  final String id;
  final String emoji;
  final String title;
  final String description;
  final bool Function(Stats s) check;
}

final List<Achievement> achievements = [
  Achievement('first', '🎉', 'Der erste Schritt', 'Erste Einheit geschafft', (s) => s.totalWorkouts >= 1),
  Achievement('w5', '🖐️', 'Fünf gewinnt', '5 Einheiten absolviert', (s) => s.totalWorkouts >= 5),
  Achievement('w25', '🏅', 'Dranbleiber', '25 Einheiten absolviert', (s) => s.totalWorkouts >= 25),
  Achievement('w100', '🏆', 'Hundert!', '100 Einheiten absolviert', (s) => s.totalWorkouts >= 100),
  Achievement('s3', '🔥', 'Angezündet', '3er-Streak', (s) => s.bestStreak >= 3),
  Achievement('s7', '🔥', 'Eine Woche Feuer', '7er-Streak', (s) => s.bestStreak >= 7),
  Achievement('s30', '🌋', 'Vulkan', '30er-Streak', (s) => s.bestStreak >= 30),
  Achievement('l5', '⭐', 'Aufsteiger', 'Level 5 erreicht', (s) => s.userLevel >= 5),
  Achievement('l10', '🌟', 'Profi', 'Level 10 erreicht', (s) => s.userLevel >= 10),
  Achievement('row60', '🚣', 'Ruderer', '60 Minuten gerudert', (s) => s.rowingMinutes >= 60),
  Achievement('row300', '⛵', 'Kapitän', '300 Minuten gerudert', (s) => s.rowingMinutes >= 300),
  Achievement('row10k', '🌊', '10 km auf dem Wasser', '10.000 m auf Distanz gerudert', (s) => s.rowingMeters >= 10000),
  Achievement('squat100', '🦵', 'Beinharter Typ', '100 Kniebeugen insgesamt', (s) => s.squatReps >= 100),
  Achievement('reps1000', '💯', 'Tausendsassa', '1000 Wiederholungen insgesamt', (s) => s.totalReps >= 1000),
  Achievement('plank5', '🧱', 'Brett', '5 Minuten Plank insgesamt', (s) => s.plankSeconds >= 300),
  Achievement('hard', '💪', 'Durchgebissen', 'Einheit geschafft, obwohl sie zu schwer war', (s) => s.tooHardButDone >= 1),
  Achievement('extra', '🎁', 'Bonusrunde', 'An einem freien Tag trainiert', (s) => s.extraDays >= 1),
  Achievement('weigh1', '⚖️', 'Auf die Waage', 'Erstes Gewicht eingetragen', (s) => s.weightEntries >= 1),
  Achievement('weigh10', '📈', 'Statistiker', '10 Gewichtseinträge', (s) => s.weightEntries >= 10),
  Achievement('kg1', '🪶', 'Leichter', 'Das erste Kilo weniger', (s) => s.weightLost >= 1),
  Achievement('kg5', '🎈', 'Federleicht', '5 kg weniger', (s) => s.weightLost >= 5),
];

Achievement? achievementById(String id) {
  for (final a in achievements) {
    if (a.id == id) return a;
  }
  return null;
}

/// Liefert die IDs aller Abzeichen, die mit [stats] neu erreicht sind.
List<Achievement> newlyUnlocked(Stats stats, Set<String> alreadyUnlocked) => [
  for (final a in achievements)
    if (!alreadyUnlocked.contains(a.id) && a.check(stats)) a,
];
