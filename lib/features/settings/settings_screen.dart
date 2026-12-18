import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repository.dart';
import '../../domain/equipment.dart';
import '../../notifications/reminder_service.dart';
import '../../state/app_state.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../shared/pickers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, required this.snap});
  final AppSnapshot snap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = snap.profile;
    final ctrl = ref.read(appProvider.notifier);

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
        children: [
          section('Profil'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person),
            title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('Name ändern'),
            onTap: () async {
              final v = await _textDialog(context, 'Name', p.name);
              if (v != null && v.trim().isNotEmpty) ctrl.updateSettings(name: v.trim());
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.height),
            title: const Text('Größe'),
            trailing: Text(p.heightCm == null ? '–' : '${p.heightCm!.round()} cm'),
            onTap: () async {
              final v = await _textDialog(context, 'Größe in cm', p.heightCm?.round().toString() ?? '', number: true);
              final d = v == null ? null : parseDecimal(v);
              if (d != null) ctrl.updateSettings(heightCm: d);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.flag),
            title: const Text('Zielgewicht'),
            trailing: Text(p.targetWeightKg == null ? '–' : formatKg(p.targetWeightKg!)),
            onTap: () async {
              final v = await _textDialog(context, 'Zielgewicht in kg (leer = keins)', p.targetWeightKg?.toString().replaceAll('.', ',') ?? '', number: true);
              if (v == null) return;
              final d = parseDecimal(v);
              d == null ? ctrl.updateSettings(clearTarget: true) : ctrl.updateSettings(targetWeightKg: d);
            },
          ),

          section('Trainingsgeräte'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in Equipment.values)
                FilterChip(
                  label: Text('${e.emoji} ${e.label}'),
                  selected: snap.equipment.contains(e),
                  onSelected: (on) {
                    final next = Set.of(snap.equipment);
                    on ? next.add(e) : next.remove(e);
                    ctrl.updateSettings(equipment: next);
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Die Einheiten passen sich sofort an deine Geräte an.',
            style: TextStyle(color: AppColors.textLight),
          ),

          section('Sporttage'),
          WeekdayPicker(
            selected: snap.days.weekdays.toSet(),
            onChanged: (s) {
              if (s.isNotEmpty) ctrl.updateSettings(weekdays: s);
            },
          ),

          section('Erinnerungen'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Erinnerungen an Sporttagen'),
            value: p.remindersEnabled,
            onChanged: (v) async {
              if (v) await ReminderService.instance.requestPermission();
              ctrl.updateSettings(remindersEnabled: v);
            },
          ),
          if (p.remindersEnabled) ...[
            TimeTile(
              minutes: p.reminderMinutes,
              onChanged: (m) => ctrl.updateSettings(reminderMinutes: m),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Abends nochmal nachhaken'),
              subtitle: const Text('„Dein Streak ist in Gefahr!“ – falls noch nichts passiert ist'),
              value: p.lateReminder,
              onChanged: (v) => ctrl.updateSettings(lateReminder: v),
            ),
          ],
          const SizedBox(height: 8),
          ChunkyButton.secondary(
            label: 'Test-Benachrichtigung',
            icon: Icons.notifications_active,
            onPressed: () async {
              await ReminderService.instance.requestPermission();
              await ReminderService.instance.showTest();
            },
          ),

          section('Daten'),
          ChunkyButton(
            label: 'Alles zurücksetzen',
            color: AppColors.red,
            shadow: AppColors.redDark,
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Wirklich alles löschen?'),
                  content: const Text(
                    'Streak, XP, Trainingsverlauf und Gewichtseinträge werden '
                    'unwiderruflich gelöscht.',
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Löschen', style: TextStyle(color: AppColors.red)),
                    ),
                  ],
                ),
              );
              if (ok == true) ctrl.resetAll();
            },
          ),
        ],
      ),
    );
  }

  Future<String?> _textDialog(BuildContext context, String title, String initial, {bool number = false}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(context, c.text), child: const Text('OK')),
        ],
      ),
    );
  }
}
