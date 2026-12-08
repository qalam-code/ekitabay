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
import '../../../../core/theme/fonts.dart';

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

  static const _ink = Color(0xFF4A3B22);
  static const _green = Color(0xFF006437);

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
              style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 15, color: _ink)),
          const Spacer(),
          Text('الجزء ${arabicDigits(juzOfPage(widget.page))} · ${arabicDigits(widget.page)}',
              style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 15, color: _ink)),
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
        color: Colors.white,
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
    const green = _TranslationPageViewState._green;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3EEE2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(children: [
        Text(surah.name,
            textDirection: TextDirection.rtl,
            style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 24, color: green)),
        Text('${surah.englishName} · ${surah.translation}',
            style: const TextStyle(fontFamily: 'Roboto', fontSize: 12, color: Colors.black54)),
        // Al-Fatiha : la basmala est le verset 1 ; At-Tawba : pas de basmala.
        if (surah.number != 1 && surah.number != 9)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 22, color: Colors.black87)),
          ),
      ]),
    );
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

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background ?? Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        onLongPress: onLongPress,
        onDoubleTap: onDoubleTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isPlaying)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Text('EN COURS',
                        style: TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: Color(0xFF7A5A12))),
                  ),
                ),
              // Translittération : numéro du verset dans une pastille au
              // début, texte et traduction alignés à côté.
              if (latin)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _AyahBadge(ayah),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(
                        arabic,
                        style: const TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 17.5,
                            height: 1.6,
                            fontStyle: FontStyle.italic,
                            color: Color(0xFF1B4D2E)),
                      ),
                      if (translation.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          translation,
                          style: const TextStyle(
                              fontFamily: kFontReading, fontSize: 17, height: 1.4, color: Colors.black87),
                        ),
                      ],
                    ]),
                  ),
                ])
              else ...[
                Text(
                  '$arabic ${arabicDigits(ayah)}',
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontFamily: 'UthmanicHafs', fontSize: 25, height: 1.9, color: Colors.black),
                ),
                if (translation.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '$ayah. $translation',
                    style: const TextStyle(
                        fontFamily: kFontReading, fontSize: 17, height: 1.4, color: Colors.black87),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Numéro du verset dans une pastille (mode translittération).
class _AyahBadge extends StatelessWidget {
  const _AyahBadge(this.ayah);
  final int ayah;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 3),
        constraints: const BoxConstraints(minWidth: 30),
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFF006437), width: 1.4),
        ),
        child: Text('$ayah',
            style: const TextStyle(
                fontFamily: 'Roboto', fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF006437))),
      );
}
