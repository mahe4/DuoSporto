import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repository.dart';
import '../../domain/exercise_catalog.dart';
import '../../domain/mascot.dart';
import '../../domain/streak.dart';
import '../../domain/workout_generator.dart';
import '../../domain/xp.dart';
import '../../state/app_state.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../workout/workout_player.dart';
import '../../ui/exercise_art/figure.dart';
import '../../ui/exercise_art/poses.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.snap});
  final AppSnapshot snap;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowLostStreak());
  }

  void _maybeShowLostStreak() {
    final controller = ref.read(appProvider.notifier);
    if (widget.snap.lostStreak <= 0 || controller.lostStreakShown) return;
    controller.lostStreakShown = true;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Oh nein… 🥺', textAlign: TextAlign.center),
        content: Text(
          'Dein ${widget.snap.lostStreak}-Tage-Streak ist erloschen.\n\n'
          'Kein Drama – heute ist der perfekte Tag für einen Neustart!',
          textAlign: TextAlign.center,
        ),
        actions: [
          ChunkyButton(
            label: 'Neu anfangen',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snap;
    final p = s.profile;
    final now = DateTime.now();
    final workout = s.todayWorkout;

    final String buttonLabel;
    if (s.doneToday) {
      buttonLabel = 'Nochmal trainieren';
    } else if (s.isTrainingDay) {
      buttonLabel = 'Training starten';
    } else {
      buttonLabel = 'Bonusrunde starten';
    }

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 12,
        title: Row(
          children: [
            StatPill(
              emoji: '🔥',
              value: '${p.streakCurrent}',
              color: AppColors.orange,
              dim: !s.doneToday,
              onTap: () => _streakInfo(context),
            ),
            StatPill(
              emoji: '🧊',
              value: '${p.streakFreezes}',
              color: AppColors.blue,
              dim: p.streakFreezes == 0,
              onTap: () => _streakInfo(context),
            ),
            const Spacer(),
            StatPill(
              emoji: '⭐',
              value: 'Lvl ${s.userLevel}',
              color: AppColors.gold,
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          FatProgressBar(
            value: Xp.progressInLevel(p.xp),
            color: AppColors.gold,
            height: 12,
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${p.xp - Xp.thresholdFor(s.userLevel)} / '
              '${Xp.thresholdFor(s.userLevel + 1) - Xp.thresholdFor(s.userLevel)} XP bis Level ${s.userLevel + 1}',
              style: const TextStyle(
                color: AppColors.textLight,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 20),
          MascotBubble(
            text: Mascot.homeMessage(
              userName: p.name,
              isTrainingDay: s.isTrainingDay,
              doneToday: s.doneToday,
              streak: p.streakCurrent,
              hour: now.hour,
              seed: now.day + now.hour,
            ),
          ),
          const SizedBox(height: 20),
          OutlinedCard(
            child: WeekStrip(
              today: s.today,
              days: s.days,
              workoutDays: s.workoutDays,
              frozenDays: s.frozenDays,
              startDay: dateOnly(p.createdAt),
            ),
          ),
          const SizedBox(height: 20),
          _WorkoutCard(workout: workout, done: s.doneToday, rest: !s.isTrainingDay),
          const SizedBox(height: 16),
          ChunkyButton(
            label: buttonLabel,
            icon: Icons.play_arrow_rounded,
            color: s.doneToday ? AppColors.blue : AppColors.green,
            shadow: s.doneToday ? AppColors.blueDark : AppColors.greenDark,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                fullscreenDialog: true,
                builder: (_) => WorkoutPlayer(workout: workout),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Text('Deine Stärke', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          for (final c in ExerciseCategory.trainable)
            _LevelRow(category: c, level: s.levels[c] ?? 1),
        ],
      ),
    );
  }

  void _streakInfo(BuildContext context) {
    final p = widget.snap.profile;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '🔥 ${p.streakCurrent}-Tage-Streak',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text('Rekord: ${p.streakBest}'),
            const SizedBox(height: 16),
            const Text(
              'Jeder Tag mit Training zählt. Ruhetage sind ungefährlich – '
              'verpasst du aber einen Sporttag, ist der Streak weg.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Text(
              '🧊 Streak-Schutz: ${p.streakFreezes} / 2',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            const Text(
              'Alle 7 Streak-Tage bekommst du einen Schutz. Er rettet '
              'automatisch einen verpassten Sporttag.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout, required this.done, required this.rest});
  final Workout workout;
  final bool done;
  final bool rest;

  @override
  Widget build(BuildContext context) {
    final title = done
        ? 'Heute erledigt ✅'
        : rest
        ? 'Ruhetag – Bonusrunde?'
        : 'Dein Training heute';
    return OutlinedCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title, style: Theme.of(context).textTheme.titleLarge),
              ),
              const Icon(Icons.timer_outlined, size: 18, color: AppColors.textLight),
              const SizedBox(width: 4),
              Text(
                'ca. ${workout.estimatedMinutes} Min',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final pe in workout.exercises)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  _RoleDot(role: pe.role),
                  const SizedBox(width: 6),
                  if (exerciseArt[pe.exercise.id] case final art?)
                    ExerciseIllustration(art: art, size: 44, animate: false)
                  else
                    const SizedBox(width: 44),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pe.exercise.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (pe.hint != null)
                          Text(
                            pe.hint!,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.blue,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    pe.volumeLabel,
                    style: const TextStyle(color: AppColors.textLight),
                  ),
                ],
              ),
            ),
          if (workout.coveredMuscles.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 8),
              child: Text(
                'Heute dabei',
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textLight),
              ),
            ),
            MuscleChips(muscles: workout.coveredMuscles),
          ],
        ],
      ),
    );
  }
}

class _RoleDot extends StatelessWidget {
  const _RoleDot({required this.role});
  final ExerciseRole role;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (role) {
      ExerciseRole.warmup => (AppColors.orange, 'Aufwärmen'),
      ExerciseRole.main => (AppColors.green, 'Training'),
      ExerciseRole.cooldown => (AppColors.blue, 'Dehnen'),
    };
    return Tooltip(
      message: label,
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  const _LevelRow({required this.category, required this.level});
  final ExerciseCategory category;
  final double level;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(category.emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text(
              category.label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: FatProgressBar(
              value: (level - level.floor()) == 0 ? 0.05 : level - level.floor(),
              height: 12,
              color: AppColors.purple,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Stufe ${level.floor()}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.purpleDark,
            ),
          ),
        ],
      ),
    );
  }
}
