import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/db.dart';
import '../../data/repository.dart';
import '../../domain/streak.dart';
import '../../state/app_state.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

enum _Range { m1, m3, all }

class WeightScreen extends ConsumerStatefulWidget {
  const WeightScreen({super.key, required this.snap});
  final AppSnapshot snap;

  @override
  ConsumerState<WeightScreen> createState() => _WeightScreenState();
}

class _WeightScreenState extends ConsumerState<WeightScreen> {
  _Range _range = _Range.m1;

  Future<void> _add({WeightEntry? edit}) async {
    final controller = TextEditingController(
      text: edit != null
          ? edit.kg.toStringAsFixed(1).replaceAll('.', ',')
          : widget.snap.weights.isNotEmpty
          ? widget.snap.weights.last.kg.toStringAsFixed(1).replaceAll('.', ',')
          : '',
    );
    var day = edit?.day ?? dateOnly(DateTime.now());
    final result = await showModalBottomSheet<(DateTime, double)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            24 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Gewicht eintragen',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(suffixText: 'kg'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text(DateFormat('EEEE, d. MMMM', 'de').format(day)),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: day,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setSheet(() => day = dateOnly(picked));
                },
              ),
              const SizedBox(height: 8),
              ChunkyButton(
                label: 'Speichern',
                onPressed: () {
                  final kg = parseDecimal(controller.text);
                  if (kg == null || kg < 20 || kg > 400) return;
                  Navigator.pop(context, (day, kg));
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (result == null) return;
    final r = await ref.read(appProvider.notifier).saveWeight(result.$1, result.$2);
    if (!mounted) return;
    if (r.xp > 0) showAchievementSnack(context, '⚖️ Eingetragen! +${r.xp} XP');
    for (final a in r.newAchievements) {
      showAchievementSnack(context, '${a.emoji} Neues Abzeichen: ${a.title}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snap;
    final weights = s.weights;
    final p = s.profile;
    final latest = weights.isEmpty ? null : weights.last;
    final first = weights.isEmpty ? null : weights.first;

    return Scaffold(
      appBar: AppBar(title: const Text('Gewicht')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Eintragen', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: weights.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: MascotBubble(
                  text: 'Noch keine Einträge. Trag dein Gewicht ein – am besten morgens, immer zur gleichen Zeit.',
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Tile(
                        label: 'Aktuell',
                        value: formatKg(latest!.kg),
                        color: AppColors.blue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Tile(
                        label: 'Seit Start',
                        value: _signed(latest.kg - first!.kg),
                        color: latest.kg <= first.kg ? AppColors.green : AppColors.orange,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Tile(
                        label: p.targetWeightKg != null ? 'Bis Ziel' : 'BMI',
                        value: p.targetWeightKg != null
                            ? formatKg((latest.kg - p.targetWeightKg!).abs())
                            : p.heightCm != null
                            ? _bmi(latest.kg, p.heightCm!).toStringAsFixed(1).replaceAll('.', ',')
                            : '–',
                        color: AppColors.purpleDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SegmentedButton<_Range>(
                  segments: const [
                    ButtonSegment(value: _Range.m1, label: Text('1 Monat')),
                    ButtonSegment(value: _Range.m3, label: Text('3 Monate')),
                    ButtonSegment(value: _Range.all, label: Text('Alles')),
                  ],
                  selected: {_range},
                  onSelectionChanged: (v) => setState(() => _range = v.first),
                ),
                const SizedBox(height: 16),
                SizedBox(height: 240, child: _chart(weights, p.targetWeightKg)),
                const SizedBox(height: 8),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Legend(color: AppColors.blue, text: 'Gewicht'),
                    SizedBox(width: 16),
                    _Legend(color: AppColors.orange, text: '7-Tage-Schnitt'),
                  ],
                ),
                if (p.heightCm != null && p.targetWeightKg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'BMI: ${_bmi(latest.kg, p.heightCm!).toStringAsFixed(1).replaceAll('.', ',')}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textLight, fontWeight: FontWeight.w700),
                  ),
                ],
                const SizedBox(height: 20),
                Text('Verlauf', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                for (var i = weights.length - 1; i >= 0; i--)
                  Dismissible(
                    key: ValueKey(weights[i].day),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      color: AppColors.red,
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    onDismissed: (_) => ref.read(appProvider.notifier).deleteWeight(weights[i].day),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: () => _add(edit: weights[i]),
                      title: Text(
                        formatKg(weights[i].kg),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(DateFormat('EEEE, d. MMMM y', 'de').format(weights[i].day)),
                      trailing: i > 0
                          ? Text(
                              _signed(weights[i].kg - weights[i - 1].kg),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: weights[i].kg <= weights[i - 1].kg ? AppColors.green : AppColors.orange,
                              ),
                            )
                          : null,
                    ),
                  ),
              ],
            ),
    );
  }

  static double _bmi(double kg, double cm) => kg / pow(cm / 100, 2);

  static String _signed(double d) {
    final sign = d > 0 ? '+' : (d < 0 ? '−' : '±');
    return '$sign${d.abs().toStringAsFixed(1).replaceAll('.', ',')} kg';
  }

  Widget _chart(List<WeightEntry> all, double? target) {
    final now = dateOnly(DateTime.now());
    final from = switch (_range) {
      _Range.m1 => now.subtract(const Duration(days: 30)),
      _Range.m3 => now.subtract(const Duration(days: 91)),
      _Range.all => all.first.day,
    };
    final entries = all.where((e) => !e.day.isBefore(from)).toList();
    if (entries.isEmpty) {
      return const Center(child: Text('Keine Einträge in diesem Zeitraum'));
    }
    double x(DateTime d) => d.difference(from).inDays.toDouble();

    final spots = [for (final e in entries) FlSpot(x(e.day), e.kg)];
    // 7-Tage-Schnitt über alle Einträge der letzten 7 Tage je Punkt.
    final avg = <FlSpot>[];
    for (final e in entries) {
      final window = all.where(
        (o) => !o.day.isAfter(e.day) && e.day.difference(o.day).inDays < 7,
      );
      final mean = window.fold<double>(0, (a, o) => a + o.kg) / window.length;
      avg.add(FlSpot(x(e.day), mean));
    }

    final values = [...entries.map((e) => e.kg), ?target];
    final minY = (values.reduce(min) - 1).floorToDouble();
    final maxY = (values.reduce(max) + 1).ceilToDouble();
    final maxX = max(1.0, x(now));

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.grey, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (target != null)
              HorizontalLine(
                y: target,
                color: AppColors.green,
                strokeWidth: 2,
                dashArray: [6, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  labelResolver: (_) => 'Ziel',
                  style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w800),
                ),
              ),
          ],
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(v.toStringAsFixed(0), style: const TextStyle(fontSize: 11)),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: max(1, (maxX / 4).roundToDouble()),
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  DateFormat('d.M.').format(from.add(Duration(days: v.round()))),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: AppColors.blue,
            barWidth: 3,
            dotData: FlDotData(show: spots.length < 40),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.blue.withValues(alpha: 0.12),
            ),
          ),
          if (avg.length > 1)
            LineChartBarData(
              spots: avg,
              isCurved: true,
              color: AppColors.orange,
              barWidth: 2,
              dotData: const FlDotData(show: false),
            ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => OutlinedCard(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
    child: Column(
      children: [
        Text(label, style: const TextStyle(color: AppColors.textLight, fontWeight: FontWeight.w700, fontSize: 12)),
        const SizedBox(height: 4),
        FittedBox(
          child: Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: color)),
        ),
      ],
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(width: 14, height: 4, color: color),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(fontSize: 12, color: AppColors.textLight)),
    ],
  );
}
