import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/usul_repository.dart';
import '../usul_provider.dart';
import 'usul_book_page.dart';
import 'usul_reader_page.dart';
import '../../../../core/theme/palette.dart';

Color get usulColor => P.tone(const Color(0xFF3A4A6B));
Color get usulPaper => P.bg;
Color get usulInk => P.ink;
Color get usulMuted => P.muted;
const usulLatin = TextStyle(fontFamily: 'Montserrat');

/// Module Usul : les textes fondamentaux de la croyance, à lire en arabe ou en français.
class UsulHomePage extends StatelessWidget {
  const UsulHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<UsulProvider>();
    final last = p.last;
    final lastText = last == null
        ? null
        : usulTexts.where((t) => t.id == last.id && !t.maintenance).firstOrNull;

    return Scaffold(
      backgroundColor: usulPaper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.bar,
        foregroundColor: P.onBar,
        centerTitle: false,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/usul.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Usul', style: usulLatin),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: P.bar, borderRadius: BorderRadius.circular(20), border: Border.all(color: P.gold, width: 0.8)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الأصول',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontSize: 24, color: Color(0xFFF3E3B5))),
                const SizedBox(height: 4),
                Text('Les textes fondamentaux de la croyance',
                    style: usulLatin.copyWith(
                        fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 6),
                Text(
                  'Courtes épîtres que les étudiants apprennent, dans l\'ordre, avant les '
                  'grands livres. Le texte est téléchargé une fois, puis lisible hors ligne.',
                  style: usulLatin.copyWith(fontSize: 13, height: 1.4, color: Colors.white70),
                ),
              ],
            ),
          ),
          if (last != null && lastText != null) ...[
            const SizedBox(height: 14),
            Material(
              color: P.card,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => UsulReaderPage(
                        text: lastText, lang: last.lang, initialSection: last.section),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Icon(Icons.play_circle_fill_rounded, color: usulColor, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('CONTINUER',
                            style: usulLatin.copyWith(
                                fontSize: 11,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w700,
                                color: usulMuted)),
                        Text(
                            '${lastText.title} · ${last.lang == UsulLang.ar ? 'arabe' : 'français'}'
                            ' · chapitre ${last.section + 1}',
                            style: usulLatin.copyWith(fontWeight: FontWeight.w600, color: usulInk)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text('DANS L\'ORDRE D\'ÉTUDE',
              style: usulLatin.copyWith(
                  fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: usulMuted)),
          const SizedBox(height: 8),
          for (final (i, text) in usulTexts.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TextCard(number: i + 1, text: text),
            ),
          const SizedBox(height: 6),
          Text(
            'Textes arabes : projet OpenITI (CC BY-NC-SA 4.0). Traductions françaises : '
            'IslamHouse.com (diffusion gratuite, texte non modifié).',
            style: usulLatin.copyWith(fontSize: 12, height: 1.4, color: usulMuted),
          ),
        ],
      ),
    );
  }
}

class _TextCard extends StatelessWidget {
  const _TextCard({required this.number, required this.text});

  final int number;
  final UsulText text;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: text.maintenance ? 0.6 : 1,
      child: Material(
      color: P.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: text.maintenance
            ? () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Ce texte revient bientôt, avec sa traduction française.',
                    style: usulLatin)))
            : () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => UsulBookPage(text: text))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: usulColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: Text('$number',
                  style: usulLatin.copyWith(fontWeight: FontWeight.w800, color: usulColor)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Text(text.title,
                        style: usulLatin.copyWith(
                            fontSize: 16, fontWeight: FontWeight.w700, color: usulInk)),
                  ),
                  Text(text.arabicTitle,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontSize: 18, color: usulColor)),
                ]),
                const SizedBox(height: 2),
                Text(text.author, style: usulLatin.copyWith(fontSize: 12.5, color: usulMuted)),
                const SizedBox(height: 6),
                Text(text.note,
                    style: usulLatin.copyWith(fontSize: 13, height: 1.35, color: usulInk)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: [
                  if (text.maintenance)
                    _chip('En maintenance', false, plain: true)
                  else ...[
                    _chip('Arabe', true),
                    _chip('Français', text.has(UsulLang.fr)),
                  ],
                ]),
              ]),
            ),
          ]),
        ),
      ),
    ),
    );
  }

  Widget _chip(String label, bool on, {bool plain = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: on ? usulColor.withValues(alpha: 0.1) : const Color(0xFFEDEBE6),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(on || plain ? label : '$label · bientôt',
            style: usulLatin.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: on ? usulColor : usulMuted)),
      );
}
