import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/makhraj.dart';
import 'makhraj_shapes.dart';

/// Coupe de profil (visage tourné vers la droite) : la langue part de sa
/// position de repos et prend celle de la lettre, puis le point
/// d'articulation s'allume. Toucher le schéma rejoue le mouvement.
class MakhrajDiagram extends StatefulWidget {
  const MakhrajDiagram({super.key, required this.rest, required this.makhraj, this.onReplay});

  final List<Offset> rest;
  final Makhraj makhraj;
  final VoidCallback? onReplay;

  @override
  State<MakhrajDiagram> createState() => _MakhrajDiagramState();
}

class _MakhrajDiagramState extends State<MakhrajDiagram> with TickerProviderStateMixin {
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  void replay() {
    _move.forward(from: 0);
    widget.onReplay?.call();
  }

  @override
  void didUpdateWidget(MakhrajDiagram old) {
    super.didUpdateWidget(old);
    if (old.makhraj != widget.makhraj) _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: replay,
      child: AspectRatio(
        aspectRatio: 320 / 250,
        child: AnimatedBuilder(
          animation: Listenable.merge([_move, _pulse]),
          builder: (_, __) => CustomPaint(
            painter: _MakhrajPainter(
              rest: widget.rest,
              m: widget.makhraj,
              t: Curves.easeOutCubic.transform(_move.value),
              pulse: _pulse.value,
            ),
          ),
        ),
      ),
    );
  }
}

const _lineColor = Color(0xFF5A3B2E);
const _tongueFill = Color(0xFFD9776A);
const _tongueLine = Color(0xFF7A2F25);
const _lipFill = Color(0xFFE6A59A);
const _velumFill = Color(0xFFE9C9BD);
const _zoneFill = Color(0x8CF3D58A);
const _markColor = Color(0xFFC9791A);
const _nasalColor = Color(0xFF2F6F8F);
const _labelColor = Color(0xFF8A7A6C);

class _MakhrajPainter extends CustomPainter {
  _MakhrajPainter({required this.rest, required this.m, required this.t, required this.pulse});

  final List<Offset> rest;
  final Makhraj m;
  final double t; // 0 = repos, 1 = position de la lettre
  final double pulse;

  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _fill(Color c) => Paint()..color = c;

  /// Dos de la langue lissé (Catmull-Rom), puis dessous et plancher de la bouche.
  Path _tongue(List<Offset> pts) {
    final p = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i > 0 ? pts[i - 1] : pts[i];
      final p1 = pts[i], p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      p.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    final tip = pts.last;
    p
      ..cubicTo(tip.dx - 4, tip.dy + 14, tip.dx - 22, tip.dy + 22, 222, 166)
      ..cubicTo(200, 174, 160, 180, 136, 204)
      ..lineTo(pts[0].dx, pts[0].dy)
      ..close();
    return p;
  }

  void _dashed(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 5, metric.length)), paint);
        d += 9;
      }
    }
  }

  void _label(Canvas canvas, String text, Offset at) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 10, color: _labelColor)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(0, tp.height * 0.8));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 250);
    final shown = t > 0.55; // la zone et le point s'allument en fin de mouvement

    // Zone d'articulation (gorge, cavité)
    if (shown) {
      final zone = m.zone;
      if (zone == 'jawf') canvas.drawPath(MakhrajShapes.jawf(), _fill(_zoneFill));
      final rect = switch (zone) {
        'throat_deep' => const Rect.fromLTWH(106, 196, 30, 30),
        'throat_mid' => const Rect.fromLTWH(106, 150, 30, 36),
        'throat_top' => const Rect.fromLTWH(108, 104, 30, 36),
        _ => null,
      };
      if (rect != null) {
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)), _fill(_zoneFill));
      }
    }

    // Anatomie fixe
    final line = _stroke(_lineColor, 2.2);
    canvas
      ..drawPath(MakhrajShapes.nose(), _stroke(_lineColor, 2.4))
      ..drawPath(MakhrajShapes.nasal(), line)
      ..drawPath(MakhrajShapes.palate(), line)
      ..drawPath(MakhrajShapes.velum(), _fill(_velumFill))
      ..drawPath(MakhrajShapes.velum(), _stroke(_lineColor, 2))
      ..drawPath(MakhrajShapes.pharynx(), line)
      ..drawPath(MakhrajShapes.glottis(), line)
      ..drawPath(MakhrajShapes.larynx(), line);
    for (final tooth in [MakhrajShapes.upperTooth(), MakhrajShapes.lowerTooth()]) {
      canvas
        ..drawPath(tooth, _fill(const Color(0xFFFFFDF8)))
        ..drawPath(tooth, _stroke(_lineColor, 1.6));
    }
    canvas.drawPath(MakhrajShapes.chin(), _stroke(_lineColor, 2.4));

    // Langue : de la position de repos à celle de la lettre
    final n = math.min(rest.length, m.tongue.length);
    final pts = [for (var i = 0; i < n; i++) Offset.lerp(rest[i], m.tongue[i], t)!];
    final tongue = _tongue(pts);
    canvas
      ..drawPath(tongue, _fill(_tongueFill))
      ..drawPath(tongue, _stroke(_tongueLine, 2));

    // Lèvres : elles prennent leur forme au début du mouvement
    final (up, lo) = MakhrajShapes.lips(t < 0.3 ? 'rest' : m.lips);
    for (final lip in [up, lo]) {
      canvas
        ..drawPath(lip, _fill(_lipFill))
        ..drawPath(lip, _stroke(_tongueLine, 2));
    }

    if (shown && m.itbaq) {
      final arrow = Path()
        ..moveTo(160, 140)
        ..lineTo(160, 118)
        ..moveTo(154, 124)
        ..lineTo(160, 116)
        ..lineTo(166, 124);
      canvas.drawPath(arrow, _stroke(_tongueLine, 2));
    }
    if (shown && m.nasal) {
      final p = _stroke(_nasalColor, 2.2);
      _dashed(canvas, MakhrajShapes.nasalFlow(), p);
      canvas.drawPath(
          Path()
            ..moveTo(266, 78)
            ..lineTo(274, 85)
            ..lineTo(264, 89),
          p);
    }

    // Point d'articulation, avec un halo qui pulse
    final mark = m.mark;
    if (shown && mark != null) {
      canvas
        ..drawCircle(mark, 7 + 6 * pulse, _fill(const Color(0xFFE8B04A).withValues(alpha: 0.45 * (1 - pulse))))
        ..drawCircle(mark, 4.5, _fill(_markColor))
        ..drawCircle(mark, 4.5, _stroke(Colors.white, 1.5));
    }

    _label(canvas, 'Nez', const Offset(286, 44));
    _label(canvas, 'Lèvres', const Offset(288, 166));
    _label(canvas, 'Palais', const Offset(188, 81));
    _label(canvas, 'Gorge', const Offset(70, 160));
    _label(canvas, 'Langue', const Offset(176, 158));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MakhrajPainter old) => old.t != t || old.pulse != pulse || old.m != m;
}
