import 'package:flutter/material.dart';

import '../../data/models/mushaf_models.dart';

/// Dessine les surlignages (et le verset sélectionné) par-dessus l'image de page.
class HighlightPainter extends CustomPainter {
  HighlightPainter({
    required this.layout,
    required this.highlights,
    required this.scale,
    this.selected,
    this.playing,
  });

  final MushafPageLayout layout;
  final Map<int, int> highlights;
  final double scale;
  final int? selected;

  /// Verset en cours de récitation.
  final int? playing;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(6 * scale);
    for (final ayah in layout.ayahs) {
      final argb = highlights[ayah.serial];
      if (argb != null) {
        // Multiply : le noir du texte reste noir, le fond prend la couleur.
        final paint = Paint()
          ..color = Color(argb).withValues(alpha: 0.75)
          ..blendMode = BlendMode.multiply;
        for (final b in ayah.boxes) {
          canvas.drawRRect(RRect.fromRectAndRadius(b.toRect(scale), radius), paint);
        }
      }
      if (ayah.serial == playing) {
        final paint = Paint()
          ..color = const Color(0xFFB8965B).withValues(alpha: 0.40)
          ..blendMode = BlendMode.multiply;
        final underline = Paint()
          ..color = const Color(0xFF8A6A30)
          ..strokeWidth = 3;
        for (final b in ayah.boxes) {
          final r = b.toRect(scale);
          canvas.drawRRect(RRect.fromRectAndRadius(r, radius), paint);
          canvas.drawLine(r.bottomLeft, r.bottomRight, underline);
        }
      }
      if (ayah.serial == selected) {
        final fill = Paint()
          ..color = const Color(0xFF006437).withValues(alpha: 0.10);
        final stroke = Paint()
          ..color = const Color(0xFF006437)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        for (final b in ayah.boxes) {
          final r = RRect.fromRectAndRadius(b.toRect(scale), radius);
          canvas.drawRRect(r, fill);
          canvas.drawRRect(r, stroke);
        }
      }
    }
  }

  @override
  bool shouldRepaint(HighlightPainter old) =>
      old.layout != layout ||
      old.highlights != highlights ||
      old.scale != scale ||
      old.selected != selected ||
      old.playing != playing;
}
