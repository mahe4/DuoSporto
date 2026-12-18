import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Punkt im 100×100-Zeichenraster (y nach unten, Boden bei y = 88).
typedef V = (double, double);

Offset _o(V v) => Offset(v.$1, v.$2);
V _lerp(V a, V b, double t) =>
    (a.$1 + (b.$1 - a.$1) * t, a.$2 + (b.$2 - a.$2) * t);
V? _lerpN(V? a, V? b, double t) =>
    a == null ? b : (b == null ? a : _lerp(a, b, t));

/// Eine Körperhaltung. „1“ = nahe Seite (vorn), „2“ = ferne Seite.
class Pose {
  const Pose({
    required this.head,
    required this.neck,
    required this.hip,
    required this.e1,
    required this.h1,
    required this.e2,
    required this.h2,
    required this.k1,
    required this.f1,
    required this.k2,
    required this.f2,
    this.back,
    this.toe1,
    this.toe2,
    this.x,
  });

  final V head, neck, hip, e1, h1, e2, h2, k1, f1, k2, f2;

  /// Kontrollpunkt für einen gebogenen Rücken (Katze-Kuh, Crunch).
  final V? back;

  /// Optionale Zehenspitzen; sonst aus dem Unterschenkel berechnet.
  final V? toe1, toe2;

  /// Freier Zusatzpunkt für Geräte (z.B. Springseil).
  final V? x;

  Pose copyWith({
    V? head,
    V? neck,
    V? hip,
    V? e1,
    V? h1,
    V? e2,
    V? h2,
    V? k1,
    V? f1,
    V? k2,
    V? f2,
    V? back,
    V? toe1,
    V? toe2,
    V? x,
  }) => Pose(
    head: head ?? this.head,
    neck: neck ?? this.neck,
    hip: hip ?? this.hip,
    e1: e1 ?? this.e1,
    h1: h1 ?? this.h1,
    e2: e2 ?? this.e2,
    h2: h2 ?? this.h2,
    k1: k1 ?? this.k1,
    f1: f1 ?? this.f1,
    k2: k2 ?? this.k2,
    f2: f2 ?? this.f2,
    back: back ?? this.back,
    toe1: toe1 ?? this.toe1,
    toe2: toe2 ?? this.toe2,
    x: x ?? this.x,
  );

  /// Ganze Figur verschieben.
  Pose shift(double dx, double dy) {
    V m(V v) => (v.$1 + dx, v.$2 + dy);
    V? mn(V? v) => v == null ? null : m(v);
    return Pose(
      head: m(head),
      neck: m(neck),
      hip: m(hip),
      e1: m(e1),
      h1: m(h1),
      e2: m(e2),
      h2: m(h2),
      k1: m(k1),
      f1: m(f1),
      k2: m(k2),
      f2: m(f2),
      back: mn(back),
      toe1: mn(toe1),
      toe2: mn(toe2),
      x: mn(x),
    );
  }

  /// Nahe und ferne Seite tauschen (z.B. anderes Bein vorn).
  Pose swapSides() => Pose(
    head: head,
    neck: neck,
    hip: hip,
    e1: e2,
    h1: h2,
    e2: e1,
    h2: h1,
    k1: k2,
    f1: f2,
    k2: k1,
    f2: f1,
    back: back,
    toe1: toe2,
    toe2: toe1,
    x: x,
  );
}

enum Face { side, front }

/// Gerät oder Hilfsmittel im Bild.
sealed class Prop {
  const Prop();
}

class Wall extends Prop {
  const Wall(this.x);
  final double x;
}

class Chair extends Prop {
  const Chair({
    required this.x0,
    required this.x1,
    required this.seatY,
    this.backOnLeft = true,
  });
  final double x0, x1, seatY;
  final bool backOnLeft;
}

class Bar extends Prop {
  const Bar(this.y);
  final double y;
}

class Rower extends Prop {
  const Rower();
}

class Treadmill extends Prop {
  const Treadmill();
}

class Bike extends Prop {
  const Bike();
}

class Dumbbells extends Prop {
  const Dumbbells({this.front = false});
  final bool front;
}

class Kettlebell extends Prop {
  const Kettlebell();
}

/// Band von den Händen zu den Füßen (oder nur zwischen den Händen).
class Band extends Prop {
  const Band({this.toFeet = true});
  final bool toFeet;
}

/// Springseil durch den Zusatzpunkt der Pose.
class Rope extends Prop {
  const Rope();
}

