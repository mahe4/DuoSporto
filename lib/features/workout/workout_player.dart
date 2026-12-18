import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../domain/exercise_catalog.dart';
import '../../domain/workout_generator.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'finish_screens.dart';
import '../../ui/exercise_art/figure.dart';
import '../../ui/exercise_art/poses.dart';

class _Step {
  const _Step(this.exerciseIndex, this.set, {this.rest = false});
  final int exerciseIndex;
  final int set; // 1-basiert
  final bool rest;
}

/// Führt Schritt für Schritt durch die Einheit.
class WorkoutPlayer extends StatefulWidget {
  const WorkoutPlayer({super.key, required this.workout});
  final Workout workout;

  @override
  State<WorkoutPlayer> createState() => _WorkoutPlayerState();
}

class _WorkoutPlayerState extends State<WorkoutPlayer> {
  static const restSeconds = 40;

  late final List<_Step> _steps;
  late final List<bool> _completed;
  final _clock = Stopwatch()..start();
  int _index = 0;

  // Timer-Zustand: Ende als Wanduhrzeit, damit er auch nach Bildschirm-aus stimmt.
  Timer? _ticker;
  DateTime? _endsAt;
  int _remaining = 0;
  int _total = 0;
  bool _paused = false;
  DateTime _stepStarted = DateTime.now();

  Workout get w => widget.workout;
  _Step get _step => _steps[_index];
  PlannedExercise get _pe => w.exercises[_step.exerciseIndex];

