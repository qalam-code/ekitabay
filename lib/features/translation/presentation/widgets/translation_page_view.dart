import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/juz.dart';
import '../../../mushaf/data/models/mushaf_models.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf/presentation/providers/highlights_provider.dart';
import '../../../mushaf/presentation/widgets/highlight_palette_sheet.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../providers/translation_provider.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

/// Mode « lecture avec traduction » : les versets qui commencent sur cette page
/// du Mushaf, chacun avec le texte arabe puis la traduction en dessous.
/// Même pagination que le Mushaf : on passe d'un mode à l'autre sans se perdre.
class TranslationPageView extends StatefulWidget {
  const TranslationPageView({super.key, required this.page, this.onEmptyTap});

  final int page;

  /// Toucher hors d'un verset (affiche ou masque les commandes du lecteur).
  final VoidCallback? onEmptyTap;

  @override
  State<TranslationPageView> createState() => _TranslationPageViewState();
}

class _TranslationPageViewState extends State<TranslationPageView> {
  final _keys = <int, GlobalKey>{};
  int? _selected;
  int? _scrolledTo;

  static Color get _ink => P.tone(const Color(0xFF4A3B22));

  List<int> _serials(MushafRepository repo) {
    final ayahs = repo.layout(widget.page).ayahs;
    final starting = [for (final a in ayahs) if (repo.pageOf(a.serial) == widget.page) a.serial];
    // page sans début de verset (long verset sur deux pages) : on montre celui-ci
    return starting.isNotEmpty ? starting : [if (ayahs.isNotEmpty) ayahs.first.serial];
  }

  Future<void> _openPalette(AyahRef ref) async {
    setState(() => _selected = ref.serial);
    await openVerseSheet(context, ref);
    if (mounted) setState(() => _selected = null);
  }

  /// Pendant la récitation, garde le verset lu visible.
  void _followPlaying(int? playing, List<int> serials) {
    if (playing == null || playing == _scrolledTo || !serials.contains(playing)) return;
    _scrolledTo = playing;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[playing]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            alignment: 0.15, duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final repo = sl<MushafRepository>();
    final tr = context.watch<TranslationProvider>();
    final highlights = context.watch<HighlightsProvider>().highlights;
    final playing = context.select<MushafAudioProvider, int?>((a) => a.currentSerial);
    final serials = _serials(repo);
    _followPlaying(playing, serials);
    if (!tr.hasArabic) return const Center(child: CircularProgressIndicator());

    final children = <Widget>[
      // même en-tête discret que les pages du Mushaf
      Directionality(
        textDirection: TextDirection.rtl,
        child: Row(children: [
          Text(repo.surahForPage(widget.page).name,
              style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 15, color: _ink)),
          const Spacer(),
          Text('الجزء ${arabicDigits(juzOfPage(widget.page))} · ${arabicDigits(widget.page)}',
              style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 15, color: _ink)),
        ]),
      ),
      const SizedBox(height: 8),
    ];

    for (final serial in serials) {
      final ref = repo.refOf(serial);
      if (ref.ayah == 1) children.add(_SurahHeader(surah: ref.surah));
      final argb = highlights[serial];
      final Color? background = serial == _selected
          ? const Color(0xFFB9DFC6)
          : serial == playing
              ? const Color(0xFFE8C46A).withValues(alpha: 0.45)
              : argb != null
                  ? Color(argb).withValues(alpha: 0.45)
                  : null;
      children.add(_VerseCard(
        key: _keys.putIfAbsent(serial, GlobalKey.new),
        ayah: ref.ayah,
        onPlay: () => playFromVerse(context, ref),
        arabic: tr.transliteration ? tr.transliterationOf(serial) : tr.arabicOf(serial),
        latin: tr.transliteration,
        translation: tr.showTranslation ? tr.translationOf(serial) : '',
        background: background,
        isPlaying: serial == playing,
        onTap: widget.onEmptyTap,
        onLongPress: () => _openPalette(ref),
        onDoubleTap: () => playFromVerse(context, ref),
      ));
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onEmptyTap,
      child: ColoredBox(
        // même fond que les pages du Mushaf
        color: P.dark ? const Color(0xFF0B120F) : const Color(0xFFEFE7D4),
        // marges haute et basse : place pour les commandes flottantes
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 76, 12, 170), children: children),
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.surah});
  final MushafSurah surah;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      // bandeau vert étoilé de la sourate
      Container(
        margin: const EdgeInsets.only(top: 10, bottom: 8),
        decoration: BoxDecoration(
          color: P.bar,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x80E8D3A6), width: 0.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          const Positioned.fill(child: StarPattern()),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            child: Column(children: [
              Text('◆ SOURATE ${surah.number} · ${surah.revelationType.toUpperCase()} · ${surah.ayahCount} VERSETS',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontFamily: 'Roboto', fontSize: 10.5, fontWeight: FontWeight.w700,
                      letterSpacing: 1.3, color: Color(0xFFE8D3A6))),
              const SizedBox(height: 2),
              Text(surah.name,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 26, color: P.onBar)),
              Text('${surah.englishName} · ${surah.translation}',
                  style: const TextStyle(fontFamily: 'Roboto', fontSize: 12.5, color: Color(0xFFE8D3A6))),
            ]),
          ),
        ]),
      ),
      // Al-Fatiha : la basmala est le verset 1 ; At-Tawba : pas de basmala.
      if (surah.number != 1 && surah.number != 9)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 22, color: P.arabic)),
        ),
    ]);
  }
}

