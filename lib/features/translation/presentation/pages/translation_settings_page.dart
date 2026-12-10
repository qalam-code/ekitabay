import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../data/translation_repository.dart';
import '../providers/translation_provider.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

/// Choix de la traduction. L'édition choisie (et le texte arabe, la première
/// fois) est téléchargée une seule fois, puis disponible hors ligne.
///
/// Avec [activateOnReady], le mode « lecture avec traduction » est activé et
/// l'écran se ferme dès que la traduction est prête.
class TranslationSettingsPage extends StatefulWidget {
  const TranslationSettingsPage({super.key, this.activateOnReady = false});
  final bool activateOnReady;

  @override
  State<TranslationSettingsPage> createState() => _TranslationSettingsPageState();
}

class _TranslationSettingsPageState extends State<TranslationSettingsPage> {
  late final Future<List<TranslationEdition>> _editions =
      sl<TranslationRepository>().availableEditions();
  final Map<String, bool> _downloaded = {};
  String _query = '';

  static const _languageNames = {
    'fr': 'Français', 'en': 'Anglais', 'ar': 'Arabe', 'es': 'Espagnol', 'de': 'Allemand',
    'it': 'Italien', 'pt': 'Portugais', 'nl': 'Néerlandais', 'tr': 'Turc', 'ur': 'Ourdou',
    'id': 'Indonésien', 'ms': 'Malais', 'ru': 'Russe', 'zh': 'Chinois', 'ha': 'Haoussa',
    'sw': 'Swahili', 'so': 'Somali', 'am': 'Amharique', 'ber': 'Berbère', 'fa': 'Persan',
    'wo': 'Wolof', 'bn': 'Bengali', 'hi': 'Hindi', 'bs': 'Bosniaque', 'sq': 'Albanais', 'az': 'Azéri',
  };

  @override
  void initState() {
    super.initState();
    _editions.then((list) async {
      for (final e in list) {
        _downloaded[e.id] = await sl<TranslationRepository>().isDownloaded(e.id);
      }
      if (mounted) setState(() {});
    });
  }

  Future<void> _choose(TranslationEdition e) async {
    final provider = context.read<TranslationProvider>();
    final ok = await provider.selectEdition(e.id);
    if (!mounted) return;
    if (ok) {
      setState(() => _downloaded[e.id] = true);
      if (widget.activateOnReady) {
        await provider.setMode(ReadingMode.translation);
        if (mounted) Navigator.pop(context, true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TranslationProvider>();
    const latin = TextStyle(fontFamily: 'Roboto');
    const quran = Color(0xFF006437);

    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Traduction'),
      body: FutureBuilder<List<TranslationEdition>>(
        future: _editions,
        builder: (context, snap) {
          final all = snap.data ?? const <TranslationEdition>[];
          String lang(TranslationEdition e) => _languageNames[e.language] ?? e.language.toUpperCase();
          final q = _query.trim().toLowerCase();
          final list = all
              .where((e) =>
                  q.isEmpty ||
                  e.englishName.toLowerCase().contains(q) ||
                  e.name.toLowerCase().contains(q) ||
                  lang(e).toLowerCase().contains(q))
              .toList()
            ..sort((a, b) {
              // la traduction française d'abord, puis par langue
              int rank(TranslationEdition e) => e.language == 'fr' ? 0 : e.language == 'wo' ? 1 : 2;
              final r = rank(a).compareTo(rank(b));
              return r != 0 ? r : lang(a).compareTo(lang(b));
            });
          TranslationEdition? current;
          for (final e in all) {
            if (e.id == provider.editionId) current = e;
          }
          final kb = (provider.receivedBytes / 1024).round();

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              HeroSearch(
                hero: PremiumHero(
                  color: quran,
                  medal: '',
                  kicker: 'Lecture avec traduction',
                  title: current == null ? 'Choisir une traduction' : '${current.englishName} · ${lang(current)}',
                  overlap: 24,
                ),
                search: PremiumSearchField(
                  hint: 'Rechercher une traduction ou une langue',
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              // Téléchargement en cours : carte à filet doré.
              if (provider.downloading != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: P.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: P.gold, width: 1),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Icon(Icons.download_rounded, color: P.gold, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          provider.downloading == TranslationRepository.arabicEdition
                              ? 'Téléchargement du texte arabe…'
                              : provider.downloading == TranslationRepository.transliterationEdition
                                  ? 'Téléchargement de la translittération…'
                                  : 'Téléchargement de la traduction…',
                          style: latin.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600, color: P.ink),
                        ),
                      ),
                      Text('$kb Ko', style: latin.copyWith(fontSize: 12, color: P.muted)),
                    ]),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(minHeight: 4, color: P.gold, backgroundColor: P.line),
                    ),
                  ]),
                ),
              if (provider.errorMessage != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: P.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.red.shade300),
                  ),
                  child: Row(children: [
                    Icon(Icons.error_outline_rounded, color: Colors.red.shade400, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(provider.errorMessage!,
                          style: latin.copyWith(fontSize: 13, color: Colors.red.shade700)),
                    ),
                  ]),
                ),
              // Texte des versets : arabe ou translittération.
              if (q.isEmpty) ...[
                SectionTitle('TEXTE DES VERSETS', padding: const EdgeInsets.fromLTRB(16, 18, 16, 10)),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: P.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: P.goldLine, width: 0.8),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    IgnorePointer(
                      ignoring: provider.downloading != null,
                      child: GoldChoices<bool>(
                        values: const [false, true],
                        selected: provider.transliteration,
                        label: (v) => v ? 'Translittération' : 'Arabe',
                        onSelected: provider.setTransliteration,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'La translittération (lettres latines) remplace l\'arabe dans la lecture avec traduction. '
                      'Elle aide à lire, mais ne rend pas toutes les lettres arabes : apprenez l\'arabe pour une récitation juste.',
                      style: latin.copyWith(fontSize: 12, height: 1.4, color: P.muted),
                    ),
                  ]),
                ),
              ],
              SectionTitle(
                  snap.hasData ? '${list.length} TRADUCTIONS' : 'TRADUCTIONS',
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 10)),
              if (!snap.hasData)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else
                for (final e in list)
                  () {
                    final selected = provider.isReady && provider.editionId == e.id;
                    final busy = provider.downloading != null &&
                        (provider.downloading == e.id ||
                            provider.downloading == TranslationRepository.arabicEdition);
                    final downloaded = _downloaded[e.id] == true;
                    return PremiumTile(
                      selected: selected,
                      leading: StarMedal(label: e.language.toUpperCase(), color: quran, size: 42),
                      title: e.englishName,
                      subtitleWidget: Row(children: [
                        Flexible(
                          child: Text(lang(e),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: latin.copyWith(fontSize: 12.5, color: P.muted)),
                        ),
                        const SizedBox(width: 6),
                        downloaded
                            ? const StatusTag('Hors ligne')
                            : Text('· environ 1,5 Mo', style: latin.copyWith(fontSize: 12, color: P.muted)),
                      ]),
                      trailing: selected
                          ? const GoldCheck(true)
                          : busy
                              ? SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: P.gold))
                              : downloaded
                                  ? const GoldCheck(false)
                                  : Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: P.gold),
                                      ),
                                      child: Icon(Icons.download_rounded, color: P.gold, size: 17),
                                    ),
                      onTap: provider.downloading == null ? () => _choose(e) : null,
                    );
                  }(),
            ],
          );
        },
      ),
    );
  }
}
