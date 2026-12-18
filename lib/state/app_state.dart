import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db.dart';
import '../data/repository.dart';
import '../domain/equipment.dart';
import '../domain/progression.dart';
import '../domain/workout_generator.dart';
import '../notifications/reminder_service.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<Repository>(
  (ref) => Repository(ref.watch(databaseProvider)),
);

/// Zentraler App-Zustand. `null` = noch nicht eingerichtet (Onboarding).
final appProvider = AsyncNotifierProvider<AppController, AppSnapshot?>(
  AppController.new,
);

class AppController extends AsyncNotifier<AppSnapshot?> {
  Repository get _repo => ref.read(repositoryProvider);

  /// Verlorener Streak wurde schon angezeigt.
  bool lostStreakShown = false;

  @override
  Future<AppSnapshot?> build() => _load();

  Future<AppSnapshot?> _load() async {
    final snap = await _repo.load(DateTime.now());
    if (snap != null) {
      // Erinnerungen dürfen den Start nicht blockieren.
      ReminderService.instance
          .reschedule(snap.profile, doneToday: snap.doneToday)
          .catchError((_) {});
    }
    return snap;
  }

  Future<void> refresh() async {
    final value = await _load();
    state = AsyncData(value);
  }

  Future<void> finishOnboarding(OnboardingData data) async {
    await _repo.createProfile(data, DateTime.now());
    await refresh();
  }

  Future<FinishResult> completeWorkout({
    required Workout workout,
    required List<bool> completed,
    required int durationSeconds,
    required WorkoutFeedback? feedback,
  }) async {
    final snap = state.value!;
    final result = await _repo.completeWorkout(
      snapshot: snap,
      workout: workout,
      completed: completed,
      durationSeconds: durationSeconds,
      feedback: feedback,
      now: DateTime.now(),
    );
    await refresh();
    return result;
  }

  Future<WeightResult> saveWeight(DateTime day, double kg) async {
    final r = await _repo.saveWeight(day, kg, DateTime.now());
    await refresh();
    return r;
  }

  Future<void> deleteWeight(DateTime day) async {
    await _repo.deleteWeight(day);
    await refresh();
  }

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
  }) async {
    await _repo.updateSettings(
      name: name,
      equipment: equipment,
      weekdays: weekdays,
      reminderMinutes: reminderMinutes,
      remindersEnabled: remindersEnabled,
      lateReminder: lateReminder,
      heightCm: heightCm,
      targetWeightKg: targetWeightKg,
      clearTarget: clearTarget,
    );
    await refresh();
  }

  Future<void> resetAll() async {
    await _repo.resetAll();
    await ReminderService.instance.init();
    lostStreakShown = false;
    await refresh();
  }
}
