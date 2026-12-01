import 'package:flutter/material.dart';

import '../../data/models/mushaf_models.dart';

/// Dessine les surlignages par-dessus l'image de page, sans aucun trait :
///   - surlignages de l'utilisateur : sa couleur ;
///   - verset en cours de récitation : fond doré ;
///   - verset sélectionné (palette ouverte) : fond vert pâle.
/// Les morceaux d'un même verset (un par ligne) sont réunis en une seule forme,
/// pour un surlignage uniforme, sans encoches ni zones plus foncées.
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

  static const _playingColor = Color(0xFFE8C46A);
  static const _selectedColor = Color(0xFFB9DFC6);

  Path _shape(PageAyah ayah) {
    var path = Path();
    for (final b in ayah.boxes) {
      // léger débord pour couvrir les arrondis au pixel entre deux lignes
      path = Path.combine(PathOperation.union, path, Path()..addRect(b.toRect(scale).inflate(0.75)));
    }
    return path;
  }

  void _fill(Canvas canvas, Path shape, Color color, double alpha) {
    canvas.drawPath(
      shape,
      Paint()
        ..color = color.withValues(alpha: alpha)
        // Multiply : le noir du texte reste noir, seul le fond prend la couleur.
        ..blendMode = BlendMode.multiply
        ..isAntiAlias = false,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final ayah in layout.ayahs) {
      final argb = highlights[ayah.serial];
      final isPlaying = ayah.serial == playing;
      final isSelected = ayah.serial == selected;
      if (argb == null && !isPlaying && !isSelected) continue;

      final shape = _shape(ayah);
      if (isSelected) {
        _fill(canvas, shape, _selectedColor, 0.9);
      } else if (isPlaying) {
        _fill(canvas, shape, _playingColor, 0.7);
      } else {
        _fill(canvas, shape, Color(argb!), 0.75);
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
