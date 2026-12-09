import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/palette.dart';

/// Éléments du design premium partagés par les modules : médaillons étoilés,
/// titres de section ornés, étiquettes et bandeaux à motif. Chaque module
/// garde sa couleur (celle du fond de son logo) ; l'or sert aux ornements.

/// Bandeau d'un module : sa couleur, le motif d'étoiles et un liseré doré.
class PremiumBannerDecoration extends Decoration {
  const PremiumBannerDecoration({required this.color, this.radius = 20});

  final Color color;
  final double radius;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _BannerPainter(this);
}

class _BannerPainter extends BoxPainter {
  _BannerPainter(this.d);
  final PremiumBannerDecoration d;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    final rect = offset & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(d.radius));
    canvas.drawRRect(rrect, Paint()..color = P.moduleBar(d.color));
    canvas.save();
    canvas.clipRRect(rrect);
    paintStars(canvas, rect, const Color(0xFFE8D3A6).withValues(alpha: P.dark ? 0.16 : 0.24));
    canvas.restore();
    canvas.drawRRect(
        rrect.deflate(0.4),
        Paint()
          ..color = P.gold.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8);
  }
}

/// Motif d'étoiles à huit branches sur [rect].
void paintStars(Canvas canvas, Rect rect, Color color) {
  const step = 26.0;
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.7;
  for (var y = rect.top; y < rect.bottom + step; y += step) {
    for (var x = rect.left; x < rect.right + step; x += step) {
      final c = Offset(x + step / 2, y + step / 2);
      const r = step * 0.42, i = step * 0.15;
      final path = Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + i, c.dy - i)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx + i, c.dy + i)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - i, c.dy + i)
        ..lineTo(c.dx - r, c.dy)
        ..lineTo(c.dx - i, c.dy - i)
        ..close();
      canvas.drawPath(path, paint);
    }
  }
}

/// Médaillon étoilé (étoile à huit branches) portant un numéro.
/// [done] : leçon validée (coche) ; [active] false : pas encore commencé (gris).
class StarMedal extends StatelessWidget {
  const StarMedal({
    super.key,
    required this.label,
    required this.color,
    this.done = false,
    this.active = true,
    this.size = 38,
  });

  final String label;
  final Color color;
  final bool done;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fill = active || done ? P.moduleBar(color) : P.muted.withValues(alpha: 0.35);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MedalPainter(fill, P.gold),
        child: Center(
          child: done
              ? Icon(Icons.check_rounded, color: Colors.white, size: size * 0.45)
              : label.isEmpty
                  // sans numéro : un livre ouvert
                  ? Icon(Icons.auto_stories_rounded, color: Colors.white, size: size * 0.4)
                  : Text(label,
                  style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: label.length > 2 ? size * 0.26 : size * 0.32,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
        ),
      ),
    );
  }
}

class _MedalPainter extends CustomPainter {
  _MedalPainter(this.fill, this.gold);
  final Color fill;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final path = Path();
    // 16 sommets : pointes (rayon r) et creux (rayon 0.78 r).
    for (var k = 0; k < 16; k++) {
      final a = -math.pi / 2 + k * math.pi / 8;
      final rr = k.isEven ? r : r * 0.78;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
        path,
        Paint()
          ..color = gold.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8);
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.fill != fill || old.gold != gold;
}

/// Titre de section orné : « ◆ LEÇONS ——— » en or.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.padding = EdgeInsets.zero});

  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final gold = P.dark ? P.gold : const Color(0xFF9A7B3C);
    return Padding(
      padding: padding,
      child: Row(children: [
        Text('◆ ', style: TextStyle(fontSize: 10, color: P.gold)),
        Flexible(
          child: Text(text,
              style: TextStyle(
                  fontFamily: 'Roboto', fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.4, color: gold)),
        ),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, color: P.goldLine)),
      ]),
    );
  }
}

/// Petite étiquette d'avancement (« Lu », « Validée »…).
class StatusTag extends StatelessWidget {
  const StatusTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: P.dark ? const Color(0xFF163126) : const Color(0xFFE8F1EA),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text,
            style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: P.dark ? const Color(0xFF8FD0AE) : const Color(0xFF2E6B45))),
      );
}

/// Forme des cartes : coins arrondis et liseré doré fin.
ShapeBorder premiumCardShape([double radius = 16]) => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: P.goldLine, width: 0.8),
    );
