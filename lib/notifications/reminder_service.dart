import 'dart:math';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/db.dart';
import '../domain/mascot.dart';
import '../domain/streak.dart';

/// Plant lokale Erinnerungen an Sporttagen.
///
/// Es gibt keinen Hintergrunddienst: Für die nächsten 14 Tage werden die
/// Benachrichtigungen im Voraus geplant und bei jedem App-Start, nach jeder
/// Einheit und nach Änderungen neu berechnet. Ist heute schon trainiert,
/// werden die heutigen Erinnerungen einfach nicht (mehr) geplant.
class ReminderService {
  ReminderService._();
  static final instance = ReminderService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _daysAhead = 14;
  static const _channel = AndroidNotificationDetails(
    'training_reminders',
    'Trainings-Erinnerungen',
    channelDescription: 'Erinnert dich an Sporttagen ans Training',
    importance: Importance.high,
    priority: Priority.high,
    color: Color(0xFF58CC02),
  );

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('Zeitzone nicht ermittelbar: $e');
      tz.setLocalLocation(tz.getLocation('Europe/Berlin'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_fox'),
      ),
    );
    _ready = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Fragt die Benachrichtigungs-Berechtigung an (Android 13+).
  Future<bool> requestPermission() async {
    await init();
    final granted = await _android?.requestNotificationsPermission() ?? false;
    return granted;
  }

  Future<AndroidScheduleMode> _mode() async {
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> reschedule(Profile p, {required bool doneToday}) async {
    await init();
    await _plugin.cancelAll();
    if (!p.remindersEnabled) return;

    final days = TrainingDays(p.trainingDaysMask);
    final now = tz.TZDateTime.now(tz.local);
    final mode = await _mode();
    final rng = Random(now.day);
    final lateMinutes = max(p.reminderMinutes + 120, 21 * 60).clamp(0, 22 * 60);

    for (var i = 0; i < _daysAhead; i++) {
      final day = DateTime(now.year, now.month, now.day + i);
      if (!days.isTrainingDay(day)) continue;
      if (i == 0 && doneToday) continue;

      Future<void> schedule(int id, int minutes, String title, String body) async {
        final at = tz.TZDateTime(
          tz.local,
          day.year,
          day.month,
          day.day,
          minutes ~/ 60,
          minutes % 60,
        );
        if (!at.isAfter(now)) return;
        await _plugin.zonedSchedule(
          id: id,
          scheduledDate: at,
          title: title,
          body: body,
          notificationDetails: const NotificationDetails(android: _channel),
          androidScheduleMode: mode,
        );
      }

      await schedule(
        i * 2,
        p.reminderMinutes,
        Mascot.reminderTitles[rng.nextInt(Mascot.reminderTitles.length)],
        Mascot.reminderBodies[rng.nextInt(Mascot.reminderBodies.length)],
      );
      if (p.lateReminder && lateMinutes > p.reminderMinutes) {
        // Streak-Stand in i Tagen ist unbekannt – nur heute konkret nennen.
        await schedule(
          i * 2 + 1,
          lateMinutes,
          Mascot.lateTitles[rng.nextInt(Mascot.lateTitles.length)],
          Mascot.lateBody(i == 0 ? p.streakCurrent : 0),
        );
      }
    }
  }

  Future<void> showTest() async {
    await init();
    await _plugin.show(
      id: 999,
      title: Mascot.reminderTitles.first,
      body: 'So sehen deine Erinnerungen aus. 🦊',
      notificationDetails: const NotificationDetails(android: _channel),
    );
  }
}