  @override
  void initState() {
    super.initState();
    _steps = [];
    for (var i = 0; i < w.exercises.length; i++) {
      final sets = w.exercises[i].sets;
      for (var s = 1; s <= sets; s++) {
        _steps.add(_Step(i, s));
        if (s < sets) _steps.add(_Step(i, s, rest: true));
      }
    }
    _completed = List.filled(w.exercises.length, false);
    WakelockPlus.enable();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    _enterStep();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  /// Dauer des aktuellen Schritts in Sekunden, 0 = manuell bestätigen.
  int _durationOf(_Step step) {
    if (step.rest) return restSeconds;
    final pe = w.exercises[step.exerciseIndex];
    final side = pe.exercise.perSide ? 2 : 1;
    return switch (pe.exercise.metric) {
      Metric.seconds => pe.volume.toInt() * side,
      Metric.minutes => pe.volume.toInt() * 60,
      Metric.rounds => pe.volume.toInt() * 120,
      Metric.reps || Metric.meters => 0,
    };
  }

  void _enterStep() {
    _total = _durationOf(_step);
    _remaining = _total;
    _endsAt = null;
    _paused = false;
    _stepStarted = DateTime.now();
    // Pausen laufen automatisch.
    if (_step.rest) _start();
  }

  void _start() {
    setState(() {
      _paused = false;
      _endsAt = DateTime.now().add(Duration(seconds: _remaining));
    });
  }

  void _pause() {
    setState(() {
      _paused = true;
      _endsAt = null;
    });
  }

  int _lastBeep = -1;

  void _tick() {
    if (_endsAt == null) {
      if (mounted) setState(() {}); // Stoppuhr für manuelle Schritte
      return;
    }
    final left = _endsAt!.difference(DateTime.now()).inMilliseconds;
    final secs = (left / 1000).ceil().clamp(0, _total);
    if (secs != _remaining) {
      setState(() => _remaining = secs);
      if (secs <= 3 && secs > 0 && secs != _lastBeep) {
        _lastBeep = secs;
        HapticFeedback.selectionClick();
        SystemSound.play(SystemSoundType.click);
      }
      // Seitenwechsel bei Übungen je Seite.
      if (!_step.rest && _pe.exercise.perSide && secs == _total ~/ 2) {
        HapticFeedback.heavyImpact();
      }
      // Rudern im Wechseltempo: Phasenwechsel jede Minute.
      if (!_step.rest &&
          _pe.exercise.metric == Metric.rounds &&
          (_total - secs) % 60 == 0 &&
          secs != _total &&
          secs > 0) {
        HapticFeedback.heavyImpact();
      }
    }
    if (left <= 0) {
      _endsAt = null;
      HapticFeedback.heavyImpact();
      _done();
    }
  }

  void _done() {
    if (!_step.rest) _completed[_step.exerciseIndex] = true;
    _advance();
  }

  void _skip() {
    // Übersprungene Pausen zählen nicht – übersprungene Übungen auch nicht.
    if (!_step.rest) {
      // Restliche Sätze dieser Übung überspringen.
      final ex = _step.exerciseIndex;
      var next = _index + 1;
      while (next < _steps.length && _steps[next].exerciseIndex == ex) {
        next++;
      }
      if (next >= _steps.length) return _finish();
      setState(() => _index = next);
      _enterStep();
      return;
    }
    _advance();
  }

  void _advance() {
    if (_index >= _steps.length - 1) return _finish();
    setState(() => _index++);
    _enterStep();
  }

  void _finish() {
    _ticker?.cancel();
    _clock.stop();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => FeedbackScreen(
          workout: w,
          completed: _completed,
          durationSeconds: _clock.elapsed.inSeconds,
        ),
      ),
    );
  }

  Future<bool> _confirmExit() async {
    final r = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Wirklich aufhören? 🥺'),
        content: const Text(
          'Wenn du jetzt abbrichst, zählt die Einheit nicht für deinen Streak.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Abbrechen', style: TextStyle(color: AppColors.red)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Weitermachen'),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmExit() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.greyDark),
                      onPressed: () async {
                        if (await _confirmExit() && context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                    Expanded(
                      child: FatProgressBar(value: _index / _steps.length),
                    ),
                  ],
                ),
              ),
              Expanded(child: _step.rest ? _restView() : _exerciseView()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _restView() {
    final next = _steps[_index + 1];
    final pe = w.exercises[next.exerciseIndex];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Spacer(),
          const Text('😮‍💨', style: TextStyle(fontSize: 64)),
          const SizedBox(height: 8),
          Text('Kurze Pause', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 24),
          _ring(AppColors.blue),
          const SizedBox(height: 24),
          Text(
            'Gleich: ${pe.exercise.name} – Satz ${next.set} von ${pe.sets}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textLight),
          ),
          const Spacer(),
          ChunkyButton.secondary(label: 'Pause überspringen', onPressed: _advance),
        ],
      ),
    );
  }

  Widget _exerciseView() {
    final pe = _pe;
    final e = pe.exercise;
    final timed = _total > 0;
    final roleLabel = switch (pe.role) {
      ExerciseRole.warmup => ('AUFWÄRMEN', AppColors.orange),
      ExerciseRole.main => ('TRAINING', AppColors.green),
      ExerciseRole.cooldown => ('DEHNEN & ENTSPANNEN', AppColors.blue),
    };
    final running = _endsAt != null;

    String? phase;
    if (timed && e.perSide) {
      phase = _remaining > _total ~/ 2 ? 'Erste Seite' : 'Zweite Seite';
    }
    if (timed && e.metric == Metric.rounds) {
      final elapsed = _total - _remaining;
      final round = (elapsed ~/ 120) + 1;
      final fast = (elapsed % 120) < 60;
      phase = 'Runde ${round.clamp(1, pe.volume.toInt())} – ${fast ? 'ZÜGIG 💨' : 'locker 😌'}';
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        Text(
          roleLabel.$1,
          style: TextStyle(
            color: roleLabel.$2,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(e.name, style: Theme.of(context).textTheme.headlineMedium),
        if (pe.sets > 1)
          Text(
            'Satz ${_step.set} von ${pe.sets}',
            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textLight),
          ),
        if (pe.hint != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('🏃', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 8),
              Text(
                pe.hint!,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
        ],
        if (e.muscles.isNotEmpty) ...[
          const SizedBox(height: 10),
          MuscleChips(muscles: e.muscles),
        ],
        if (exerciseArt[e.id] case final art?) ...[
          const SizedBox(height: 8),
          Center(child: ExerciseIllustration(art: art, size: 210)),
        ],
        const SizedBox(height: 16),
        OutlinedCard(
          color: const Color(0xFFF7F7F7),
          child: Text(e.description, style: const TextStyle(fontSize: 16, height: 1.4)),
        ),
        const SizedBox(height: 28),
        if (timed) ...[
          _ring(roleLabel.$2),
          if (phase != null) ...[
            const SizedBox(height: 12),
            Text(
              phase,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 20,
                color: roleLabel.$2,
              ),
            ),
          ],
          const SizedBox(height: 28),
          if (!running)
            ChunkyButton(
              label: _remaining == _total ? 'Start' : 'Weiter',
              icon: Icons.play_arrow_rounded,
              onPressed: _start,
            )
          else
            ChunkyButton(
              label: 'Pause',
              icon: Icons.pause_rounded,
              color: AppColors.orange,
              shadow: AppColors.orangeDark,
              onPressed: _pause,
            ),
          if (_paused || running) ...[
            const SizedBox(height: 12),
            ChunkyButton.secondary(label: 'Fertig', onPressed: _done),
          ],
        ] else ...[
          Center(
            child: Text(
              '${pe.exercise.perSide ? '${pe.volume} × 2' : pe.volume}',
              style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w900, color: AppColors.text),
            ),
          ),
          Center(
            child: Text(
              e.perSide ? '${e.metric.unit} (je Seite)' : e.metric.unit,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textLight),
            ),
          ),
          if (e.metric == Metric.meters) ...[
            const SizedBox(height: 8),
            Center(
              child: Text(
                '⏱️ ${formatDuration(DateTime.now().difference(_stepStarted).inSeconds)}',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 28),
          ChunkyButton(label: 'Geschafft!', icon: Icons.check_rounded, onPressed: _done),
        ],
        const SizedBox(height: 12),
        TextButton(
          onPressed: _skip,
          child: const Text(
            'Übung überspringen',
            style: TextStyle(color: AppColors.greyDark, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _ring(Color color) {
    return Center(
      child: SizedBox(
        width: 200,
        height: 200,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: _total == 0 ? 0 : _remaining / _total,
              strokeWidth: 14,
              strokeCap: StrokeCap.round,
              color: color,
              backgroundColor: AppColors.grey,
            ),
            Center(
              child: Text(
                formatDuration(_remaining),
                style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
