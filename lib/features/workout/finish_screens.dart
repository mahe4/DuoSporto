import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repository.dart';
import '../../domain/mascot.dart';
import '../../domain/progression.dart';
import '../../domain/workout_generator.dart';
import '../../state/app_state.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// "Wie war's?" – steuert die Steigerung.
class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({
    super.key,
    required this.workout,
    required this.completed,
    required this.durationSeconds,
  });

  final Workout workout;
  final List<bool> completed;
  final int durationSeconds;

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  WorkoutFeedback? _choice;
  bool _saving = false;

  Future<void> _save(WorkoutFeedback? feedback) async {
    setState(() => _saving = true);
    final result = await ref.read(appProvider.notifier).completeWorkout(
      workout: widget.workout,
      completed: widget.completed,
      durationSeconds: widget.durationSeconds,
      feedback: feedback,
    );
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => CelebrationScreen(result: result)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final noneDone = !widget.completed.contains(true);
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                MascotBubble(
                  text: noneDone
                      ? 'Hm, du hast alles übersprungen. Wie war\'s denn trotzdem?'
                      : 'Fertig! Wie fandest du die Einheit? Danach richte ich das nächste Training.',
                ),
                const SizedBox(height: 32),
                for (final f in WorkoutFeedback.values) ...[
                  SelectCard(
                    leading: f.emoji,
                    title: f.label,
                    subtitle: switch (f) {
                      WorkoutFeedback.zuLeicht => 'Nächstes Mal darf es mehr sein',
                      WorkoutFeedback.passend => 'Langsam weiter steigern',
                      WorkoutFeedback.zuSchwer => 'Etwas zurückschalten',
                    },
                    selected: _choice == f,
                    onTap: () => setState(() => _choice = f),
                  ),
                  const SizedBox(height: 12),
                ],
                const Spacer(),
                ChunkyButton(
                  label: 'Weiter',
                  onPressed: _choice == null || _saving ? null : () => _save(_choice),
                ),
                TextButton(
                  onPressed: _saving ? null : () => _save(null),
                  child: const Text(
                    'Überspringen',
                    style: TextStyle(color: AppColors.greyDark, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Belohnung: Konfetti, XP, Streak, Abzeichen.
class CelebrationScreen extends StatefulWidget {
  const CelebrationScreen({super.key, required this.result});
  final FinishResult result;

  @override
  State<CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends State<CelebrationScreen> {
  late final ConfettiController _confetti = ConfettiController(
    duration: const Duration(seconds: 2),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _confetti.play();
      HapticFeedback.heavyImpact();
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Stack(
          children: [
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 16),
                  Text(
                    'Einheit geschafft!',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(color: AppColors.gold),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: _CountTile(
                          title: 'XP',
                          color: AppColors.gold,
                          emoji: '⚡',
                          from: 0,
                          to: r.xp.total,
                          prefix: '+',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _CountTile(
                          title: 'Streak',
                          color: AppColors.orange,
                          emoji: '🔥',
                          from: r.streakBefore,
                          to: r.streakAfter,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  OutlinedCard(
                    child: Column(
                      children: [
                        for (final item in r.xp.items)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(child: Text(item.$1)),
                                Text(
                                  '+${item.$2} XP',
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.orange),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (r.levelAfter > r.levelBefore) ...[
                    const SizedBox(height: 12),
                    _Banner(
                      color: AppColors.gold,
                      text: '⭐ Level ${r.levelAfter} erreicht!',
                    ),
                  ],
                  if (r.earnedFreeze) ...[
                    const SizedBox(height: 12),
                    const _Banner(
                      color: AppColors.ice,
                      text: '🧊 Du hast einen Streak-Schutz verdient!',
                    ),
                  ],
                  for (final a in r.newAchievements) ...[
                    const SizedBox(height: 12),
                    _Banner(
                      color: AppColors.purple,
                      text: '${a.emoji} Neues Abzeichen: ${a.title}',
                    ),
                  ],
                  if (r.feedback != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      switch (r.feedback!) {
                        WorkoutFeedback.zuLeicht => '💪 Notiert! Nächstes Mal wird es etwas härter.',
                        WorkoutFeedback.passend => '👍 Perfekt – wir steigern ganz sanft weiter.',
                        WorkoutFeedback.zuSchwer => '🫶 Kein Problem, nächstes Mal etwas leichter.',
                      },
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textLight),
                    ),
                  ],
                  const SizedBox(height: 24),
                  MascotBubble(text: Mascot.finishMessage(DateTime.now().second)),
                  const SizedBox(height: 32),
                  ChunkyButton(
                    label: 'Weiter',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confetti,
                blastDirectionality: BlastDirectionality.explosive,
                numberOfParticles: 30,
                emissionFrequency: 0.08,
                gravity: 0.25,
                blastDirection: pi / 2,
                colors: const [
                  AppColors.green,
                  AppColors.blue,
                  AppColors.orange,
                  AppColors.purple,
                  AppColors.gold,
                  AppColors.red,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({
    required this.title,
    required this.color,
    required this.emoji,
    required this.from,
    required this.to,
    this.prefix = '',
  });

  final String title;
  final Color color;
  final String emoji;
  final int from;
  final int to;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(3),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: from.toDouble(), end: to.toDouble()),
              duration: const Duration(milliseconds: 1400),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Text(
                '$emoji $prefix${v.round()}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.elasticOut,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: 2),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ),
    );
  }
}
