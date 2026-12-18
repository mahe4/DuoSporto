import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/exercise_catalog.dart';
import '../domain/mascot.dart';
import '../domain/streak.dart';
import 'theme.dart';

const weekdayShort = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const weekdayLong = [
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag',
];

String formatMinutesOfDay(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

String formatDuration(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatKg(double kg) => '${kg.toStringAsFixed(1).replaceAll('.', ',')} kg';

double? parseDecimal(String s) =>
    double.tryParse(s.trim().replaceAll(',', '.'));

/// Großer, "dicker" Button mit 3D-Kante.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.green,
    this.shadow = AppColors.greenDark,
    this.textColor = Colors.white,
    this.icon,
    this.expand = true,
  });

  const ChunkyButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
  }) : color = Colors.white,
       shadow = AppColors.grey,
       textColor = AppColors.blue;

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color shadow;
  final Color textColor;
  final IconData? icon;
  final bool expand;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final color = enabled ? widget.color : AppColors.grey;
    final shadow = enabled ? widget.shadow : AppColors.greyDark;
    final textColor = enabled ? widget.textColor : AppColors.greyDark;
    const depth = 4.0;
    final child = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, color: textColor),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label.toUpperCase(),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w800,
              fontSize: 16,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    );
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              HapticFeedback.lightImpact();
              widget.onPressed!();
            }
          : null,
      child: SizedBox(
        height: 54 + depth,
        child: Stack(
          children: [
            Positioned.fill(
              top: depth,
              child: Container(
                decoration: BoxDecoration(
                  color: shadow,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 60),
              left: 0,
              right: 0,
              top: _down ? depth : 0,
              height: 54,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(16),
                  border: widget.color == Colors.white
                      ? Border.all(color: AppColors.grey, width: 2)
                      : null,
                ),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Auswählbare Karte (Geräte, Fitnessstand …).
class SelectCard extends StatelessWidget {
  const SelectCard({
    super.key,
    required this.selected,
    required this.onTap,
    required this.title,
    this.leading,
    this.subtitle,
  });

  final bool selected;
  final VoidCallback onTap;
  final String title;
  final String? leading;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final border = selected ? AppColors.blue : AppColors.grey;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDDF4FF) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border(
            top: BorderSide(color: border, width: 2),
            left: BorderSide(color: border, width: 2),
            right: BorderSide(color: border, width: 2),
            bottom: BorderSide(color: border, width: 5),
          ),
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              Text(leading!, style: const TextStyle(fontSize: 30)),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: selected ? AppColors.blueDark : AppColors.text,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: const TextStyle(color: AppColors.textLight),
                    ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: AppColors.blue),
          ],
        ),
      ),
    );
  }
}

/// Sprechblase des Maskottchens.
class MascotBubble extends StatelessWidget {
  const MascotBubble({super.key, required this.text, this.size = 56});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(Mascot.emoji, style: TextStyle(fontSize: size)),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
              ),
              border: Border.all(color: AppColors.grey, width: 2),
            ),
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
        ),
      ],
    );
  }
}

/// Kleine Statusanzeige oben (Streak, Schutz, Level).
class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.emoji,
    required this.value,
    required this.color,
    this.dim = false,
    this.onTap,
  });

  final String emoji;
  final String value;
  final Color color;
  final bool dim;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: dim ? 0.35 : 1,
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
            const SizedBox(width: 4),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: dim ? AppColors.greyDark : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fortschrittsbalken im Lern-App-Stil.
class FatProgressBar extends StatelessWidget {
  const FatProgressBar({
    super.key,
    required this.value,
    this.color = AppColors.green,
    this.height = 16,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: AppColors.grey,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0, 1)),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: v,
            child: Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(height),
              ),
              alignment: Alignment.topCenter,
              padding: EdgeInsets.only(
                top: height * 0.2,
                left: height * 0.5,
                right: height * 0.5,
              ),
              child: Container(
                height: height * 0.22,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Wochenübersicht Mo–So mit Status je Tag.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.today,
    required this.days,
    required this.workoutDays,
    required this.frozenDays,
    required this.startDay,
  });

  final DateTime today;
  final TrainingDays days;
  final Set<DateTime> workoutDays;
  final Set<DateTime> frozenDays;

  /// Tage davor (vor der Einrichtung) gelten nicht als verpasst.
  final DateTime startDay;

  @override
  Widget build(BuildContext context) {
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          _day(DateTime(monday.year, monday.month, monday.day + i)),
      ],
    );
  }

  Widget _day(DateTime d) {
    final done = workoutDays.contains(d);
    final frozen = frozenDays.contains(d);
    final planned = days.isTrainingDay(d);
    final isToday = d == today;
    final past = d.isBefore(today);
    final beforeStart = d.isBefore(startDay);

    Color bg;
    Widget inner;
    if (done) {
      bg = AppColors.orange;
      inner = const Icon(Icons.local_fire_department, color: Colors.white, size: 20);
    } else if (frozen) {
      bg = AppColors.ice;
      inner = const Text('🧊', style: TextStyle(fontSize: 16));
    } else if (planned && past && !beforeStart) {
      bg = const Color(0xFFFFDFE0);
      inner = const Icon(Icons.close, color: AppColors.red, size: 18);
    } else if (planned && !past) {
      bg = const Color(0xFFFFF4E0);
      inner = const Icon(Icons.fitness_center, color: AppColors.orange, size: 16);
    } else {
      bg = const Color(0xFFF3F3F3);
      inner = const Text('💤', style: TextStyle(fontSize: 13));
    }

    return Column(
      children: [
        Text(
          weekdayShort[d.weekday - 1],
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: isToday ? AppColors.orange : AppColors.greyDark,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: isToday
                ? Border.all(color: AppColors.orange, width: 3)
                : null,
          ),
          child: inner,
        ),
      ],
    );
  }
}

/// Umrandete Karte.
class OutlinedCard extends StatelessWidget {
  const OutlinedCard({super.key, required this.child, this.padding, this.color});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding ?? const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.grey, width: 2),
    ),
    child: child,
  );
}

void showAchievementSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
      backgroundColor: AppColors.purpleDark,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Muskelgruppen als kleine Etiketten.
class MuscleChips extends StatelessWidget {
  const MuscleChips({super.key, required this.muscles, this.color = AppColors.purpleDark});
  final Iterable<MuscleGroup> muscles;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sorted = muscles.toList()..sort((a, b) => a.index.compareTo(b.index));
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final m in sorted)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              m.label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color),
            ),
          ),
      ],
    );
  }
}
