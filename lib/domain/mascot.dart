import 'dart:math';

/// Flitz, der Fuchs – das Maskottchen der App.
class Mascot {
  static const name = 'Flitz';
  static const emoji = '🦊';

  static String _pick(List<String> list, int seed) =>
      list[Random(seed).nextInt(list.length)];

  static String homeMessage({
    required String userName,
    required bool isTrainingDay,
    required bool doneToday,
    required int streak,
    required int hour,
    required int seed,
  }) {
    if (doneToday) {
      return _pick([
        'Stark, $userName! Für heute hast du alles erledigt. 💚',
        'Mission erfüllt! Dein Streak dankt dir. 🔥',
        'Erledigt! Gönn dir was – Wasser zum Beispiel. 😄',
      ], seed);
    }
    if (!isTrainingDay) {
      return _pick([
        'Heute ist Ruhetag. Wenn du magst: Bonusrunde für Extra-XP! 🎁',
        'Erholung gehört dazu. Aber ich sag nicht nein zu einer Bonusrunde… 👀',
        'Ruhetag! Dein Streak ist sicher. 😌',
      ], seed);
    }
    if (hour >= 19 && streak > 0) {
      return _pick([
        'Dein $streak-Tage-Streak zittert schon… Nur ein paar Minuten! 😰',
        'Es wird spät! Lass deinen Streak nicht verglühen. 🔥',
        'Ich warte hier. Mit gepackter Sporttasche. Seit Stunden. 🦊',
      ], seed);
    }
    return _pick([
      'Hallo $userName! Heute ist Sporttag. Los geht\'s! 💪',
      'Deine Einheit wartet – nur ein paar Minuten bis zum nächsten Fortschritt!',
      'Kleine Schritte, große Wirkung. Bereit? 🚀',
      'Heute schon was für dich getan? Ich hätte da eine Idee… 🦊',
    ], seed);
  }

  static const reminderTitles = [
    'Flitz wartet auf dich 🦊',
    'Zeit für Bewegung! 💪',
    'Dein Training ruft 📣',
    'Kurze Einheit gefällig? ⏱️',
  ];

  static const reminderBodies = [
    'Nur ein paar Minuten – dann ist der Sporttag geschafft.',
    'Deine Einheit ist schon fertig geplant. Du musst nur anfangen!',
    'Diese Übungen machen sich nicht von allein. Leider. 😅',
    'Heute ist Sporttag! Ich glaube an dich.',
  ];

  static const lateTitles = [
    'Dein Streak ist in Gefahr! 🔥',
    'Letzte Chance für heute 😰',
    'Flitz ist ein bisschen traurig 🥺',
  ];

  static String lateBody(int streak) => streak > 0
      ? 'Rette deinen $streak-Tage-Streak – noch ist es nicht zu spät!'
      : 'Heute ist noch nichts passiert. 5 Minuten reichen für den Anfang!';

  static String finishMessage(int seed) => _pick([
    'Wahnsinn! Du wirst jeden Tag ein bisschen fitter. 🚀',
    'Das war stark! Flitz ist stolz auf dich. 🦊',
    'Geschafft! Dein zukünftiges Ich sagt Danke. 💚',
    'Boom! Wieder ein Schritt nach vorn. 💥',
  ], seed);
}
