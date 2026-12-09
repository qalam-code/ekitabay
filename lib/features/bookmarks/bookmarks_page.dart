import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../injection_container.dart';
import '../mushaf/data/juz.dart';
import '../mushaf/data/mushaf_repository.dart';
import '../mushaf/presentation/pages/mushaf_reader_page.dart';
import 'bookmarks_provider.dart';
import '../../core/theme/palette.dart';

/// Page des marque-pages (depuis les paramètres).
class BookmarksPage extends StatelessWidget {
  const BookmarksPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(flexibleSpace: const StarPattern(), title: const Text('Marque-pages', style: TextStyle(fontFamily: 'Montserrat'))),
        body: const BookmarksList(),
      );
}

/// Liste des marque-pages : toucher pour ouvrir la page, glisser pour supprimer.
/// Utilisée aussi dans l'onglet « Marque-pages » de l'accueil.
class BookmarksList extends StatelessWidget {
  const BookmarksList({super.key, this.shrinkWrap = false});

  final bool shrinkWrap;

  static const _latin = TextStyle(fontFamily: 'Montserrat');

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookmarksProvider>();
    final repo = sl<MushafRepository>();
    final list = provider.bookmarks;

    return list.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aucun marque-page.\nDans le lecteur, touchez l\'icône marque-page pour marquer la page, ou appuyez longuement sur un verset puis « Signet ».',
                  textAlign: TextAlign.center,
                  style: _latin,
                ),
              ),
            )
          : ListView.separated(
              shrinkWrap: shrinkWrap,
              physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final b = list[i];
                final surah = repo.surahForPage(b.page);
                final verse = b.serial == null ? null : repo.refOf(b.serial!);
                return Dismissible(
                  key: ValueKey('${b.page}-${b.serial}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: Colors.red.shade400,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
                  onDismissed: (_) => context.read<BookmarksProvider>().remove(b),
                  child: ListTile(
                    leading: Icon(verse == null ? Icons.bookmark : Icons.format_quote_rounded,
                        color: const Color(0xFF006437)),
                    title: Text(
                        verse == null
                            ? 'Page ${b.page} · ${surah.englishName}'
                            : '${verse.surah.englishName} · verset ${verse.ayah}',
                        style: _latin.copyWith(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${verse == null ? '' : 'Page ${b.page} · '}Juzʾ ${juzOfPage(b.page)} · posé le ${_date(b.createdAt)}',
                        style: _latin.copyWith(fontSize: 12)),
                    trailing: Text((verse?.surah ?? surah).name,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 17)),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              MushafReaderPage(initialPage: b.page, focusSerial: b.serial)),
                    ),
                  ),
                );
              },
            );
  }
}
