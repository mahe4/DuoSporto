import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repository.dart';
import '../../domain/equipment.dart';
import '../../domain/mascot.dart';
import '../../domain/progression.dart';
import '../../notifications/reminder_service.dart';
import '../../state/app_state.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../shared/pickers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _data = OnboardingData();
  final _page = PageController();
  final _name = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _target = TextEditingController();
  int _index = 0;
  bool _saving = false;

  static const _steps = 6;

  @override
  void dispose() {
    _page.dispose();
    _name.dispose();
    _height.dispose();
    _weight.dispose();
    _target.dispose();
    super.dispose();
  }

  bool get _canContinue => switch (_index) {
    3 => _data.weekdays.isNotEmpty,
    _ => true,
  };

  Future<void> _next() async {
    FocusScope.of(context).unfocus();
    if (_index == 4) {
      await ReminderService.instance.requestPermission();
    }
    if (_index < _steps - 1) {
      setState(() => _index++);
      _page.animateToPage(
        _index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    setState(() => _saving = true);
    _data
      ..name = _name.text
      ..heightCm = parseDecimal(_height.text)
      ..weightKg = parseDecimal(_weight.text)
      ..targetWeightKg = parseDecimal(_target.text);
    await ref.read(appProvider.notifier).finishOnboarding(_data);
  }

  void _back() {
    if (_index == 0) return;
    setState(() => _index--);
    _page.animateToPage(
      _index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _index == 0 ? null : _back,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  Expanded(
                    child: FatProgressBar(value: (_index + 1) / _steps),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _page,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _welcome(),
                  _equipment(),
                  _fitness(),
                  _days(),
                  _reminder(),
                  _body(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: ChunkyButton(
                label: _index == _steps - 1 ? 'Los geht\'s!' : 'Weiter',
                onPressed: _canContinue && !_saving ? _next : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepScaffold(String mascotText, List<Widget> children) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    children: [
      MascotBubble(text: mascotText),
      const SizedBox(height: 24),
      ...children,
    ],
  );

  Widget _welcome() => _stepScaffold(
    'Hi! Ich bin ${Mascot.name}. Ich helfe dir, Schritt für Schritt fitter zu werden. Wie heißt du?',
    [
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'Dein Name'),
      ),
      const SizedBox(height: 24),
      const Text(
        'Wir starten mit kurzen Einheiten (ca. 10 Minuten) und steigern '
        'uns langsam. Nach jeder Einheit sagst du mir, wie es war – und ich '
        'passe das nächste Training an.',
        style: TextStyle(color: AppColors.textLight, fontSize: 15),
      ),
    ],
  );

  Widget _equipment() => _stepScaffold(
    'Welche Trainingsgeräte hast du zu Hause? Übungen ohne Geräte gehen natürlich immer.',
    [
      for (final e in Equipment.values) ...[
        SelectCard(
          leading: e.emoji,
          title: e.label,
          selected: _data.equipment.contains(e),
          onTap: () => setState(() {
            _data.equipment.contains(e)
                ? _data.equipment.remove(e)
                : _data.equipment.add(e);
          }),
        ),
        const SizedBox(height: 10),
      ],
    ],
  );

  Widget _fitness() => _stepScaffold('Wie fit fühlst du dich gerade?', [
    for (final f in FitnessStart.values) ...[
      SelectCard(
        leading: switch (f) {
          FitnessStart.einsteiger => '🌱',
          FitnessStart.etwas => '🌿',
          FitnessStart.fit => '🌳',
        },
        title: f.label,
        subtitle: f.description,
        selected: _data.fitness == f,
        onTap: () => setState(() => _data.fitness = f),
      ),
      const SizedBox(height: 10),
    ],
  ]);

  Widget _days() => _stepScaffold(
    'An welchen Tagen willst du trainieren? Für den Anfang sind 3 Tage ideal.',
    [
      WeekdayPicker(
        selected: _data.weekdays,
        onChanged: (s) => setState(() => _data.weekdays = s),
      ),
      const SizedBox(height: 16),
      Text(
        '${_data.weekdays.length} Tage pro Woche',
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 18,
          color: AppColors.blue,
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'An Ruhetagen bleibt dein Streak erhalten. Du kannst aber jederzeit '
        'eine Bonusrunde einlegen!',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textLight),
      ),
    ],
  );

  Widget _reminder() => _stepScaffold(
    'Wann soll ich dich an Sporttagen erinnern? Wenn du um 21 Uhr noch nicht trainiert hast, melde ich mich nochmal… 😏',
    [
      TimeTile(
        minutes: _data.reminderMinutes,
        onChanged: (m) => setState(() => _data.reminderMinutes = m),
      ),
      const SizedBox(height: 16),
      const Text(
        'Tippe auf „Weiter“ und erlaube anschließend Benachrichtigungen.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textLight),
      ),
    ],
  );

  Widget _body() => _stepScaffold(
    'Zum Schluss: Möchtest du dein Gewicht verfolgen? Alles optional.',
    [
      TextField(
        controller: _weight,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Aktuelles Gewicht',
          suffixText: 'kg',
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _target,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Zielgewicht',
          suffixText: 'kg',
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _height,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Größe (für BMI)',
          suffixText: 'cm',
        ),
      ),
    ],
  );
}