/// Bildbeschreibung einer Übung: Haltungen, zwischen denen animiert wird.
class ExerciseArt {
  const ExerciseArt(
    this.poses, {
    this.face = Face.side,
    this.look,
    this.dir = 1,
    this.props = const [],
    this.mat = false,
    this.ground = true,
    this.period = 1.4,
    this.loop = false,
  });

  final List<Pose> poses;
  final Face face;

  /// Blickrichtung (Schnauze) für die Seitenansicht; Standard: (dir, 0).
  final V? look;

  /// 1 = Figur schaut nach rechts, -1 = nach links (für die Zehen).
  final int dir;
  final List<Prop> props;
  final bool mat;
  final bool ground;

  /// Sekunden pro Wechsel zwischen zwei Haltungen.
  final double period;

  /// true: Haltungen der Reihe nach im Kreis, sonst hin und zurück.
  final bool loop;

  /// Haltung zum Zeitpunkt [phase] (0..1 über einen ganzen Durchlauf).
  Pose poseAt(double phase) {
    if (poses.length == 1) return poses.first;
    final seq = loop
        ? [...poses, poses.first]
        : [...poses, ...poses.reversed.skip(1)];
    final segments = seq.length - 1;
    final p = (phase % 1) * segments;
    final i = p.floor().clamp(0, segments - 1);
    final t = Curves.easeInOut.transform(p - i);
    return _lerpPose(_withToes(seq[i]), _withToes(seq[i + 1]), t);
  }

  /// Dauer eines ganzen Durchlaufs.
  Duration get cycle {
    if (poses.length == 1) return Duration.zero;
    final segments = loop ? poses.length : (poses.length - 1) * 2;
    return Duration(milliseconds: (period * 1000 * segments).round());
  }

  Pose _withToes(Pose p) => p.copyWith(
    toe1: p.toe1 ?? _toe(p.k1, p.f1),
    toe2: p.toe2 ?? _toe(p.k2, p.f2),
  );

  V _toe(V knee, V foot) {
    final dx = foot.$1 - knee.$1, dy = foot.$2 - knee.$2;
    final len = math.max(0.001, math.sqrt(dx * dx + dy * dy));
    // Unterschenkel um 90° in Blickrichtung drehen.
    final tx = dir > 0 ? dy / len : -dy / len;
    final ty = dir > 0 ? -dx / len : dx / len;
    return (foot.$1 + tx * 4.5, foot.$2 + ty * 4.5);
  }

  static Pose _lerpPose(Pose a, Pose b, double t) => Pose(
    head: _lerp(a.head, b.head, t),
    neck: _lerp(a.neck, b.neck, t),
    hip: _lerp(a.hip, b.hip, t),
    e1: _lerp(a.e1, b.e1, t),
    h1: _lerp(a.h1, b.h1, t),
    e2: _lerp(a.e2, b.e2, t),
    h2: _lerp(a.h2, b.h2, t),
    k1: _lerp(a.k1, b.k1, t),
    f1: _lerp(a.f1, b.f1, t),
    k2: _lerp(a.k2, b.k2, t),
    f2: _lerp(a.f2, b.f2, t),
    back: _lerpN(a.back, b.back, t),
    toe1: _lerpN(a.toe1, b.toe1, t),
    toe2: _lerpN(a.toe2, b.toe2, t),
    x: _lerpN(a.x, b.x, t),
  );
}

class _C {
  static const body = Color(0xFFFF7A1F);
  static const far = Color(0xFFD9600B);
  static const white = Color(0xFFFFFFFF);
  static const dark = Color(0xFF3C3C3C);
  static const prop = Color(0xFFB4BEC9);
  static const propDark = Color(0xFF6B7785);
  static const ground = Color(0xFFE5E5E5);
  static const mat = Color(0xFFE9CCFF);
}

class ExercisePainter extends CustomPainter {
  ExercisePainter(this.art, this.phase);
  final ExerciseArt art;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 100;
    canvas.save();
    canvas.translate((size.width - 100 * s) / 2, (size.height - 100 * s) / 2);
    canvas.scale(s);
    final p = art.poseAt(phase);

