import 'dart:ui';

import '../../../injection_container.dart';
import 'arabic_content_repository.dart';

/// Point de sortie (makhraj) d'une lettre et pose du schéma : points du dos
/// de la langue, lèvres, point d'articulation. Données de makharij.json
/// (content/arabic), téléchargé à la première ouverture d'une fiche de lettre.
class Makhraj {
  const Makhraj({
    required this.tongue,
    required this.lips,
    required this.makhraj,
    required this.makhrajAr,
    required this.explain,
    this.mark,
    this.zone,
    this.itbaq = false,
    this.nasal = false,
  });

  final List<Offset> tongue;
  final String lips; // rest, closed, round, f
  final String makhraj;
  final String makhrajAr;
  final String explain;
  final Offset? mark;
  final String? zone; // jawf, throat_deep, throat_mid, throat_top
  final bool itbaq; // langue relevée vers le palais (lettres emphatiques)
  final bool nasal; // ghunna : le son passe par le nez

  static Offset _pt(Object? v) {
    final l = v as List;
    return Offset((l[0] as num).toDouble(), (l[1] as num).toDouble());
  }

  factory Makhraj.fromJson(Map<String, dynamic> j) => Makhraj(
        tongue: [for (final p in j['tongue'] as List) _pt(p)],
        lips: j['lips'] as String? ?? 'rest',
        makhraj: j['makhraj'] as String? ?? '',
        makhrajAr: j['makhrajAr'] as String? ?? '',
        explain: j['explain'] as String? ?? '',
        mark: j['mark'] == null ? null : _pt(j['mark']),
        zone: j['zone'] as String?,
        itbaq: j['itbaq'] as bool? ?? false,
        nasal: j['nasal'] as bool? ?? false,
      );
}

class MakharijData {
  const MakharijData({required this.rest, required this.letters, required this.source});
  final List<Offset> rest; // langue au repos, point de départ de l'animation
  final Map<String, Makhraj> letters;
  final String source;
}

MakharijData? _cache;

/// Les makhârij des 28 lettres (téléchargés une fois, puis hors ligne).
Future<MakharijData> loadMakharij() async {
  final cached = _cache;
  if (cached != null) return cached;
  final j = await sl<ArabicContentRepository>().load('makharij.json');
  final data = MakharijData(
    rest: [for (final p in j['rest'] as List) Makhraj._pt(p)],
    letters: {
      for (final e in (j['letters'] as Map<String, dynamic>).entries)
        e.key: Makhraj.fromJson(e.value as Map<String, dynamic>),
    },
    source: j['source'] as String? ?? '',
  );
  return _cache = data;
}
