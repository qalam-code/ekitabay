import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../injection_container.dart';
import '../mushaf/data/juz.dart';
import '../mushaf/data/mushaf_repository.dart';
import '../mushaf/presentation/pages/mushaf_reader_page.dart';
import 'bookmarks_provider.dart';
import '../../core/theme/palette.dart';
import '../../core/widgets/premium_widgets.dart';

const _quran = Color(0xFF006437);

/// Page des marque-pages (depuis les paramètres).
class BookmarksPage extends StatelessWidget {
  const BookmarksPage({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.watch<BookmarksProvider>().bookmarks.length;
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Marque-pages'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          PremiumHero(
            color: _quran,
            medal: '$count',
            kicker: 'Mes repères',
            title: count == 0
                ? 'Aucun marque-page'
                : '$count ${count > 1 ? 'marque-pages' : 'marque-page'}, du plus récent au plus ancien',
            overlap: 0,
          ),
          const SizedBox(height: 14),
          const BookmarksList(shrinkWrap: true),
        ],
      ),
    );
  }
}

/// Liste des marque-pages : toucher pour ouvrir la page, glisser pour supprimer.
/// Utilisée aussi dans l'onglet « Marque-pages » de l'accueil.
class BookmarksList extends StatelessWidget {
  const BookmarksList({super.key, this.shrinkWrap = false});

  final bool shrinkWrap;

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookmarksProvider>();
    final repo = sl<MushafRepository>();
    final list = provider.bookmarks;

    if (list.isEmpty) {
      return const PremiumEmpty(
        icon: Icons.bookmark_border_rounded,
        title: 'Aucun marque-page',
        text: 'Dans le lecteur, touchez l\'icône marque-page pour marquer la page, '
            'ou appuyez longuement sur un verset puis « Signet ».',
      );
    }
    return ListView.builder(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: shrinkWrap ? EdgeInsets.zero : const EdgeInsets.only(top: 12, bottom: 24),
      itemCount: list.length,
      itemBuilder: (context, i) {
        final b = list[i];
        final surah = repo.surahForPage(b.page);
        final verse = b.serial == null ? null : repo.refOf(b.serial!);
        return Dismissible(
          key: ValueKey('${b.page}-${b.serial}'),
          direction: DismissDirection.endToStart,
          background: Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            decoration: BoxDecoration(color: Colors.red.shade400, borderRadius: BorderRadius.circular(14)),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            child: const Icon(Icons.delete_outline, color: Colors.white),
          ),
          onDismissed: (_) => context.read<BookmarksProvider>().remove(b),
          child: PremiumTile(
            leading: StarMedal(label: '${b.page}', color: _quran, size: 42),
            title: verse == null
                ? '${surah.englishName} · page ${b.page}'
                : '${verse.surah.englishName} · verset ${verse.ayah}',
            subtitleWidget: Row(children: [
              StatusTag(verse == null ? 'Page' : 'Verset'),
              const SizedBox(width: 6),
              Flexible(
                child: Text('Juzʾ ${juzOfPage(b.page)} · ${_date(b.createdAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Roboto', fontSize: 12, color: P.muted)),
              ),
            ]),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text((verse?.surah ?? surah).name,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 18, color: P.tone(_quran))),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: P.gold),
            ]),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => MushafReaderPage(initialPage: b.page, focusSerial: b.serial)),
            ),
          ),
        );
      },
    );
  }
}
