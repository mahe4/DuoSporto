/// Trainingsgeräte, die der Nutzer besitzen kann.
/// Übungen ohne Geräte (Körpergewicht) sind immer verfügbar.
enum Equipment {
  matte('Trainingsmatte', '🧘'),
  rudermaschine('Rudermaschine', '🚣'),
  hanteln('Kurzhanteln', '🏋️'),
  kettlebell('Kettlebell', '🔔'),
  widerstandsband('Widerstandsband', '🎗️'),
  klimmzugstange('Klimmzugstange', '🪜'),
  springseil('Springseil', '🪢'),
  ergometer('Ergometer / Heimtrainer', '🚴'),
  laufband('Laufband', '🏃');

  const Equipment(this.label, this.emoji);

  final String label;
  final String emoji;

  static Equipment? byName(String name) {
    for (final e in Equipment.values) {
      if (e.name == name) return e;
    }
    return null;
  }
}
