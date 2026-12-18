import 'dart:io';
import 'dart:ui' as ui;

import 'package:duosporto/domain/exercise_catalog.dart';
import 'package:duosporto/ui/exercise_art/figure.dart';
import 'package:duosporto/ui/exercise_art/poses.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('jede Übung hat ein Bild', () {
    for (final e in exerciseCatalog) {
      expect(exerciseArt.containsKey(e.id), isTrue, reason: e.id);
    }
  });

  // Galerie zum Anschauen: ART_OUT=/pfad/galerie.png flutter test test/exercise_art_test.dart
  test('Galerie rendern', () async {
    final out = Platform.environment['ART_OUT'];
    const cell = 160.0;
    const frames = [0.0, 0.25, 0.5];
    final ids = exerciseCatalog.map((e) => e.id).toList();
    const perRow = 3; // Übungen pro Zeile
    final rows = (ids.length / perRow).ceil();
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    final w = perRow * frames.length * cell, h = rows * cell;
    canvas.drawRect(ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    for (final (i, id) in ids.indexed) {
      final art = exerciseArt[id]!;
      for (final (f, phase) in frames.indexed) {
        final x = ((i % perRow) * frames.length + f) * cell, y = (i ~/ perRow) * cell;
        canvas.save();
        canvas.translate(x, y);
        canvas.drawRect(const ui.Rect.fromLTWH(0, 0, cell, cell),
            ui.Paint()..color = (f == 0 ? const ui.Color(0xFFEEEEEE) : const ui.Color(0xFFF8F8F8))..style = ui.PaintingStyle.stroke);
        ExercisePainter(art, phase).paint(canvas, const ui.Size(cell, cell));
        canvas.restore();
      }
    }
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    if (out != null) {
      File(out).writeAsBytesSync(png!.buffer.asUint8List());
      for (final (i, id) in ids.indexed) {
        // ignore: avoid_print
        print('${i ~/ perRow}.${i % perRow}: $id');
      }
    }
  });
}