    if (art.ground) {
      canvas.drawLine(
        const Offset(4, 88.5),
        const Offset(96, 88.5),
        _stroke(_C.ground, 1.5),
      );
    }
    if (art.mat) {
      canvas.drawRRect(
        RRect.fromLTRBR(8, 86.5, 92, 89.5, const Radius.circular(1.5)),
        Paint()..color = _C.mat,
      );
    }
    for (final prop in art.props) {
      _backProp(canvas, prop, p);
    }
    if (art.face == Face.front) {
      _front(canvas, p);
    } else {
      _side(canvas, p);
    }
    for (final prop in art.props) {
      _handProp(canvas, prop, p);
    }
    canvas.restore();
  }

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  Paint _fill(Color c) => Paint()..color = c;

  void _limb(Canvas c, V a, V b, V d, Color col, double w) {
    final path = Path()
      ..moveTo(a.$1, a.$2)
      ..lineTo(b.$1, b.$2)
      ..lineTo(d.$1, d.$2);
    c.drawPath(path, _stroke(col, w));
  }

  void _leg(Canvas c, V hip, V knee, V foot, V? toe, Color col) {
    _limb(c, hip, knee, foot, col, 6.5);
    if (toe != null) c.drawLine(_o(foot), _o(toe), _stroke(col, 4.5));
  }

  void _arm(Canvas c, V sh, V el, V hand, Color col) {
    _limb(c, sh, el, hand, col, 5);
    c.drawCircle(_o(hand), 2.9, _fill(col));
  }

  void _torso(Canvas c, Pose p, double w) {
    final path = Path()..moveTo(p.neck.$1, p.neck.$2);
    final b = p.back;
    if (b != null) {
      path.quadraticBezierTo(b.$1, b.$2, p.hip.$1, p.hip.$2);
    } else {
      path.lineTo(p.hip.$1, p.hip.$2);
    }
    c.drawPath(path, _stroke(_C.body, w));
  }

  void _side(Canvas c, Pose p) {
    _arm(c, p.neck, p.e2, p.h2, _C.far);
    _leg(c, p.hip, p.k2, p.f2, p.toe2, _C.far);
    _torso(c, p, 11);
    _leg(c, p.hip, p.k1, p.f1, p.toe1, _C.body);
    _head(c, p, art.look ?? (art.dir.toDouble(), 0));
    _arm(c, p.neck, p.e1, p.h1, _C.body);
  }

  void _front(Canvas c, Pose p) {
    final shL = (p.neck.$1 - 7, p.neck.$2 + 2);
    final shR = (p.neck.$1 + 7, p.neck.$2 + 2);
    final hipL = (p.hip.$1 - 4, p.hip.$2);
    final hipR = (p.hip.$1 + 4, p.hip.$2);
    _leg(c, hipL, p.k1, p.f1, null, _C.body);
    _leg(c, hipR, p.k2, p.f2, null, _C.body);
    final torso = Path()
      ..moveTo(shL.$1, shL.$2)
      ..lineTo(shR.$1, shR.$2)
      ..lineTo(hipR.$1 + 2, hipR.$2)
      ..lineTo(hipL.$1 - 2, hipL.$2)
      ..close();
    c.drawPath(torso, _fill(_C.body));
    c.drawPath(torso, _stroke(_C.body, 5));
    _arm(c, shL, p.e1, p.h1, _C.body);
    _arm(c, shR, p.e2, p.h2, _C.body);
    _head(c, p, null);
  }

  /// Fuchskopf; [look] null = Blick zum Betrachter.
  void _head(Canvas c, Pose p, V? look) {
    final h = _o(p.head);
    var up = h - _o(p.neck);
    up = up / math.max(0.001, up.distance);
    Offset rot(Offset v, double deg) {
      final r = deg * math.pi / 180;
      return Offset(
        v.dx * math.cos(r) - v.dy * math.sin(r),
        v.dx * math.sin(r) + v.dy * math.cos(r),
      );
    }

    for (final sign in [-1.0, 1.0]) {
      final dirv = rot(up, 38 * sign);
      final side = rot(dirv, 90);
      final base = h + dirv * 4.5;
      final tip = h + dirv * 12;
      final ear = Path()
        ..moveTo((base + side * 3.6).dx, (base + side * 3.6).dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo((base - side * 3.6).dx, (base - side * 3.6).dy)
        ..close();
      c.drawPath(ear, _fill(_C.body));
      c.drawPath(ear, _stroke(_C.body, 1.5));
      final inner = Path()
        ..moveTo((base + side * 1.7).dx, (base + side * 1.7).dy)
        ..lineTo((h + dirv * 9.5).dx, (h + dirv * 9.5).dy)
        ..lineTo((base - side * 1.7).dx, (base - side * 1.7).dy)
        ..close();
      c.drawPath(inner, _fill(_C.dark));
    }
    c.drawCircle(h, 7.2, _fill(_C.body));

    if (look == null) {
      final down = -up;
      final right = rot(up, 90);
      c.drawCircle(h + down * 3.2, 4.2, _fill(_C.white));
      c.drawCircle(h + right * 2.8 - down * 0.8, 1.2, _fill(_C.dark));
      c.drawCircle(h - right * 2.8 - down * 0.8, 1.2, _fill(_C.dark));
      c.drawCircle(h + down * 3.0, 1.3, _fill(_C.dark));
      return;
    }
    var l = Offset(look.$1, look.$2);
    l = l / math.max(0.001, l.distance);
    // „Kinn“-Richtung: senkrecht zur Blickrichtung, weg von den Ohren.
    var chin = Offset(-l.dy, l.dx);
    if (chin.dx * up.dx + chin.dy * up.dy > 0) chin = -chin;
    final tip = h + l * 9.5 + chin * 1.2;
    final snout = Path()
      ..moveTo((h + l * 1.5 - chin * 3.2).dx, (h + l * 1.5 - chin * 3.2).dy)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo((h + l * 1.5 + chin * 5.2).dx, (h + l * 1.5 + chin * 5.2).dy)
      ..close();
    c.drawPath(snout, _fill(_C.body));
    c.drawPath(snout, _stroke(_C.body, 1.2));
    // Helle Unterseite der Schnauze
    final cheek = Path()
      ..moveTo((h + l * 1 + chin * 1.8).dx, (h + l * 1 + chin * 1.8).dy)
      ..lineTo((tip - l * 1.2).dx, (tip - l * 1.2).dy)
      ..lineTo((h + l * 1.5 + chin * 5.6).dx, (h + l * 1.5 + chin * 5.6).dy)
      ..close();
    c.drawPath(cheek, _fill(_C.white));
    c.drawCircle(tip, 1.7, _fill(_C.dark));
    c.drawCircle(h + l * 2.6 - chin * 2.0, 1.25, _fill(_C.dark));
  }

  void _backProp(Canvas c, Prop prop, Pose p) {
    final line = _stroke(_C.prop, 3);
    final dark = _stroke(_C.propDark, 3);
    switch (prop) {
      case Wall(:final x):
        c.drawLine(Offset(x, 4), Offset(x, 88.5), _stroke(_C.prop, 4));
      case Chair(:final x0, :final x1, :final seatY, :final backOnLeft):
        c.drawLine(
          Offset(x0, seatY),
          Offset(x1, seatY),
          _stroke(_C.propDark, 3.5),
        );
        c.drawLine(Offset(x0 + 1.5, seatY), Offset(x0 + 1.5, 88), line);
        c.drawLine(Offset(x1 - 1.5, seatY), Offset(x1 - 1.5, 88), line);
        final bx = backOnLeft ? x0 + 1.5 : x1 - 1.5;
        c.drawLine(Offset(bx, seatY), Offset(bx, seatY - 20), dark);
      case Bar(:final y):
        c.drawLine(Offset(14, y), Offset(86, y), _stroke(_C.propDark, 3));
        c.drawLine(Offset(14, y), Offset(14, 2), line);
        c.drawLine(Offset(86, y), Offset(86, 2), line);
      case Rower():
        c.drawLine(
          const Offset(6, 84),
          const Offset(80, 84),
          _stroke(_C.prop, 4),
        );
        c.drawLine(const Offset(6, 84), const Offset(6, 88), line);
        c.drawLine(const Offset(80, 82), const Offset(84, 88), line);
        c.drawCircle(const Offset(82, 72), 10, _fill(_C.prop));
        c.drawCircle(const Offset(82, 72), 3, _fill(_C.propDark));
        // Fußstütze
        c.drawLine(const Offset(63, 72), const Offset(66, 84), dark);
        // Sitz unter der Hüfte
        c.drawRRect(
          RRect.fromLTRBR(
            p.hip.$1 - 6,
            78,
            p.hip.$1 + 6,
            82,
            const Radius.circular(2),
          ),
          _fill(_C.propDark),
        );
        // Kette zum Griff
        final hand = _o(_mid(p.h1, p.h2));
        c.drawLine(hand, const Offset(80, 68), _stroke(_C.propDark, 1.2));
      case Treadmill():
        c.drawRRect(
          RRect.fromLTRBR(10, 84, 84, 89, const Radius.circular(2.5)),
          _fill(_C.prop),
        );
        c.drawLine(
          const Offset(80, 85),
          const Offset(74, 38),
          _stroke(_C.prop, 3.5),
        );
        c.drawRRect(
          RRect.fromLTRBR(66, 34, 82, 40, const Radius.circular(2)),
          _fill(_C.propDark),
        );
        c.drawLine(const Offset(76, 50), const Offset(60, 50), line);
      case Bike():
        c.drawLine(
          const Offset(26, 88),
          const Offset(84, 88),
          _stroke(_C.propDark, 3),
        );
        c.drawCircle(const Offset(72, 76), 10, _fill(_C.prop));
        c.drawLine(const Offset(52, 76), const Offset(36, 88), line);
        c.drawLine(const Offset(40, 56), const Offset(52, 76), line);
        c.drawLine(const Offset(52, 76), const Offset(66, 46), line);
        c.drawLine(const Offset(66, 46), const Offset(70, 40), line);
        c.drawLine(const Offset(66, 40), const Offset(73, 40), dark);
        c.drawRRect(
          RRect.fromLTRBR(34, 53, 46, 57, const Radius.circular(2)),
          _fill(_C.propDark),
        );
        c.drawCircle(const Offset(52, 76), 2.5, _fill(_C.propDark));
      default:
        break;
    }
  }

  void _handProp(Canvas c, Prop prop, Pose p) {
    switch (prop) {
      case Dumbbells(:final front):
        for (final h in [p.h1, p.h2]) {
          final o = _o(h);
          if (front) {
            c.drawLine(
              o - const Offset(4, 0),
              o + const Offset(4, 0),
              _stroke(_C.propDark, 2),
            );
            c.drawRRect(
              Rect.fromCenter(
                center: o - const Offset(5, 0),
                width: 3,
                height: 7,
              ).toRRect(1),
              _fill(_C.dark),
            );
            c.drawRRect(
              Rect.fromCenter(
                center: o + const Offset(5, 0),
                width: 3,
                height: 7,
              ).toRRect(1),
              _fill(_C.dark),
            );
          } else {
            c.drawRRect(
              Rect.fromCenter(center: o, width: 7, height: 5).toRRect(2),
              _fill(_C.dark),
            );
          }
        }
      case Kettlebell():
        final m = _o(_mid(p.h1, p.h2));
        c.drawCircle(m + const Offset(0, 5.5), 5, _fill(_C.dark));
        c.drawCircle(m + const Offset(0, 1), 2.6, _stroke(_C.dark, 1.6));
      case Band(:final toFeet):
        final paint = _stroke(const Color(0xFF58CC02), 1.6);
        if (toFeet) {
          c.drawLine(_o(p.h1), _o(p.toe1 ?? p.f1), paint);
          c.drawLine(_o(p.h2), _o(p.toe2 ?? p.f2), paint);
        } else {
          c.drawLine(_o(p.h1), _o(p.h2), _stroke(const Color(0xFF58CC02), 2.2));
        }
      case Rope():
        final x = p.x;
        if (x == null) break;
        final path = Path()
          ..moveTo(p.h1.$1, p.h1.$2)
          ..quadraticBezierTo(x.$1, x.$2, p.h2.$1, p.h2.$2);
        c.drawPath(path, _stroke(_C.propDark, 1.4));
      default:
        break;
    }
  }

  V _mid(V a, V b) => ((a.$1 + b.$1) / 2, (a.$2 + b.$2) / 2);

  @override
  bool shouldRepaint(ExercisePainter old) =>
      old.phase != phase || old.art != art;
}

