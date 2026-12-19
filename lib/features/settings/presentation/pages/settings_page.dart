import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../bookmarks/bookmarks_page.dart';
import '../../../bookmarks/bookmarks_provider.dart';
import '../../../mushaf/presentation/pages/highlights_page.dart';
import '../../../mushaf/presentation/providers/highlights_provider.dart';
import '../../../mushaf_audio/presentation/pages/reciter_picker_page.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../../tafsir/presentation/pages/tafsir_settings_page.dart';
import '../../../tafsir/presentation/tafsir_provider.dart';
import '../../../translation/data/translation_repository.dart';
import '../../../wird/presentation/pages/wird_pages.dart';
import 'about_page.dart';
import 'backup_page.dart';
import 'storage_page.dart';
import '../../../translation/presentation/pages/translation_settings_page.dart';
import '../../../translation/presentation/providers/translation_provider.dart';
import '../../../../core/share/share_content.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';
import '../../../../injection_container.dart';
import '../../../mushaf/data/mushaf_repository.dart';

const _latin = TextStyle(fontFamily: 'Roboto');

/// Groupe de réglages : titre orné, puis une carte à liseré doré.
Widget _group(String title, List<Widget> rows) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionTitle(title.toUpperCase(), padding: const EdgeInsets.only(bottom: 8)),
        Material(
          color: P.card,
          shape: premiumCardShape(16),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 62, endIndent: 14, color: P.line),
              rows[i],
            ],
          ]),
        ),
      ]),
    );

/// Une ligne de réglage : pastille à la couleur du module, titre, valeur actuelle.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: P.moduleBar(color), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 19, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: P.ink)),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _latin.copyWith(fontSize: 12.5, color: P.muted, height: 1.3)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: P.muted),
          ]),
        ),
      );
}

