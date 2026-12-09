import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../bookmarks/bookmarks_page.dart';
import '../../../bookmarks/bookmarks_provider.dart';
import '../../../mushaf/presentation/pages/highlights_page.dart';
import '../../../mushaf/presentation/providers/highlights_provider.dart';
import '../../../../injection_container.dart';
import '../../../mushaf_audio/data/audio_cache_repository.dart';
import '../../../mushaf_audio/presentation/pages/reciter_picker_page.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../../tafsir/presentation/pages/tafsir_settings_page.dart';
import '../../../tafsir/presentation/tafsir_provider.dart';
import '../../../translation/data/translation_repository.dart';
import '../../../wird/presentation/pages/wird_pages.dart';
import 'about_page.dart';
import 'storage_page.dart';
import '../../../translation/presentation/pages/translation_settings_page.dart';
import '../../../translation/presentation/providers/translation_provider.dart';
import '../../../../core/theme/palette.dart';

/// Paramètres. Ouverts depuis l'accueil ([global] = true) : seulement les
/// réglages communs à tous les modules (récitation, espace, sources).
/// Ouverts depuis le module Coran : aussi lecture, traduction, tafsir,
/// marque-pages et surlignages.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.global = false});

  final bool global;

  static Color get _green => P.tone(const Color(0xFF006437));
  static const _latin = TextStyle(fontFamily: 'Montserrat');

  /// Groupe de réglages sur une carte blanche arrondie.
  Widget _card(List<Widget> children) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Material(
          color: P.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: P.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                children[i],
              ],
            ],
          ),
        ),
      );

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
        child: Text(title.toUpperCase(),
            style: _latin.copyWith(
                fontSize: 12, fontWeight: FontWeight.bold, color: _green, letterSpacing: 0.8)),
      );

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<MushafAudioProvider>();
    final tr = context.watch<TranslationProvider>();
    final tafsir = context.watch<TafsirProvider>().edition;
    final highlightCount = context.watch<HighlightsProvider>().highlights.length;
    final bookmarkCount = context.watch<BookmarksProvider>().bookmarks.length;

    return Scaffold(
      backgroundColor: P.bg,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
          title: Text(global ? 'Paramètres' : 'Paramètres du Coran', style: _latin)),
      body: ListView(
        children: [
          if (!global) ...[
          _section('Lecture'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ReadingMode>(
              segments: const [
                ButtonSegment(
                    value: ReadingMode.mushaf,
                    icon: Icon(Icons.menu_book_rounded),
                    label: Text('Mushaf', style: _latin)),
                ButtonSegment(
                    value: ReadingMode.translation,
                    icon: Icon(Icons.translate_rounded),
                    label: Text('Avec traduction', style: _latin)),
              ],
              selected: {tr.mode},
              onSelectionChanged: (s) async {
                final ok = await tr.setMode(s.first);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(tr.errorMessage ?? 'Texte arabe indisponible pour le moment.',
                          style: _latin)));
                }
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'En mode « avec traduction », chaque verset est affiché sur sa ligne, '
              'avec sa traduction en dessous quand elle est téléchargée et activée.',
              style: _latin.copyWith(fontSize: 12, color: P.muted),
            ),
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            value: tr.translationEnabled,
            title: const Text('Afficher la traduction sous les versets', style: _latin),
            subtitle: Text(
              tr.isReady ? 'Traduction : ${tr.editionId}' : 'Aucune traduction téléchargée : choisissez-en une ci-dessous.',
              style: _latin.copyWith(fontSize: 12),
            ),
            onChanged: tr.setShowTranslation,
          ),
          // Texte des versets en mode « avec traduction » : arabe ou translittération.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Text('Texte des versets (lecture avec traduction)',
                style: _latin.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: P.ink)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Arabe')),
                ButtonSegment(value: true, label: Text('Translittération', style: _latin)),
              ],
              selected: {tr.transliteration},
              onSelectionChanged: tr.downloading != null
                  ? null
                  : (s) async {
                      final ok = await tr.setTransliteration(s.first);
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(tr.errorMessage ?? 'Téléchargement impossible.', style: _latin)));
                      }
                    },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Text(
              tr.downloading == TranslationRepository.transliterationEdition
                  ? 'Téléchargement de la translittération… ${(tr.receivedBytes / 1024).round()} Ko'
                  : 'La translittération (lettres latines) remplace l\'arabe ; la traduction reste en dessous.',
              style: _latin.copyWith(fontSize: 12, color: P.muted),
            ),
          ),
          ],

          if (global) ...[
            _section('Rappels'),
            _card([
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Rappels quotidiens', style: _latin),
                subtitle: const Text('Verset et hadith du jour, adhkâr du matin et du soir', style: _latin),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const RemindersSettingsPage())),
              ),
              ListTile(
                leading: const Icon(Icons.event_repeat_rounded),
                title: const Text('Mon wird', style: _latin),
                subtitle: const Text('Pratiques régulières, rappels et suivi', style: _latin),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const WirdHomePage())),
              ),
            ]),
          ],

          _section(global ? 'Récitation (Coran et Mémorisation)' : 'Récitation'),
          _card([
          ListTile(
            leading: const Icon(Icons.record_voice_over_outlined),
            title: const Text('Récitateur', style: _latin),
            subtitle: Text(audio.reciter.name, style: _latin),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const ReciterPickerPage())),
          ),
          const _AudioStorageTile(),
          ]),

          if (!global) ...[
          _section('Traduction'),
          _card([
          ListTile(
            leading: const Icon(Icons.translate_rounded),
            title: const Text('Traduction affichée', style: _latin),
            subtitle: Text(
                tr.isReady ? tr.editionId : 'Aucune traduction téléchargée',
                style: _latin),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const TranslationSettingsPage())),
          ),
          ]),

          _section('Tafsir'),
          _card([
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Tafsir (explication des versets)', style: _latin),
            subtitle: Text(
                '${tafsir.name} · ${tafsir.languageFr}'
                '${context.watch<TafsirProvider>().isAuto ? ' (selon la traduction)' : ''}',
                style: _latin),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const TafsirSettingsPage())),
          ),
          ]),

          _section('Marque-pages'),
          _card([
          ListTile(
            leading: const Icon(Icons.bookmark_outline),
            title: const Text('Mes marque-pages', style: _latin),
            subtitle: Text(
                bookmarkCount == 0
                    ? 'Aucun marque-page'
                    : '$bookmarkCount marque-page${bookmarkCount > 1 ? 's' : ''}',
                style: _latin),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const BookmarksPage())),
          ),
          ]),

          _section('Surlignages'),
          _card([
          ListTile(
            leading: const Icon(Icons.format_paint_outlined),
            title: const Text('Mes surlignages', style: _latin),
            subtitle: Text(
                highlightCount == 0
                    ? 'Aucun verset surligné'
                    : '$highlightCount verset${highlightCount > 1 ? 's' : ''} surligné${highlightCount > 1 ? 's' : ''}',
                style: _latin),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const HighlightsPage())),
          ),
          ]),
          ],

          _section('Apparence'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ListenableBuilder(
              listenable: Palette.instance,
              builder: (context, _) => SegmentedButton<Appearance>(
                segments: const [
                  ButtonSegment(value: Appearance.auto, icon: Icon(Icons.brightness_auto_rounded), label: Text('Auto', style: _latin)),
                  ButtonSegment(value: Appearance.light, icon: Icon(Icons.light_mode_rounded), label: Text('Jour', style: _latin)),
                  ButtonSegment(value: Appearance.dark, icon: Icon(Icons.dark_mode_rounded), label: Text('Nuit', style: _latin)),
                ],
                selected: {Palette.instance.appearance},
                onSelectionChanged: (s) => Palette.instance.setAppearance(s.first),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Text('« Auto » suit le réglage clair ou sombre du téléphone.',
                style: _latin.copyWith(fontSize: 12, color: P.muted)),
          ),

          _section('Application'),
          _card([
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('À propos d\'eKitabay', style: _latin),
              subtitle: const Text('Présentation, nouveautés, partager l\'application', style: _latin),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPage())),
            ),
          ]),

          _section('Stockage'),
          _card([
            ListTile(
              leading: const Icon(Icons.storage_rounded),
              title: const Text('Données téléchargées', style: _latin),
              subtitle: const Text('Voir la place prise par chaque élément et le supprimer', style: _latin),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoragePage())),
            ),
          ]),

          _section('Sources'),
          _card([
            Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              global
                  ? 'Coran : Mushaf de Médine 1441 H (complexe du roi Fahd), récitations mp3quran.net, '
                      'texte et traductions alquran.cloud, tafsirs tafsir_api.\n'
                      'Hadith : hadith-api (fawazahmed0).\n'
                      'Invocations : Hisn al-Muslim de Sa\'îd al-Qahtânî (Adhkar-json) ; traduction et phonétique : édition française Osoul, IslamHouse.com.\n'
                      'Usul : textes arabes du projet OpenITI (CC BY-NC-SA 4.0), traductions françaises d\'IslamHouse.com.\n'
                      'Fiqh : leçons eKitabay résumées d\'Ibn Bāz, al-ʿUthaymīn et al-Fawzān ; livres d\'IslamHouse.com.\n'
                      'Arabe : leçons eKitabay ; Ājurrūmiyya d\'après OpenITI, traduction eKitabay.'
                  : 'Mushaf : Mushaf de Médine 1441 H, complexe du roi Fahd pour l\'impression du Noble Coran (riwaya Hafs ʿan ʿĀsim).\n'
                      'Récitations et minutage des versets : mp3quran.net.\n'
                      'Texte arabe et traductions du mode « avec traduction » : alquran.cloud.\n'
                      'Tafsirs : tafsir_api (spa5k).',
              style: _latin.copyWith(fontSize: 13, color: P.ink, height: 1.5),
            ),
          ),
          ]),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Espace occupé par les sourates téléchargées, avec possibilité de le libérer.
