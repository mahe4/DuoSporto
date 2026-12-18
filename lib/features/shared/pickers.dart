import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Auswahl der Wochentage als runde Buttons.
class WeekdayPicker extends StatelessWidget {
  const WeekdayPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var w = 1; w <= 7; w++)
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              final next = Set.of(selected);
              next.contains(w) ? next.remove(w) : next.add(w);
              onChanged(next);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected.contains(w) ? AppColors.blue : Colors.white,
                border: Border.all(
                  color: selected.contains(w)
                      ? AppColors.blueDark
                      : AppColors.grey,
                  width: 2,
                ),
              ),
              child: Text(
                weekdayShort[w - 1],
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected.contains(w) ? Colors.white : AppColors.text,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Uhrzeit-Auswahl als große Kachel.
class TimeTile extends StatelessWidget {
  const TimeTile({super.key, required this.minutes, required this.onChanged});

  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () async {
        final t = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
        );
        if (t != null) onChanged(t.hour * 60 + t.minute);
      },
      child: OutlinedCard(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.alarm, color: AppColors.blue, size: 32),
            const SizedBox(width: 12),
            Text(
              '${formatMinutesOfDay(minutes)} Uhr',
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
