import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/hadith_repository.dart';
import '../hadith_provider.dart';
import 'hadith_book_page.dart';
import '../../../../core/theme/palette.dart';

Color get _blue => P.tone(const Color(0xFF1F4E79));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Module Hadith : choix du recueil. Les six livres sont classés selon
/// l'ordre d'authenticité retenu par la majorité des savants du hadith.
class HadithLibraryPage extends StatelessWidget {
  const HadithLibraryPage({super.key});

  Future<void> _open(BuildContext context, HadithCollection c) async {
    final p = context.read<HadithProvider>();
    if (!await p.repository.isDownloaded(c, p.language)) {
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Télécharger ${c.title} ?', style: _latin),
          content: Text(
            '${c.size}, en arabe et en ${c.hasFrench && p.language == 'fr' ? 'français' : 'anglais'}. '
            'Le recueil est téléchargé une seule fois puis disponible hors ligne. '
            'Un Wi-Fi est conseillé pour les grands recueils.',
            style: _latin,
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler', style: _latin)),
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _blue),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Télécharger', style: _latin)),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!context.mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => HadithBookPage(collection: c)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<HadithProvider>();
    final last = p.lastCollection;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.bar,
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/hadith.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Hadith', style: _latin),
        ]),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Langue de la traduction',
            icon: const Icon(Icons.translate_rounded),
            initialValue: p.language,
            onSelected: p.setLanguage,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'fr', child: Text('Traduction française', style: _latin)),
              PopupMenuItem(value: 'en', child: Text('Traduction anglaise', style: _latin)),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (last != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: Material(
                color: _blue,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _open(context, last),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      const Icon(Icons.menu_book_rounded, color: Color(0xFFF3E3B5)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('CONTINUER',
                                style: _latin.copyWith(
                                    fontSize: 11,
                                    letterSpacing: 1,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white70)),
                            Text(last.title,
                                style: _latin.copyWith(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white),
                    ]),
                  ),
                ),
              ),
            ),
          _header('Pour commencer', 'Recueils courts, idéals pour mémoriser'),
          for (final c in HadithRepository.starters)
            _BookTile(
              rank: '•',
              collection: c,
              onTap: c.maintenance
                  ? () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Ce recueil arrive bientôt, avec une traduction française revue.',
                          style: _latin)))
                  : () => _open(context, c),
            ),
          _header('Les six livres (al-Kutub as-Sitta)',
              'Par ordre d\'authenticité selon la majorité des savants du hadith'),
          for (var i = 0; i < HadithRepository.sixBooks.length; i++)
            _BookTile(
              rank: '${i + 1}',
              collection: HadithRepository.sixBooks[i],
              onTap: () => _open(context, HadithRepository.sixBooks[i]),
            ),
          _header('Autres recueils', null),
          for (final c in HadithRepository.others)
            _BookTile(rank: '•', collection: c, onTap: () => _open(context, c)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'Après les deux Sahih, l\'ordre des quatre Sunan varie selon les savants ; '
              'on retient ici an-Nasa\'i, Abu Dawud, at-Tirmidhi puis Ibn Majah. '
              'Les Sunan contiennent aussi des hadiths hasan et da\'if : le jugement '
              '(grade) est affiché sous chaque hadith quand la source le donne.\n'
              'Source : hadith-api (github.com/fawazahmed0/hadith-api).',
              style: _latin.copyWith(fontSize: 12, color: _muted, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(String t, String? sub) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.toUpperCase(),
                style: _latin.copyWith(
                    fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: _muted)),
            if (sub != null)
              Text(sub, style: _latin.copyWith(fontSize: 12, color: _muted)),
          ],
        ),
      );
}

class _BookTile extends StatelessWidget {
  const _BookTile({required this.rank, required this.collection, required this.onTap});
  final String rank;
  final HadithCollection collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<HadithProvider>();
    final c = collection;
    final memorized = p.memorizedIn(c);
    return Opacity(
      opacity: c.maintenance ? 0.6 : 1,
      child: InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: P.line)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFE6EEF6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(rank,
                  style: _latin.copyWith(fontWeight: FontWeight.w800, color: _blue)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(c.title,
                          style: _latin.copyWith(
                              fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
                    ),
                    Text(c.arabicTitle,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(fontSize: 16, color: _blue)),
                  ]),
                  const SizedBox(height: 2),
                  Text('${c.author} · ${c.size}',
                      style: _latin.copyWith(fontSize: 12, color: _muted)),
                  const SizedBox(height: 3),
                  Text(c.note, style: _latin.copyWith(fontSize: 12, color: _ink, height: 1.3)),
                  if (c.maintenance)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEDEBE6),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('En maintenance',
                          style: _latin.copyWith(
                              fontSize: 11.5, fontWeight: FontWeight.w600, color: _muted)),
                    ),
                  if (memorized > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('$memorized mémorisé${memorized > 1 ? 's' : ''}',
                          style: _latin.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2E8A5C))),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
