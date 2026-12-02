import 'package:flutter/material.dart';

/// Couleurs de mise en évidence des textes du module Usul.
const usulVerseColor = Color(0xFF1B6B3A); // vert du Mushaf
const usulHadithColor = Color(0xFF8A4B12); // brun
const usulRefColor = Color(0xFF7B8190);

enum _Kind { plain, verse, hadith, term, reference, formula }

class _Segment {
  const _Segment(this.text, this.kind);
  final String text;
  final _Kind kind;
}

/// Découpe un paragraphe en segments : versets (﴿ ﴾ ou { }), citations
/// (« », " ", “ ”), références (« [Sourate … : 56] », « Sourate … : 58/22 »)
/// et formules de respect. Le texte n'est jamais modifié : seule son
/// apparence change.
List<_Segment> _segments(String p, {required bool arabic}) {
  final pattern = RegExp(
    // 1. versets
    r'(﴿[^﴾]*﴾|\{[^}]*\})'
    // 2. références
    r'|(\[(?:Sourate|S\.|Al-Boukh|Mouslim|Muslim|Rapporté|Sahih)[^\]]*\]'
    r'|Sourate\s[^:{}«»\[\]]{1,70}?:\s*\d+(?:\s*/\s*\d+)?(?:\s*[-–]\s*\d+)?\.?'
    r'|\((?:Rapporté|rapporté|Al-Boukh|Mouslim|Muslim|Aboû|Abû|At-Tirm|An-Nasâ|Ibn Mâjah|Aḥmad)[^)]*\))'
    // 3. formules de respect
    r"|(\((?:sur lui la paix|paix et salut|que la paix|qu[’']Allah|Exalté|Elevé|Élevé|Gloire)[^)]*\)"
    r'|صلى الله عليه وسلم|عليه السلام|رضي الله عنهما|رضي الله عنهم|رضي الله عنها|رضي الله عنه'
    r'|رحمه الله تعالى|رحمه الله|عز وجل|سبحانه وتعالى|ﷺ)'
    // 4. citations
    r'|(«[^»]*»|"[^"]*"|“[^”]*”)',
  );
  final out = <_Segment>[];
  var last = 0;
  for (final m in pattern.allMatches(p)) {
    if (m.start > last) out.add(_Segment(p.substring(last, m.start), _Kind.plain));
    final t = m.group(0)!;
    final kind = m.group(1) != null
        ? _Kind.verse
        : m.group(2) != null
            ? _Kind.reference
            : m.group(3) != null
                ? _Kind.formula
                : _quoteKind(t, arabic);
    out.add(_Segment(t, kind));
    last = m.end;
  }
  if (last < p.length) out.add(_Segment(p.substring(last), _Kind.plain));
  return out;
}

/// Citation : hadith ou parole rapportée si elle est assez longue ; un terme
/// court entre « » est mis en gras ; un bout de récit entre guillemets droits
/// (« " Je répondis : " », fin d'une citation et début de la suivante) reste
/// du texte ordinaire.
_Kind _quoteKind(String t, bool arabic) {
  final inner = t.substring(1, t.length - 1).trim();
  final straight = t.startsWith('"');
  if (straight && (inner.endsWith(':') || inner.endsWith('：'))) return _Kind.plain;
  if (inner.length > (arabic ? 20 : 45)) return _Kind.hadith;
  return straight ? _Kind.plain : _Kind.term;
}

/// Paragraphe mis en forme : versets en vert, hadiths en brun, références et
/// formules plus discrètes. Un paragraphe fait surtout d'un verset (ou d'un
/// hadith) est présenté dans un encadré.
class UsulRichParagraph extends StatelessWidget {
  const UsulRichParagraph({
    super.key,
    required this.text,
    required this.arabic,
    required this.style,
    required this.textAlign,
  });

  final String text;
  final bool arabic;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final segments = _segments(text, arabic: arabic);
    final size = style.fontSize ?? 16;

    TextStyle styleOf(_Kind kind) => switch (kind) {
          _Kind.plain => style,
          _Kind.verse => arabic
              ? style.copyWith(
                  fontFamily: 'UthmanicHafs', fontSize: size * 1.08, color: usulVerseColor)
              : style.copyWith(
                  color: usulVerseColor, fontStyle: FontStyle.italic, fontWeight: FontWeight.w500),
          _Kind.hadith => style.copyWith(
              color: usulHadithColor, fontStyle: arabic ? null : FontStyle.italic),
          _Kind.term => style.copyWith(fontWeight: FontWeight.w600),
          _Kind.reference => style.copyWith(
              fontSize: size * 0.8, color: usulRefColor, fontStyle: FontStyle.normal),
          _Kind.formula => style.copyWith(
              color: arabic ? usulRefColor : usulRefColor, fontSize: arabic ? null : size * 0.9),
        };

    // Part du paragraphe occupée par les versets / les hadiths.
    final letters = text.replaceAll(RegExp(r'\s'), '').length.clamp(1, 1 << 30);
    double share(_Kind k) =>
        segments
            .where((s) => s.kind == k)
            .fold<int>(0, (a, s) => a + s.text.replaceAll(RegExp(r'\s'), '').length) /
        letters;

    final rich = Text.rich(
      TextSpan(children: [
        for (final s in segments) TextSpan(text: s.text, style: styleOf(s.kind)),
      ]),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: textAlign,
    );

    final Color? block = share(_Kind.verse) >= 0.55
        ? usulVerseColor
        : share(_Kind.hadith) >= 0.55
            ? usulHadithColor
            : null;
    if (block == null) return rich;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: block.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: BorderDirectional(
          start: BorderSide(color: block.withValues(alpha: 0.7), width: 3),
        ),
      ),
      child: Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: rich,
      ),
    );
  }
}

/// Petite légende des couleurs, sous le titre du chapitre.
class UsulLegend extends StatelessWidget {
  const UsulLegend({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(fontFamily: 'Roboto', fontSize: 11.5, color: usulRefColor)),
        ]);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      children: [
        item(usulVerseColor, 'Coran'),
        item(usulHadithColor, 'Hadith, parole citée'),
        item(usulRefColor, 'Référence'),
      ],
    );
  }
}