/// Paramètres. Ouverts depuis l'accueil ([global] = true) : tous les
/// réglages ; depuis le module Coran : ceux du Coran et de l'application.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.global = false});

  final bool global;

  static const _quran = Color(0xFF006437);

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<MushafAudioProvider>();
    final tr = context.watch<TranslationProvider>();
    final tafsirP = context.watch<TafsirProvider>();
    final tafsir = tafsirP.edition;
    final highlightCount = context.watch<HighlightsProvider>().highlights.length;
    final bookmarkCount = context.watch<BookmarksProvider>().bookmarks.length;

    String plural(int n, String one, String many) => n == 0 ? 'aucun $one' : '$n ${n > 1 ? many : one}';

    return Scaffold(
      backgroundColor: P.bg,
      appBar: AppBar(
        flexibleSpace: const StarPattern(),
        backgroundColor: P.bar,
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(global ? 'Paramètres' : 'Paramètres du Coran', style: _latin),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFC9A55C)),
              ),
              child: const Text('v$kAppVersion',
                  style: TextStyle(fontFamily: 'Roboto', fontSize: 12, color: Color(0xFFE8D3A6))),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          // Bandeau, et l'apparence dans une carte qui le chevauche
          Container(height: 44, color: P.bar, child: const StarPattern()),
          OverlapCard(
            overlap: 30,
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SectionTitle('APPARENCE', padding: EdgeInsets.fromLTRB(4, 0, 4, 8)),
              ListenableBuilder(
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
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Text('« Auto » suit le réglage clair ou sombre du téléphone.',
                    style: _latin.copyWith(fontSize: 12, color: P.muted)),
              ),
            ]),
          ),
          Transform.translate(
            offset: const Offset(0, -16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (global)
                _group('Mon quotidien', [
                  _Row(
                    icon: Icons.notifications_active_rounded,
                    color: const Color(0xFF7A4E12),
                    title: 'Rappels',
                    subtitle: 'Verset et hadith du jour, adhkâr du matin et du soir',
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => const RemindersSettingsPage())),
                  ),
                  _Row(
                    icon: Icons.event_repeat_rounded,
                    color: const Color(0xFF6B3E75),
                    title: 'Mon wird',
                    subtitle: 'Pratiques régulières, rappels et suivi',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WirdHomePage())),
                  ),
                ]),
              _group('Coran', [
                _Row(
                  icon: Icons.auto_stories_rounded,
                  color: _quran,
                  title: 'Lecture et traduction',
                  subtitle: '${tr.mode == ReadingMode.mushaf ? 'Mushaf' : 'Avec traduction'} · '
                      '${tr.isReady ? 'traduction ${tr.editionId}' : 'aucune traduction téléchargée'}',
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const QuranReadingSettingsPage())),
                ),
                _Row(
                  icon: Icons.record_voice_over_rounded,
                  color: _quran,
                  title: 'Récitateur',
                  subtitle: global ? '${audio.reciter.name} · Coran et mémorisation' : audio.reciter.name,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReciterPickerPage())),
                ),
                _Row(
                  icon: Icons.format_quote_rounded,
                  color: _quran,
                  title: 'Tafsir',
                  subtitle: '${tafsir.name} · ${tafsir.languageFr}${tafsirP.isAuto ? ' (selon la traduction)' : ''}',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TafsirSettingsPage())),
                ),
                _Row(
                  icon: Icons.bookmark_rounded,
                  color: _quran,
                  title: 'Marque-pages et surlignages',
                  subtitle: '${plural(bookmarkCount, 'marque-page', 'marque-pages')} · '
                      '${plural(highlightCount, 'verset surligné', 'versets surlignés')}',
                  onTap: () => _marks(context, bookmarkCount, highlightCount),
                ),
              ]),
              _group('Application', [
                _Row(
                  icon: Icons.settings_backup_restore_rounded,
                  color: const Color(0xFF7A5C1E),
                  title: 'Sauvegarde et restauration',
                  subtitle: 'Garder ma progression et mes réglages dans un fichier, les remettre',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupPage())),
                ),
                _Row(
                  icon: Icons.storage_rounded,
                  color: const Color(0xFF3A4A6B),
                  title: 'Stockage',
                  subtitle: 'Mushaf, audio, livres : voir la place prise et libérer',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoragePage())),
                ),
                _Row(
                  icon: Icons.info_rounded,
                  color: const Color(0xFF1F4E79),
                  title: 'À propos d\'eKitabay',
                  subtitle: 'Présentation, nouveautés, partager l\'application',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPage())),
                ),
                _Row(
                  icon: Icons.menu_book_rounded,
                  color: const Color(0xFF5B6B2E),
                  title: 'Sources et crédits',
                  subtitle: 'D\'où viennent les textes, les traductions et les récitations',
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => SourcesPage(global: global))),
                ),
              ]),
            ]),
          ),
        ],
      ),
    );
  }

  /// Marque-pages ou surlignages.
  void _marks(BuildContext context, int bookmarks, int highlights) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: P.bg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: P.gold, width: 1.2),
      ),
      builder: (ctx) => _MarksSheet(parent: context),
    );
  }
}

/// Fenêtre « Mes repères » : marque-pages et surlignages, chacun dans une
/// carte premium (médaillon au nombre, aperçu, chevron doré).
class _MarksSheet extends StatelessWidget {
  const _MarksSheet({required this.parent});

  /// Contexte de la page des réglages, pour ouvrir la page choisie.
  final BuildContext parent;

  static const _quran = Color(0xFF006437);

  void _go(BuildContext ctx, Widget page) {
    Navigator.pop(ctx);
    Navigator.push(parent, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = context.watch<BookmarksProvider>().bookmarks;
    final hl = context.watch<HighlightsProvider>();
    final repo = sl<MushafRepository>();

    String? lastBookmark;
    if (bookmarks.isNotEmpty) {
      final b = bookmarks.first;
      if (b.serial != null) {
        final r = repo.refOf(b.serial!);
        lastBookmark = 'Dernier : ${r.surah.englishName} · verset ${r.ayah}';
      } else {
        lastBookmark = 'Dernier : page ${b.page} · ${repo.surahForPage(b.page).englishName}';
      }
    }
    // couleurs réellement utilisées, dans l'ordre de la palette
    final used = hl.highlights.values.toSet();
    final colors = [
      for (final c in highlightPalette)
        if (used.contains(c.toARGB32())) c,
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // En-tête : bandeau vert étoilé
          Container(
            decoration: BoxDecoration(
              color: P.bar,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0x88E8D3A6), width: 0.8),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(children: [
              const Positioned.fill(child: StarPattern()),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Row(children: [
                  const StarMedal(label: '', color: _quran, gold: true, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('◆ MES REPÈRES',
                          style: _latin.copyWith(
                              fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.4,
                              color: const Color(0xFFE8D3A6))),
                      const SizedBox(height: 2),
                      Text('Marque-pages et surlignages',
                          style: _latin.copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: P.onBar)),
                    ]),
                  ),
                  const Text('العلامات',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 20, color: Color(0xFFE8D3A6))),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          _MarkCard(
            count: bookmarks.length,
            icon: Icons.bookmark_rounded,
            title: 'Mes marque-pages',
            subtitle: lastBookmark ?? 'Touchez l\'icône marque-page dans le lecteur',
            onTap: () => _go(context, const BookmarksPage()),
          ),
          const SizedBox(height: 10),
          _MarkCard(
            count: hl.highlights.length,
            icon: Icons.format_paint_rounded,
            title: 'Mes surlignages',
            subtitle: hl.highlights.isEmpty
                ? 'Touchez un verset dans le Mushaf pour le surligner'
                : '${hl.highlights.length} ${hl.highlights.length > 1 ? 'versets' : 'verset'} en couleur',
            colors: colors,
            onTap: () => _go(context, const HighlightsPage()),
          ),
        ]),
      ),
    );
  }
}

