import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../data/translation_repository.dart';
import '../providers/translation_provider.dart';
import '../../../../core/theme/palette.dart';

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
    const latin = TextStyle(fontFamily: 'Montserrat');

    return Scaffold(
      appBar: AppBar(flexibleSpace: const StarPattern(), title: const Text('Traduction', style: latin)),
      body: FutureBuilder<List<TranslationEdition>>(
        future: _editions,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = [...snap.data!]..sort((a, b) {
              // la traduction française d'abord, puis par langue
              int rank(TranslationEdition e) => e.language == 'fr' ? 0 : e.language == 'wo' ? 1 : 2;
              final r = rank(a).compareTo(rank(b));
              return r != 0 ? r : (_languageNames[a.language] ?? a.language)
                  .compareTo(_languageNames[b.language] ?? b.language);
            });
          return Column(
            children: [
              if (provider.downloading != null)
                Container(
                  width: double.infinity,
                  color: const Color(0xFFE8F3EC),
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    provider.downloading == TranslationRepository.arabicEdition
                        ? 'Téléchargement du texte arabe… ${(provider.receivedBytes / 1024).round()} Ko'
                        : provider.downloading == TranslationRepository.transliterationEdition
                            ? 'Téléchargement de la translittération… ${(provider.receivedBytes / 1024).round()} Ko'
                            : 'Téléchargement de la traduction… ${(provider.receivedBytes / 1024).round()} Ko',
                    style: latin,
                  ),
                ),
              // Texte des versets : arabe ou translittération.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Texte des versets',
                      style: latin.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: P.muted)),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                      selectedBackgroundColor: const Color(0xFF006437),
                      selectedForegroundColor: Colors.white,
                    ),
                    segments: const [
                      ButtonSegment(value: false, label: Text('Arabe')),
                      ButtonSegment(value: true, label: Text('Translittération', style: latin)),
                    ],
                    selected: {provider.transliteration},
                    onSelectionChanged: provider.downloading != null
                        ? null
                        : (s) => provider.setTransliteration(s.first),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'La translittération (lettres latines) remplace l\'arabe dans la lecture avec traduction. '
                    'Elle aide à lire, mais ne rend pas toutes les lettres arabes : apprenez l\'arabe pour une récitation juste.',
                    style: latin.copyWith(fontSize: 11.5, color: P.muted),
                  ),
                ]),
              ),
              const Divider(height: 20),
              if (provider.errorMessage != null)
                Container(
                  width: double.infinity,
                  color: Colors.red.shade50,
                  padding: const EdgeInsets.all(12),
                  child: Text(provider.errorMessage!,
                      style: latin.copyWith(color: Colors.red.shade800)),
                ),
              Expanded(
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final e = list[i];
                    final current = provider.isReady && provider.editionId == e.id;
                    final busy = provider.downloading != null &&
                        (provider.downloading == e.id ||
                            provider.downloading == TranslationRepository.arabicEdition);
                    return ListTile(
                      title: Text(e.englishName, style: latin.copyWith(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${_languageNames[e.language] ?? e.language.toUpperCase()}'
                        '${_downloaded[e.id] == true ? ' · téléchargée' : ' · environ 1,5 Mo'}',
                        style: latin.copyWith(fontSize: 12),
                      ),
                      trailing: current
                          ? const Icon(Icons.check_circle, color: Color(0xFF006437))
                          : busy
                              ? const SizedBox(
                                  width: 22, height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2.5))
                              : Icon(_downloaded[e.id] == true
                                  ? Icons.radio_button_unchecked
                                  : Icons.download_rounded),
                      onTap: provider.downloading == null ? () => _choose(e) : null,
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
