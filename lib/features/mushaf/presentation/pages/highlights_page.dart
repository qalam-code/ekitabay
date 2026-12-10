import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../data/juz.dart';
import '../../data/mushaf_repository.dart';
import '../providers/highlights_provider.dart';
import 'mushaf_reader_page.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

const _quran = Color(0xFF006437);

/// Versets surlignés, dans l'ordre du Mushaf, avec un filtre par couleur.
class HighlightsPage extends StatefulWidget {
  const HighlightsPage({super.key});

  @override
  State<HighlightsPage> createState() => _HighlightsPageState();
}

class _HighlightsPageState extends State<HighlightsPage> {
  /// Couleur filtrée (ARGB), ou null pour toutes.
  int? _filter;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HighlightsProvider>();
    final repo = sl<MushafRepository>();
    final all = provider.highlights;
    final used = all.values.toSet();
    final colors = [for (final c in highlightPalette) if (used.contains(c.toARGB32())) c];
    final filter = _filter != null && used.contains(_filter) ? _filter : null;
    final serials = all.keys.where((s) => filter == null || all[s] == filter).toList()..sort();

    Widget chip(Color? c) {
      final on = c == null ? filter == null : filter == c.toARGB32();
      return GestureDetector(
        onTap: () => setState(() => _filter = c?.toARGB32()),
        child: Container(
          height: 32,
          margin: const EdgeInsetsDirectional.only(end: 8),
          padding: EdgeInsets.symmetric(horizontal: c == null ? 14 : 4),
          decoration: BoxDecoration(
            color: on ? P.gold.withValues(alpha: 0.18) : P.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? P.gold : P.goldLine, width: on ? 1.4 : 0.8),
          ),
          alignment: Alignment.center,
          child: c == null
              ? Text('Toutes', style: TextStyle(fontFamily: 'Roboto', fontSize: 13, color: P.ink))
              : Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Mes surlignages'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          PremiumHero(
            color: _quran,
            medal: '${all.length}',
            kicker: 'Mes repères',
            title: all.isEmpty
                ? 'Aucun verset surligné'
                : '${all.length} ${all.length > 1 ? 'versets surlignés' : 'verset surligné'}, dans l\'ordre du Mushaf',
            overlap: 0,
          ),
          if (all.isEmpty)
            const PremiumEmpty(
              icon: Icons.format_paint_outlined,
              title: 'Aucun verset surligné',
              text: 'Dans le Mushaf, appuyez longuement sur un verset puis choisissez une couleur.',
            )
          else ...[
            if (colors.length > 1)
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  children: [chip(null), for (final c in colors) chip(c)],
                ),
              )
            else
              const SizedBox(height: 14),
            for (final serial in serials)
              () {
                final ref = repo.refOf(serial);
                final page = repo.pageOf(serial);
                final color = provider.colorOf(serial) ?? P.gold;
                return PremiumTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text('${ref.ayah}',
                        style: TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: ref.ayah > 99 ? 12 : 14,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF14110C))),
                  ),
                  title: '${ref.surah.englishName} · verset ${ref.ayah}',
                  subtitle: 'Page $page · Juzʾ ${juzOfPage(page)}',
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(ref.surah.name,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 18, color: P.tone(_quran))),
                    IconButton(
                      tooltip: 'Effacer le surlignage',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.close_rounded, color: P.muted, size: 20),
                      onPressed: () => provider.remove(serial),
                    ),
                  ]),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => MushafReaderPage(initialPage: page, focusSerial: serial)),
                  ),
                );
              }(),
          ],
        ],
      ),
    );
  }
}