/// Carte d'un type de repère : médaillon au nombre, titre, aperçu, chevron doré.
class _MarkCard extends StatelessWidget {
  const _MarkCard({
    required this.count,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.colors = const [],
  });

  final int count;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final green = P.tone(const Color(0xFF006437));
    return Material(
      color: P.card,
      shape: premiumCardShape(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(children: [
            StarMedal(label: '$count', color: const Color(0xFF006437), size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(icon, size: 16, color: green),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(title,
                        style: _latin.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700, color: P.ink)),
                  ),
                ]),
                const SizedBox(height: 3),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
                if (colors.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Row(children: [
                    for (final c in colors)
                      Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsetsDirectional.only(end: 5),
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(color: P.goldLine),
                        ),
                      ),
                  ]),
                ],
              ]),
            ),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: P.gold)),
              child: Icon(Icons.chevron_right_rounded, color: P.gold, size: 20),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Lecture du Coran : mode, traduction, texte des versets, aperçu.
class QuranReadingSettingsPage extends StatelessWidget {
  const QuranReadingSettingsPage({super.key});

  static const _quran = Color(0xFF006437);

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<TranslationProvider>();

    Widget modeCard(ReadingMode m, String title, String sub, bool lines) {
      final on = tr.mode == m;
      Widget bar(double w, {bool light = false, bool end = true}) => Align(
            alignment: end ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: w,
              child: Container(
                height: light ? 4 : 5,
                margin: const EdgeInsets.only(bottom: 5),
                decoration: BoxDecoration(
                  color: (light ? P.line : P.goldLine),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          );
      return Expanded(
        child: Material(
          color: on ? P.tone(_quran).withValues(alpha: P.dark ? 0.18 : 0.06) : P.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: on ? P.tone(_quran) : P.goldLine, width: on ? 2 : 0.8),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final ok = await tr.setMode(m);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(tr.errorMessage ?? 'Texte arabe indisponible pour le moment.', style: _latin)));
              }
            },
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  height: 78,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: P.soft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: P.goldLine),
                  ),
                  child: Column(
                    children: lines
                        ? [bar(1), bar(1), bar(0.8), bar(1), bar(0.6)]
                        : [bar(0.85), bar(0.7, light: true, end: false), bar(0.5, light: true, end: false), bar(0.75), bar(0.65, light: true, end: false)],
                  ),
                ),
                const SizedBox(height: 8),
                Text(title,
                    style: _latin.copyWith(
                        fontSize: 14, fontWeight: on ? FontWeight.w700 : FontWeight.w600,
                        color: on ? P.tone(_quran) : P.ink)),
                Text(sub, style: _latin.copyWith(fontSize: 11.5, color: P.muted)),
              ]),
            ),
          ),
        ),
      );
    }

    Widget card(List<Widget> children) => Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 10, 10),
          decoration: BoxDecoration(
            color: P.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: P.goldLine, width: 0.8),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        );

    return Scaffold(
      backgroundColor: P.bg,
      appBar: AppBar(
        flexibleSpace: const StarPattern(),
        backgroundColor: P.moduleBar(_quran),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Paramètres · Coran', style: _latin.copyWith(fontSize: 11.5, color: const Color(0xFFE8D3A6))),
          const Text('Lecture et traduction', style: _latin),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          const SectionTitle('MODE DE LECTURE', padding: EdgeInsets.only(bottom: 8)),
          Row(children: [
            modeCard(ReadingMode.mushaf, 'Mushaf', 'Les pages de Médine', true),
            const SizedBox(width: 10),
            modeCard(ReadingMode.translation, 'Avec traduction', 'Verset par verset', false),
          ]),
          const SizedBox(height: 16),
          const SectionTitle('TRADUCTION', padding: EdgeInsets.only(bottom: 8)),
          card([
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: tr.translationEnabled,
              activeTrackColor: P.tone(_quran),
              title: Text('Afficher la traduction', style: _latin.copyWith(fontWeight: FontWeight.w600, color: P.ink)),
              subtitle: Text('Sous chaque verset, en mode « avec traduction »',
                  style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
              onChanged: tr.setShowTranslation,
            ),
            Divider(height: 1, color: P.line),
            _Row(
              icon: Icons.translate_rounded,
              color: _quran,
              title: 'Traduction choisie',
              subtitle: tr.isReady ? tr.editionId : 'Aucune traduction téléchargée : choisissez-en une',
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const TranslationSettingsPage())),
            ),
          ]),
          const SizedBox(height: 16),
          const SectionTitle('TEXTE DES VERSETS', padding: EdgeInsets.only(bottom: 8)),
          card([
            const SizedBox(height: 6),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Arabe', style: _latin)),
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
            const SizedBox(height: 8),
            Text(
              tr.downloading == TranslationRepository.transliterationEdition
                  ? 'Téléchargement de la translittération… ${(tr.receivedBytes / 1024).round()} Ko'
                  : 'La translittération (lettres latines) remplace l\'arabe ; la traduction reste en dessous.',
              style: _latin.copyWith(fontSize: 12.5, color: P.muted, height: 1.4),
            ),
          ]),
        ],
      ),
    );
  }
}

