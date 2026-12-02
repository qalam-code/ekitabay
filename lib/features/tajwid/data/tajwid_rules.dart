import 'package:flutter/material.dart';

/// Une règle repérée dans le texte coranique annoté (édition « quran-tajweed »
/// d'alquran.cloud). [code] est la lettre utilisée dans le balisage.
class TajwidRule {
  const TajwidRule({
    required this.code,
    required this.name,
    required this.arabic,
    required this.description,
    required this.color,
  });

  final String code;
  final String name;
  final String arabic;
  final String description;
  final Color color;
}

/// Légende des couleurs (codes de la source, noms et explications en français).
const tajwidRules = <String, TajwidRule>{
  'h': TajwidRule(
      code: 'h',
      name: 'Hamzat al-wasl',
      arabic: 'همزة الوصل',
      description: 'Hamza de liaison : prononcée au début de la lecture, muette dans l\'enchaînement.',
      color: Color(0xFF9A9A9A)),
  's': TajwidRule(
      code: 's',
      name: 'Lettre muette',
      arabic: 'حرف لا يُنطق',
      description: 'Lettre écrite mais non prononcée.',
      color: Color(0xFF9A9A9A)),
  'l': TajwidRule(
      code: 'l',
      name: 'Lâm shamsiyya',
      arabic: 'اللام الشمسية',
      description: 'Le lâm de l\'article est assimilé à la lettre « solaire » qui suit (doublée).',
      color: Color(0xFF9A9A9A)),
  'n': TajwidRule(
      code: 'n',
      name: 'Madd naturel',
      arabic: 'المد الطبيعي',
      description: 'Prolongation naturelle de 2 temps.',
      color: Color(0xFF537FFF)),
  'p': TajwidRule(
      code: 'p',
      name: 'Madd permis (munfasil, ʿârid)',
      arabic: 'المد الجائز',
      description: 'Prolongation permise : 2, 4 ou 6 temps selon le cas et la lecture.',
      color: Color(0xFF4050FF)),
  'o': TajwidRule(
      code: 'o',
      name: 'Madd obligatoire (muttasil)',
      arabic: 'المد الواجب المتصل',
      description: 'Lettre de madd suivie d\'une hamza dans le même mot : 4 à 5 temps.',
      color: Color(0xFF2144C1)),
  'm': TajwidRule(
      code: 'm',
      name: 'Madd nécessaire (lâzim)',
      arabic: 'المد اللازم',
      description: 'Lettre de madd suivie d\'un sukûn permanent : 6 temps.',
      color: Color(0xFF000EBC)),
  'q': TajwidRule(
      code: 'q',
      name: 'Qalqala',
      arabic: 'القلقلة',
      description: 'Léger rebond sonore sur ق ط ب ج د lorsqu\'elles sont sâkin.',
      color: Color(0xFFDD0008)),
  'g': TajwidRule(
      code: 'g',
      name: 'Ghunna',
      arabic: 'الغنة',
      description: 'Nasalisation de 2 temps sur le nûn et le mîm doublés (mushaddad).',
      color: Color(0xFFFF7E1E)),
  'f': TajwidRule(
      code: 'f',
      name: 'Ikhfâʾ',
      arabic: 'الإخفاء',
      description: 'Nûn sâkin ou tanwîn « caché » devant 15 lettres, avec ghunna.',
      color: Color(0xFF9400A8)),
  'c': TajwidRule(
      code: 'c',
      name: 'Ikhfâʾ shafawî',
      arabic: 'الإخفاء الشفوي',
      description: 'Mîm sâkin devant ب : mîm caché, avec ghunna.',
      color: Color(0xFFD500B7)),
  'w': TajwidRule(
      code: 'w',
      name: 'Idghâm shafawî',
      arabic: 'الإدغام الشفوي',
      description: 'Mîm sâkin devant un autre mîm : fusion, avec ghunna.',
      color: Color(0xFF58B800)),
  'i': TajwidRule(
      code: 'i',
      name: 'Iqlâb',
      arabic: 'الإقلاب',
      description: 'Nûn sâkin ou tanwîn devant ب : changé en mîm, avec ghunna.',
      color: Color(0xFF26BFFD)),
  'a': TajwidRule(
      code: 'a',
      name: 'Idghâm avec ghunna',
      arabic: 'الإدغام بغنة',
      description: 'Nûn sâkin ou tanwîn fusionné dans ي ن م و, avec ghunna.',
      color: Color(0xFF169777)),
  'u': TajwidRule(
      code: 'u',
      name: 'Idghâm sans ghunna',
      arabic: 'الإدغام بغير غنة',
      description: 'Nûn sâkin ou tanwîn fusionné dans ل ou ر, sans ghunna.',
      color: Color(0xFF169200)),
  'd': TajwidRule(
      code: 'd',
      name: 'Idghâm mutajânisayn',
      arabic: 'إدغام المتجانسين',
      description: 'Fusion de deux lettres de même point d\'articulation (ex. ت dans ط).',
      color: Color(0xFFA1A1A1)),
  'b': TajwidRule(
      code: 'b',
      name: 'Idghâm mutaqâribayn',
      arabic: 'إدغام المتقاربين',
      description: 'Fusion de deux lettres d\'articulations proches (ex. ل dans ر).',
      color: Color(0xFFA1A1A1)),
};

