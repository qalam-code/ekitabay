import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/tafsir_repository.dart';
import '../tafsir_provider.dart';
import '../../../../core/theme/fonts.dart';

/// Choix du tafsir : les recommandés d'abord, puis tous les autres par langue.
class TafsirSettingsPage extends StatefulWidget {
  const TafsirSettingsPage({super.key});

  @override
  State<TafsirSettingsPage> createState() => _TafsirSettingsPageState();
}

class _TafsirSettingsPageState extends State<TafsirSettingsPage> {
  static const _latin = TextStyle(fontFamily: 'Roboto');
  static const _green = Color(0xFF006437);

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
      backgroundColor: const Color(0xFFFBF8F1),
      appBar: AppBar(title: const Text('Tafsir', style: kTitleStyle)),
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

          Widget tile(TafsirEdition e) {
            final selected = !tp.isAuto && e.slug == current.slug;
            return ListTile(
              title: Text(e.name, style: _latin.copyWith(fontWeight: FontWeight.w600)),
              subtitle: Text(
                  '${e.languageFr}${e.author.isNotEmpty && e.author != e.name ? ' · ${e.author}' : ''}',
                  style: _latin.copyWith(fontSize: 12)),
              trailing: selected
                  ? const Icon(Icons.check_circle, color: _green)
                  : const Icon(Icons.circle_outlined, color: Colors.black26),
              onTap: () async {
                await context.read<TafsirProvider>().select(e);
                if (context.mounted) Navigator.pop(context);
              },
            );
          }

          Widget header(String t) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                child: Text(t.toUpperCase(),
                    style: _latin.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: _green)),
              );

          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Rechercher un tafsir, un auteur, une langue',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE6E0D2)),
                    ),
                  ),
                ),
              ),
              if (_query.trim().isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Material(
                    color: tp.isAuto ? const Color(0xFFEAF2EC) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                          color: tp.isAuto ? _green : const Color(0xFFE6E0D2)),
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.auto_awesome_rounded, color: _green),
                      title: Text('Automatique, selon la langue de la traduction',
                          style: _latin.copyWith(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          '${tp.automatic.name} · ${tp.automatic.languageFr}',
                          style: _latin.copyWith(fontSize: 12)),
                      trailing: tp.isAuto
                          ? const Icon(Icons.check_circle, color: _green)
                          : const Icon(Icons.circle_outlined, color: Colors.black26),
                      onTap: () async {
                        await context.read<TafsirProvider>().setAuto();
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                  ),
                ),
              if (recommended.isNotEmpty) ...[
                header('Recommandés'),
                ...recommended.map(tile),
              ],
              if (others.isNotEmpty) ...[
                header('Tous les tafsirs'),
                ...others.map(tile),
              ],
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Source : tafsir_api (github.com/spa5k/tafsir_api). '
                  'L\'explication de chaque verset est téléchargée à la première lecture, '
                  'puis gardée sur l\'appareil.',
                  style: _latin.copyWith(fontSize: 12, color: Colors.black54),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