/// D'où viennent les textes, les traductions et les récitations.
class SourcesPage extends StatelessWidget {
  const SourcesPage({super.key, this.global = true});
  final bool global;

  @override
  Widget build(BuildContext context) {
    final text = global
                  ? 'Coran : Mushaf de Médine 1405 H (polices QPC V1 du complexe du roi Fahd), récitations EveryAyah.com, '
                      'texte et traductions alquran.cloud, tafsirs tafsir_api.\n'
                      'Hadith : hadith-api (fawazahmed0).\n'
                      'Invocations : Hisn al-Muslim de Sa\'îd al-Qahtânî (Adhkar-json) ; traduction et phonétique : édition française Osoul, IslamHouse.com.\n'
                      'Usul : textes arabes du projet OpenITI (CC BY-NC-SA 4.0), traductions françaises d\'IslamHouse.com.\n'
                      'Fiqh : leçons eKitabay résumées d\'Ibn Bāz, al-ʿUthaymīn et al-Fawzān ; livres d\'IslamHouse.com.\n'
                      'Arabe : leçons eKitabay ; Ājurrūmiyya d\'après OpenITI, traduction eKitabay.\n'
                      'Rappel du vendredi : verset 33:56 récité par ʿAlī al-Ḥudhayfī (enregistrement du complexe du roi Fahd), via mp3quran.net.'
                  : 'Mushaf : Mushaf de Médine 1405 H, polices QPC V1 du complexe du roi Fahd pour l\'impression du Noble Coran (riwaya Hafs ʿan ʿĀsim).\n'
                      'Récitations : EveryAyah.com (un fichier par verset, minutage mesuré sur l\'appareil).\n'
                      'Texte arabe et traductions du mode « avec traduction » : alquran.cloud.\n'
                      'Tafsirs : tafsir_api (spa5k).';
    return Scaffold(
      backgroundColor: P.bg,
      appBar: AppBar(
        flexibleSpace: const StarPattern(),
        backgroundColor: P.bar,
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: const Text('Sources et crédits', style: _latin),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (final line in text.split('\n'))
            if (line.trim().isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: P.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: P.goldLine, width: 0.8),
                ),
                child: Text(line.trim(), style: _latin.copyWith(fontSize: 13.5, color: P.ink, height: 1.5)),
              ),
        ],
      ),
    );
  }
}
