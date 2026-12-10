import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/tafsir_repository.dart';
import '../tafsir_provider.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

/// Choix du tafsir : les recommandés d'abord, puis tous les autres par langue.
class TafsirSettingsPage extends StatefulWidget {
  const TafsirSettingsPage({super.key});

  @override
  State<TafsirSettingsPage> createState() => _TafsirSettingsPageState();
}

class _TafsirSettingsPageState extends State<TafsirSettingsPage> {
  static const _latin = TextStyle(fontFamily: 'Roboto');

  late final Future<List<TafsirEdition>> _editions =
      context.read<TafsirProvider>().repository.editions();
  String _query = '';

  static int _langRank(TafsirEdition e) => switch (e.language.toLowerCase()) {
        'french' => 0,
        'arabic' => 1,
        'english' => 2,
        _ => 3,
      };

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TafsirProvider>();
    final current = tp.edition;

    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Tafsir'),
      body: FutureBuilder<List<TafsirEdition>>(
        future: _editions,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final all = snap.data!;
          final q = _query.trim().toLowerCase();
          bool match(TafsirEdition e) =>
              q.isEmpty ||
              e.name.toLowerCase().contains(q) ||
              e.author.toLowerCase().contains(q) ||
              e.languageFr.toLowerCase().contains(q);

          // la langue de la traduction d'abord, puis les recommandés
          final langName = tp.automatic.language.toLowerCase();
          final recommended = [
            ...all.where((e) =>
                e.language.toLowerCase() == langName &&
                !TafsirRepository.recommended.contains(e.slug) &&
                match(e)),
            for (final slug in TafsirRepository.recommended)
              ...all.where((e) => e.slug == slug && match(e)),
          ];
          final others = all
              .where((e) =>
                  !recommended.contains(e) &&
                  !TafsirRepository.recommended.contains(e.slug) &&
                  match(e))
              .toList()
            ..sort((a, b) {
              final r = _langRank(a).compareTo(_langRank(b));
              if (r != 0) return r;
              final l = a.languageFr.compareTo(b.languageFr);
              return l != 0 ? l : a.name.compareTo(b.name);
            });

          String code(TafsirEdition e) => switch (e.language.toLowerCase()) {
                'french' => 'FR',
                'arabic' => 'AR',
                'english' => 'EN',
                final l => l.length >= 2 ? l.substring(0, 2).toUpperCase() : l.toUpperCase(),
              };

          Widget tile(TafsirEdition e) {
            final selected = !tp.isAuto && e.slug == current.slug;
            return PremiumTile(
              selected: selected,
              leading: StarMedal(label: code(e), color: const Color(0xFF006437), size: 42),
              title: e.name,
              subtitle: '${e.languageFr}${e.author.isNotEmpty && e.author != e.name ? ' · ${e.author}' : ''}',
              trailing: GoldCheck(selected),
              onTap: () async {
                await context.read<TafsirProvider>().select(e);
                if (context.mounted) Navigator.pop(context);
              },
            );
          }

          Widget header(String t) =>
              SectionTitle(t.toUpperCase(), padding: const EdgeInsets.fromLTRB(16, 16, 16, 10));

          return ListView(
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              HeroSearch(
                hero: PremiumHero(
                  color: const Color(0xFF006437),
                  medal: '',
                  kicker: 'Explication du Coran',
                  title: tp.isAuto ? 'Automatique · ${tp.automatic.name}' : current.name,
                  overlap: 24,
                ),
                search: PremiumSearchField(
                  hint: 'Rechercher un tafsir, un auteur, une langue',
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              if (_query.trim().isEmpty) ...[
                const SizedBox(height: 12),
                PremiumTile(
                  selected: tp.isAuto,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: P.moduleBar(const Color(0xFF006437)),
                      border: Border.all(color: P.gold, width: 1.2),
                    ),
                    child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFFE8C46A), size: 20),
                  ),
                  title: 'Automatique, selon la langue de la traduction',
                  subtitle: '${tp.automatic.name} · ${tp.automatic.languageFr}',
                  trailing: GoldCheck(tp.isAuto),
                  onTap: () async {
                    await context.read<TafsirProvider>().setAuto();
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ],
              if (recommended.isNotEmpty) ...[
                header('Recommandés'),
                ...recommended.map(tile),
              ],
              if (others.isNotEmpty) ...[
                header('Tous les tafsirs'),
                ...others.map(tile),
              ],
              const SizedBox(height: 8),
              const Center(child: Ornament()),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Text(
                  textAlign: TextAlign.center,
                  'Source : tafsir_api (github.com/spa5k/tafsir_api). '
                  'L\'explication de chaque verset est téléchargée à la première lecture, '
                  'puis gardée sur l\'appareil.',
                  style: _latin.copyWith(fontSize: 12, color: P.muted),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