class _VerseCard extends StatelessWidget {
  const _VerseCard({
    super.key,
    required this.ayah,
    required this.arabic,
    required this.translation,
    required this.onLongPress,
    this.latin = false,
    required this.onDoubleTap,
    required this.onPlay,
    this.onTap,
    this.background,
    this.isPlaying = false,
  });

  final int ayah;
  final String arabic;
  final String translation;

  /// [arabic] contient la translittération (lettres latines).
  final bool latin;
  final Color? background;
  final bool isPlaying;
  final VoidCallback? onTap;
  final VoidCallback onLongPress;
  final VoidCallback onDoubleTap;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final gold = P.dark ? const Color(0xFFC9A55C) : const Color(0xFFB8965B);
    final paper = P.dark ? const Color(0xFF15201B) : const Color(0xFFFFFDF6);
    Widget action(IconData icon, String tip, VoidCallback onPressed) => SizedBox(
          width: 38,
          height: 38,
          child: IconButton(
            tooltip: tip,
            padding: EdgeInsets.zero,
            iconSize: 19,
            color: P.muted,
            onPressed: onPressed,
            icon: Icon(icon),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: isPlaying
            ? Color.alphaBlend(gold.withValues(alpha: P.dark ? 0.14 : 0.16), paper)
            : background != null
                ? Color.alphaBlend(background!, paper)
                : paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isPlaying ? BorderSide(color: gold, width: 1.5) : BorderSide(color: P.line, width: 0.8),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          onLongPress: onLongPress,
          onDoubleTap: onDoubleTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // médaillon du verset, « en cours », raccourcis
                Row(children: [
                  isPlaying
                      ? StarMedal(label: '$ayah', color: const Color(0xFF006437), gold: true, size: 32)
                      : StarMedal(label: '$ayah', color: const Color(0xFF006437), size: 32),
                  if (isPlaying) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: const LinearGradient(colors: [Color(0xFFF1D98F), Color(0xFFD9B36C)]),
                      ),
                      child: const Text('◆ EN COURS',
                          style: TextStyle(
                              fontFamily: 'Roboto', fontSize: 10.5, fontWeight: FontWeight.w700,
                              letterSpacing: 1.2, color: Color(0xFF0B3B26))),
                    ),
                  ],
                  const Spacer(),
                  action(Icons.play_arrow_rounded, 'Écouter à partir de ce verset', onPlay),
                  action(Icons.more_horiz_rounded, 'Tafsir, marque-page, partage…', onLongPress),
                ]),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: latin
                      ? Text(
                          arabic,
                          style: TextStyle(
                              fontFamily: 'Roboto',
                              fontSize: 17.5,
                              height: 1.6,
                              fontStyle: FontStyle.italic,
                              color: P.dark ? const Color(0xFFB9D8C2) : const Color(0xFF1B4D2E)),
                        )
                      : Text(
                          arabic,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                              fontFamily: 'UthmanicHafs', fontSize: 25, height: 1.9, color: P.arabic),
                        ),
                ),
                if (translation.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 6, 6, 6),
                    child: Row(children: [
                      Expanded(child: Divider(height: 1, color: P.line)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text('❖', style: TextStyle(fontSize: 9, color: gold)),
                      ),
                      Expanded(child: Divider(height: 1, color: P.line)),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      translation,
                      style: TextStyle(fontFamily: 'Roboto', fontSize: 15, height: 1.5, color: P.ink),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