class _AudioStorageTile extends StatefulWidget {
  const _AudioStorageTile();

  @override
  State<_AudioStorageTile> createState() => _AudioStorageTileState();
}

class _AudioStorageTileState extends State<_AudioStorageTile> {
  static const _latin = TextStyle(fontFamily: 'Montserrat');
  final _cache = sl<AudioCacheRepository>();
  int? _bytes;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final b = await _cache.usedBytes();
    if (mounted) setState(() => _bytes = b);
  }

  String _size(int b) => b >= 1024 * 1024 * 1024
      ? '${(b / (1024 * 1024 * 1024)).toStringAsFixed(2)} Go'
      : '${(b / (1024 * 1024)).toStringAsFixed(1)} Mo';

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer l\'audio téléchargé ?', style: _latin),
        content: Text(
          'Toutes les sourates téléchargées (${_size(_bytes ?? 0)}, tous récitateurs) '
          'seront supprimées de l\'appareil. Elles seront téléchargées à nouveau '
          'à la prochaine écoute.',
          style: _latin,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler', style: _latin)),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Supprimer', style: _latin)),
        ],
      ),
    );
    if (ok != true) return;
    await context.read<MushafAudioProvider>().stop();
    await _cache.deleteAll();
    await _refresh();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Audio téléchargé supprimé', style: _latin)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _bytes;
    return ListTile(
      leading: const Icon(Icons.download_done_rounded),
      title: const Text('Audio téléchargé', style: _latin),
      subtitle: Text(
        b == null
            ? 'Calcul…'
            : b == 0
                ? 'Aucune sourate téléchargée. Chaque sourate écoutée est gardée sur l\'appareil.'
                : '${_size(b)} utilisés sur l\'appareil',
        style: _latin,
      ),
      trailing: (b ?? 0) > 0
          ? IconButton(
              tooltip: 'Libérer l\'espace',
              icon: const Icon(Icons.delete_outline),
              onPressed: _confirmDelete,
            )
          : null,
    );
  }
}
