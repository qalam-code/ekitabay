// Généré par tool/makharij_gen.py : tracés du schéma (coordonnées 320 × 250).
import 'dart:ui';

class MakhrajShapes {
  MakhrajShapes._();

  static Path nose() {
    final p = Path()
      ..moveTo(236.0, 8.0)
      ..cubicTo(244.0, 24.0, 256.0, 44.0, 276.0, 66.0)
      ..cubicTo(286.0, 76.0, 288.0, 84.0, 278.0, 88.0)
      ..cubicTo(272.0, 91.0, 266.0, 90.0, 262.0, 94.0);
    return p;
  }

  static Path nasal() {
    final p = Path()
      ..moveTo(262.0, 86.0)
      ..cubicTo(240.0, 78.0, 196.0, 62.0, 150.0, 60.0)
      ..cubicTo(128.0, 60.0, 114.0, 68.0, 108.0, 82.0);
    return p;
  }

  static Path palate() {
    final p = Path()
      ..moveTo(242.0, 100.0)
      ..cubicTo(240.0, 94.0, 234.0, 91.0, 224.0, 90.0)
      ..cubicTo(206.0, 87.0, 186.0, 85.0, 168.0, 86.0);
    return p;
  }

  static Path velum() {
    final p = Path()
      ..moveTo(168.0, 86.0)
      ..cubicTo(150.0, 88.0, 136.0, 96.0, 130.0, 108.0)
      ..cubicTo(128.0, 114.0, 124.0, 116.0, 122.0, 112.0)
      ..cubicTo(122.0, 104.0, 132.0, 90.0, 150.0, 82.0);
    return p;
  }

  static Path pharynx() {
    final p = Path()
      ..moveTo(108.0, 82.0)
      ..cubicTo(104.0, 120.0, 104.0, 170.0, 106.0, 238.0);
    return p;
  }

  static Path glottis() {
    final p = Path()
      ..moveTo(106.0, 214.0)
      ..lineTo(126.0, 210.0);
    return p;
  }

  static Path larynx() {
    final p = Path()
      ..moveTo(136.0, 204.0)
      ..cubicTo(132.0, 214.0, 130.0, 226.0, 132.0, 238.0);
    return p;
  }

  static Path upperTooth() {
    final p = Path()
      ..moveTo(242.0, 100.0)
      ..lineTo(254.0, 101.0)
      ..lineTo(258.0, 125.0)
      ..lineTo(249.0, 125.0)
      ..close();
    return p;
  }

  static Path lowerTooth() {
    final p = Path()
      ..moveTo(248.0, 154.0)
      ..lineTo(258.0, 153.0)
      ..lineTo(259.0, 132.0)
      ..lineTo(250.0, 132.0)
      ..close();
    return p;
  }

  static Path chin() {
    final p = Path()
      ..moveTo(258.0, 158.0)
      ..cubicTo(262.0, 174.0, 258.0, 196.0, 240.0, 206.0)
      ..cubicTo(210.0, 214.0, 180.0, 212.0, 160.0, 204.0);
    return p;
  }

  static Path jawf() {
    final p = Path()
      ..moveTo(124.0, 114.0)
      ..cubicTo(150.0, 104.0, 200.0, 100.0, 240.0, 112.0)
      ..lineTo(248.0, 124.0)
      ..cubicTo(200.0, 122.0, 160.0, 128.0, 130.0, 158.0)
      ..lineTo(120.0, 236.0)
      ..lineTo(110.0, 236.0)
      ..lineTo(110.0, 100.0)
      ..close();
    return p;
  }

  static Path nasalFlow() {
    final p = Path()
      ..moveTo(132.0, 100.0)
      ..cubicTo(150.0, 74.0, 210.0, 66.0, 258.0, 80.0)
      ..lineTo(272.0, 84.0);
    return p;
  }

  static (Path, Path) _lipsRest() {
    final u = Path()
      ..moveTo(262.0, 94.0)
      ..cubicTo(278.0, 96.0, 287.0, 104.0, 287.0, 113.0)
      ..cubicTo(287.0, 120.0, 283.0, 123.0, 268.0, 123.0)
      ..lineTo(261.0, 114.0)
      ..close();
    final l = Path()
      ..moveTo(266.0, 134.0)
      ..cubicTo(281.0, 133.0, 287.0, 137.0, 286.0, 143.0)
      ..cubicTo(285.0, 151.0, 274.0, 156.0, 258.0, 158.0)
      ..lineTo(262.0, 142.0)
      ..close();
    return (u, l);
  }

  static (Path, Path) _lipsClosed() {
    final u = Path()
      ..moveTo(262.0, 94.0)
      ..cubicTo(278.0, 96.0, 288.0, 104.0, 288.0, 114.0)
      ..cubicTo(288.0, 121.0, 284.0, 126.0, 262.0, 126.0)
      ..lineTo(260.0, 110.0)
      ..close();
    final l = Path()
      ..moveTo(262.0, 126.0)
      ..cubicTo(284.0, 126.0, 289.0, 131.0, 288.0, 139.0)
      ..cubicTo(287.0, 149.0, 276.0, 156.0, 258.0, 158.0)
      ..lineTo(260.0, 140.0)
      ..close();
    return (u, l);
  }

  static (Path, Path) _lipsRound() {
    final u = Path()
      ..moveTo(262.0, 94.0)
      ..cubicTo(282.0, 96.0, 294.0, 106.0, 294.0, 116.0)
      ..cubicTo(294.0, 122.0, 290.0, 123.0, 282.0, 122.0)
      ..lineTo(262.0, 116.0)
      ..close();
    final l = Path()
      ..moveTo(282.0, 130.0)
      ..cubicTo(290.0, 129.0, 294.0, 133.0, 293.0, 140.0)
      ..cubicTo(291.0, 150.0, 278.0, 156.0, 258.0, 158.0)
      ..lineTo(262.0, 140.0)
      ..close();
    return (u, l);
  }

  static (Path, Path) _lipsF() {
    final u = Path()
      ..moveTo(262.0, 94.0)
      ..cubicTo(278.0, 96.0, 287.0, 104.0, 287.0, 112.0)
      ..cubicTo(287.0, 118.0, 283.0, 121.0, 270.0, 121.0)
      ..lineTo(261.0, 114.0)
      ..close();
    final l = Path()
      ..moveTo(258.0, 126.0)
      ..cubicTo(270.0, 123.0, 280.0, 129.0, 281.0, 138.0)
      ..cubicTo(280.0, 149.0, 272.0, 156.0, 258.0, 158.0)
      ..lineTo(262.0, 140.0)
      ..close();
    return (u, l);
  }

  /// Lèvres supérieure et inférieure : rest, closed, round ou f.
  static (Path, Path) lips(String state) => switch (state) {
        'closed' => _lipsClosed(),
        'round' => _lipsRound(),
        'f' => _lipsF(),
        _ => _lipsRest(),
      };
}