extension on Rect {
  RRect toRRect(double r) => RRect.fromRectAndRadius(this, Radius.circular(r));
}

/// Animierte Übungsfigur. Mit [animate] = false wird nur die erste
/// Haltung gezeigt (z.B. als kleines Vorschaubild).
class ExerciseIllustration extends StatefulWidget {
  const ExerciseIllustration({
    super.key,
    required this.art,
    this.size = 200,
    this.animate = true,
  });
  final ExerciseArt art;
  final double size;
  final bool animate;

  @override
  State<ExerciseIllustration> createState() => _ExerciseIllustrationState();
}

class _ExerciseIllustrationState extends State<ExerciseIllustration>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setup();
  }

  @override
  void didUpdateWidget(ExerciseIllustration old) {
    super.didUpdateWidget(old);
    if (old.art != widget.art || old.animate != widget.animate) _setup();
  }

  void _setup() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final cycle = widget.art.cycle;
    if (!widget.animate || reduce || cycle == Duration.zero) {
      _ctrl?.dispose();
      _ctrl = null;
      return;
    }
    if (_ctrl == null) {
      _ctrl = AnimationController(vsync: this, duration: cycle)..repeat();
    } else {
      _ctrl!
        ..duration = cycle
        ..repeat();
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;
    Widget paint(double phase) => CustomPaint(
      size: Size.square(widget.size),
      painter: ExercisePainter(widget.art, phase),
    );
    return Semantics(
      image: true,
      label: 'Bewegungsablauf der Übung',
      child: SizedBox.square(
        dimension: widget.size,
        child: ctrl == null
            ? paint(0)
            : AnimatedBuilder(
                animation: ctrl,
                builder: (_, _) => paint(ctrl.value),
              ),
      ),
    );
  }
}