/// Un morceau du texte : du texte simple ([rule] null) ou un passage annoté.
class TajwidSegment {
  const TajwidSegment(this.text, [this.rule]);
  final String text;
  final String? rule;
}

final _tag = RegExp(r'\[([a-z])(?::\d+)?\[([^\]]*)\]');

/// Découpe le texte balisé de la source, ex. « ل[o[َآ] إِلَ[n[ـٰ]هَ ».
/// [stripBasmala] retire la basmala placée devant le 1er verset des sourates.
List<TajwidSegment> parseTajwid(String markup, {bool stripBasmala = false}) {
  final out = <TajwidSegment>[];
  var last = 0;
  for (final m in _tag.allMatches(markup)) {
    if (m.start > last) out.add(TajwidSegment(markup.substring(last, m.start)));
    out.add(TajwidSegment(m.group(2)!, m.group(1)));
    last = m.end;
  }
  if (last < markup.length) out.add(TajwidSegment(markup.substring(last)));
  if (!stripBasmala) return out;

  // Retirer les 4 premiers mots (بسم الله الرحمن الرحيم) en gardant le balisage du reste.
  final plain = out.map((s) => s.text).join();
  if (!plain.trimLeft().startsWith('بِسْمِ')) return out;
  var spaces = 0;
  var cut = 0;
  final trimmed = plain.trimLeft();
  final offset = plain.length - trimmed.length;
  for (var i = 0; i < trimmed.length; i++) {
    if (trimmed[i] == ' ' && (i == 0 || trimmed[i - 1] != ' ')) {
      spaces++;
      if (spaces == 4) {
        cut = offset + i + 1;
        break;
      }
    }
  }
  if (cut == 0) return out;
  final rest = <TajwidSegment>[];
  var pos = 0;
  for (final s in out) {
    final end = pos + s.text.length;
    if (end <= cut) {
      pos = end;
      continue;
    }
    final from = cut > pos ? cut - pos : 0;
    rest.add(TajwidSegment(s.text.substring(from), s.rule));
    pos = end;
  }
  return rest;
}

/// Garde seulement les mots [from] à [to] (1 = premier mot du verset, inclus),
/// avec leur coloration. Un signe de pause isolé (ۚ ۖ ۛ…) reste attaché au mot
/// qui le précède, comme dans le décompte des mots de Quran.com.
List<TajwidSegment> sliceTajwidWords(List<TajwidSegment> segments, int from, int to) {
  final plain = segments.map((s) => s.text).join();
  final letters = RegExp(r'[ء-يٱ-ۓۺ-ۿ]');
  final words = <(int, int)>[];
  for (final m in RegExp(r'\S+').allMatches(plain)) {
    if (letters.hasMatch(m.group(0)!)) {
      words.add((m.start, m.end));
    } else if (words.isNotEmpty) {
      words[words.length - 1] = (words.last.$1, m.end);
    }
  }
  if (from < 1 || to > words.length || from > to) return segments;
  final cutStart = words[from - 1].$1;
  final cutEnd = words[to - 1].$2;

  final out = <TajwidSegment>[];
  var pos = 0;
  for (final s in segments) {
    final start = pos;
    final end = pos + s.text.length;
    pos = end;
    if (end <= cutStart || start >= cutEnd) continue;
    final a = cutStart > start ? cutStart - start : 0;
    final b = cutEnd < end ? cutEnd - start : s.text.length;
    out.add(TajwidSegment(s.text.substring(a, b), s.rule));
  }
  return out;
}
