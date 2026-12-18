import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repository.dart';
import '../../domain/achievements.dart';
import '../../domain/exercise_catalog.dart';
import '../../domain/xp.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, required this.snap});
  final AppSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final st = snap.stats;
    final p = snap.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Erfolge')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          OutlinedCard(
            child: Column(
              children: [
                Text('⭐ Level ${snap.userLevel}', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                FatProgressBar(value: Xp.progressInLevel(p.xp), color: AppColors.gold),
                const SizedBox(height: 6),
                Text('${p.xp} XP insgesamt', style: const TextStyle(color: AppColors.textLight, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.2,
            children: [
              _Stat('🏋️', '${st.totalWorkouts}', 'Einheiten'),
              _Stat('🔥', '${st.bestStreak}', 'Bester Streak'),
              _Stat('🚣', '${st.rowingMinutes} min', 'Gerudert'),
              _Stat('🔁', '${st.totalReps}', 'Wiederholungen'),
            ],
          ),
          const SizedBox(height: 24),
          Text('Muskelgruppen (7 Tage)', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'Wie oft jede Gruppe zuletzt trainiert wurde, Ausdauer inklusive.',
            style: TextStyle(color: AppColors.textLight),
          ),
          const SizedBox(height: 10),
          _MuscleWeek(counts: snap.weekMuscles),
          const SizedBox(height: 24),
          Text('Letzte 5 Wochen', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          _Calendar(snap: snap),
          const SizedBox(height: 24),
          Text(
            'Abzeichen (${snap.unlocked.length}/${achievements.length})',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.8,
            children: [
              for (final a in achievements) _Badge(a, snap.unlocked[a.id]),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.emoji, this.value, this.label);
  final String emoji;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => OutlinedCard(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 26)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))),
              Text(label, style: const TextStyle(color: AppColors.textLight, fontSize: 12)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.a, this.unlockedAt);
  final Achievement a;
  final DateTime? unlockedAt;

  @override
  Widget build(BuildContext context) {
    final got = unlockedAt != null;
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${a.emoji} ${a.title}', textAlign: TextAlign.center),
          content: Text(
            got
                ? '${a.description}\n\nFreigeschaltet am ${DateFormat('d. MMMM y', 'de').format(unlockedAt!)}'
                : '${a.description}\n\nNoch nicht erreicht – bleib dran!',
            textAlign: TextAlign.center,
          ),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: got ? const Color(0xFFFFF7D6) : const Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: got ? AppColors.gold : AppColors.grey, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Opacity(
              opacity: got ? 1 : 0.25,
              child: Text(got ? a.emoji : '🔒', style: const TextStyle(fontSize: 34)),
            ),
            const SizedBox(height: 6),
            Text(
              a.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
                color: got ? AppColors.text : AppColors.greyDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({required this.snap});
  final AppSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final today = snap.today;
    final thisMonday = today.subtract(Duration(days: today.weekday - 1));
    final start = DateTime(thisMonday.year, thisMonday.month, thisMonday.day - 28);
    return Column(
      children: [
        Row(
          children: [
            for (final d in weekdayShort)
              Expanded(
                child: Center(
                  child: Text(d, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.greyDark)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var w = 0; w < 5; w++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: _cell(DateTime(start.year, start.month, start.day + w * 7 + i))),
            ],
          ),
      ],
    );
  }

  Widget _cell(DateTime d) {
    final done = snap.workoutDays.contains(d);
    final frozen = snap.frozenDays.contains(d);
    final planned = snap.days.isTrainingDay(d);
    final future = d.isAfter(snap.today);
    final missed = planned && !done && !frozen && d.isBefore(snap.today);
    final created = DateTime(snap.profile.createdAt.year, snap.profile.createdAt.month, snap.profile.createdAt.day);
    final before = d.isBefore(created);

    Color bg = const Color(0xFFF5F5F5);
    Color fg = AppColors.greyDark;
    if (done) {
      bg = AppColors.orange;
      fg = Colors.white;
    } else if (frozen) {
      bg = AppColors.ice;
      fg = Colors.white;
    } else if (missed && !before) {
      bg = const Color(0xFFFFDFE0);
      fg = AppColors.red;
    } else if (planned && future) {
      bg = const Color(0xFFFFF4E0);
    }
    return Container(
      margin: const EdgeInsets.all(3),
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: d == snap.today ? Border.all(color: AppColors.orange, width: 2) : null,
      ),
      child: Text('${d.day}', style: TextStyle(fontWeight: FontWeight.w800, color: fg)),
    );
  }
}

class _MuscleWeek extends StatelessWidget {
  const _MuscleWeek({required this.counts});
  final Map<MuscleGroup, int> counts;

  @override
  Widget build(BuildContext context) {
    final most = counts.values.fold<int>(1, (a, b) => b > a ? b : a);
    return OutlinedCard(
      child: Column(
        children: [
          for (final m in MuscleGroup.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 140,
                    child: Text(m.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: FatProgressBar(
                      value: (counts[m] ?? 0) == 0 ? 0 : (counts[m]! / most),
                      height: 12,
                      color: (counts[m] ?? 0) == 0 ? AppColors.grey : AppColors.purple,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${counts[m] ?? 0}×',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: (counts[m] ?? 0) == 0 ? AppColors.greyDark : AppColors.purpleDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
