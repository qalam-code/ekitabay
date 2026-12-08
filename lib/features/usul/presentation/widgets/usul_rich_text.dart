import 'package:flutter/material.dart';
import '../../../../core/theme/fonts.dart';

/// Couleurs de mise en évidence des textes du module Usul.
const usulVerseColor = Color(0xFF1B6B3A); // vert du Mushaf
const usulHadithColor = Color(0xFF8A4B12); // brun
const usulRefColor = Color(0xFF7B8190);

/// Un morceau de texte dans un paragraphe : ordinaire, court verset, ou hadith.
class _Span {
  _Span(this.text, [this.kind = _SpanKind.plain]);
  final String text;
  final _SpanKind kind;
}

enum _SpanKind { plain, verse, hadith }

sealed class _Block {}

/// Texte courant (avec les hadiths en brun et les versets courts en vert).
class _TextBlock extends _Block {
  _TextBlock(this.spans);
  final List<_Span> spans;
}

/// Verset sorti du paragraphe, avec sa référence.
class _VerseBlock extends _Block {
  _VerseBlock(this.text, this.reference);
  String text;
  final String reference;
}

/// 1 : verset (﴿ ﴾ ou { }) ; 2 : citation entre guillemets ; 3 : passage entre
/// crochets (certaines traductions y mettent le sens des versets). Les
/// renvois de notes « [12] » et les références « [Sourate …] » n'en sont pas.
final _marks = RegExp(
    r'(﴿[^﴾]*﴾|\{[^}]*\})|(«[^»]*»|“[^”]*”|"[^"]*")|(\[(?!\s*(?:Sourate|S\.|\d))[^\]]{12,}\])');

/// Référence qui suit un verset : « [Sourate 51 - … : 56] » ou
/// « Sourate Al-Moujâdalah (La Discussion) : 58/22 ».
final _reference = RegExp(
  r'^([\s.,;:]*)'
  r'(\[(?:Sourate|S\.)[^\]]*\]|\((?:[Ss]ourate|S\.)[^()]{1,90}\)|Sourate\s[^:{}«»\[\]]{1,70}?:\s*\d+(?:\s*/\s*\d+)?(?:\s*[-–]\s*\d+)?)'
  r'(\s*[.,;]?)',
);
final _punctuation = RegExp(r'^[\s.,;:،؛]*');
final _onlyPunctuation = RegExp(r'^[\s.,;:،؛]*$');

/// Un verset plus long que quelques mots est présenté à part.
const _minVerseLetters = 20;

/// Une citation est un hadith ou une parole rapportée si elle est assez longue.
/// Un bout de récit entre guillemets droits (« " Je répondis : " ») n'en est pas un.
bool _isHadith(String quote, bool arabic) {
  final inner = quote.substring(1, quote.length - 1).trim();
  if (quote.startsWith('"') && inner.endsWith(':')) return false;
  return inner.length > (arabic ? 20 : 45);
}

/// Découpe un paragraphe en blocs. Tous les caractères du texte sont gardés,
/// dans l'ordre : seule la présentation change.
List<_Block> _blocks(String p, bool arabic) {
  final out = <_Block>[];
  var spans = <_Span>[];
  var last = 0;

  void flush() {
    final text = spans.map((s) => s.text).join();
    if (text.trim().isEmpty) {
      spans = [];
      return;
    }
    // Ponctuation seule entre deux versets : elle rejoint le verset précédent.
    if (_onlyPunctuation.hasMatch(text) && out.isNotEmpty && out.last is _VerseBlock) {
      (out.last as _VerseBlock).text += text.trimRight();
    } else {
      out.add(_TextBlock(spans));
    }
    spans = [];
  }

  for (final m in _marks.allMatches(p)) {
    if (m.start < last) continue;
    if (m.start > last) spans.add(_Span(p.substring(last, m.start)));
    final t = m.group(0)!;
    if (m.group(1) != null) {
      final letters = t.replaceAll(RegExp(r'[\s{}()﴿﴾]'), '').length;
      if (letters >= _minVerseLetters) {
        flush();
        final rest = p.substring(m.end);
        final ref = _reference.firstMatch(rest);
        if (ref != null) {
          out.add(_VerseBlock('$t${ref.group(1)!.trimRight()}', '${ref.group(2)}${ref.group(3)}'.trim()));
          last = m.end + ref.end;
        } else {
          final punct = _punctuation.firstMatch(rest)!.group(0)!;
          out.add(_VerseBlock('$t${punct.trimRight()}', ''));
          last = m.end + punct.length;
        }
        continue;
      }
      spans.add(_Span(t, _SpanKind.verse));
    } else {
      // Citation ou passage entre crochets suivi d'une référence coranique
      // (« … » (Sourate 2 La vache - verset 183)) : c'est le sens d'un verset.
      final rest = p.substring(m.end);
      final ref = _reference.firstMatch(rest);
      if (ref != null) {
        flush();
        out.add(_VerseBlock('$t${ref.group(1)!.trimRight()}', '${ref.group(2)}${ref.group(3)}'.trim()));
        last = m.end + ref.end;
        continue;
      }
      if (m.group(3) != null) {
        spans.add(_Span(t)); // crochets sans référence : texte ordinaire
      } else {
        spans.add(_Span(t, _isHadith(t, arabic) ? _SpanKind.hadith : _SpanKind.plain));
      }
    }
    last = m.end;
  }
  if (last < p.length) spans.add(_Span(p.substring(last)));
  flush();
  return out;
}

/// Paragraphe d'un livre : les versets sont sortis du texte et encadrés avec
/// leur référence ; les hadiths et paroles citées sont en brun dans le texte.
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
    final dir = arabic ? TextDirection.rtl : TextDirection.ltr;
    final size = style.fontSize ?? 16;
    final blocks = _blocks(text, arabic);

    TextStyle spanStyle(_SpanKind k) => switch (k) {
          _SpanKind.plain => style,
          // Versets : police du Mushaf, en arabe.
          _SpanKind.verse => style.copyWith(color: usulVerseColor, fontFamily: arabic ? kFontQuran : null),
          _SpanKind.hadith => style.copyWith(color: usulHadithColor),
        };

    final children = <Widget>[];
    for (final b in blocks) {
      if (children.isNotEmpty) children.add(const SizedBox(height: 10));
      switch (b) {
        case _TextBlock(:final spans):
          children.add(Text.rich(
            TextSpan(children: [
              for (final s in spans) TextSpan(text: s.text, style: spanStyle(s.kind)),
            ]),
            textDirection: dir,
            textAlign: textAlign,
          ));
        case _VerseBlock(:final text, :final reference):
          children.add(Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: usulVerseColor.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: BorderDirectional(
                start: BorderSide(color: usulVerseColor.withValues(alpha: 0.65), width: 3),
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                text.trim(),
                textDirection: dir,
                textAlign: arabic ? TextAlign.center : TextAlign.start,
                style: arabic
                    ? style.copyWith(color: usulVerseColor, fontSize: size * 1.05, fontFamily: kFontQuran)
                    : style.copyWith(color: usulVerseColor, fontStyle: FontStyle.italic),
              ),
              if (reference.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  reference,
                  textDirection: dir,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                      fontFamily: 'Roboto', fontSize: 12, color: usulRefColor, height: 1.3),
                ),
              ],
            ]),
          ));
      }
    }
    return Directionality(
      textDirection: dir,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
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
        item(usulHadithColor, 'Hadith, parole rapportée'),
      ],
    );
  }
}
