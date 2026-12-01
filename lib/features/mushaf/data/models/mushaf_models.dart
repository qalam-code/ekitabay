import 'dart:ui';

/// Rectangle d'une portion de verset, en pixels de l'image source (1304 × 1816).
class AyahBox {
  const AyahBox(this.x, this.y, this.w, this.h, this.line);

  final int x, y, w, h, line;

  factory AyahBox.fromJson(Map<String, dynamic> j) =>
      AyahBox(j['x'] as int, j['y'] as int, j['w'] as int, j['h'] as int,
          j['line'] as int);

  Rect toRect(double scale) =>
      Rect.fromLTWH(x * scale, y * scale, w * scale, h * scale);

  bool contains(Offset p) =>
      p.dx >= x && p.dx <= x + w && p.dy >= y && p.dy <= y + h;
}

/// Un verset sur une page donnée (il peut avoir plusieurs boîtes, une par ligne).
class PageAyah {
  const PageAyah(this.serial, this.boxes);

  /// Numéro de verset en série, de 1 à 6236.
  final int serial;
  final List<AyahBox> boxes;
}

class MushafPageLayout {
  const MushafPageLayout(this.page, this.ayahs);

  final int page;
  final List<PageAyah> ayahs;

  /// Verset touché ; [imagePoint] est exprimé en pixels de l'image source.
  int? hitTest(Offset imagePoint) {
    for (final a in ayahs) {
      for (final b in a.boxes) {
        if (b.contains(imagePoint)) return a.serial;
      }
    }
    return null;
  }
}

class MushafSurah {
  const MushafSurah({
    required this.number,
    required this.name,
    required this.englishName,
    required this.translation,
    required this.revelationType,
    required this.ayahCount,
    required this.firstSerial,
    required this.startPage,
  });

  final int number;
  final String name;
  final String englishName;
  final String translation;
  final String revelationType;

  /// Nombre de versets de la sourate (numérotation Hafs).
  final int ayahCount;
  final int firstSerial;
  final int startPage;

  int get lastSerial => firstSerial + ayahCount - 1;

  factory MushafSurah.fromJson(Map<String, dynamic> j) => MushafSurah(
        number: j['number'] as int,
        name: j['name'] as String,
        englishName: j['englishName'] as String,
        translation: j['translation'] as String,
        revelationType: j['revelationType'] as String,
        ayahCount: j['ayahCount'] as int,
        firstSerial: j['firstSerial'] as int,
        startPage: j['startPage'] as int,
      );
}

/// Référence lisible d'un verset : sourate + numéro dans la sourate.
class AyahRef {
  const AyahRef(this.surah, this.ayah, this.serial);

  final MushafSurah surah;
  final int ayah;
  final int serial;
}
