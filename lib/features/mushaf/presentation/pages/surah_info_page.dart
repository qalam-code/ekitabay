import 'package:flutter/material.dart';

import '../../../../core/errors/user_message.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';
import '../../../../injection_container.dart';
import '../../data/juz.dart';
import '../../data/mushaf_repository.dart';
import '../../data/models/mushaf_models.dart';
import '../../data/quranenc_repository.dart';
import 'mushaf_reader_page.dart';

const _green = Color(0xFF006437);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Présentation d'une sourate : informations, objectifs et explication
/// abrégée verset par verset (QuranEnc.com, sans modification).
class SurahInfoPage extends StatefulWidget {
  const SurahInfoPage({super.key, required this.surah});
  final MushafSurah surah;

  @override
  State<SurahInfoPage> createState() => _SurahInfoPageState();
}

class _SurahInfoPageState extends State<SurahInfoPage> {
  final _repo = QuranEncRepository.instance;
  late Future<String?> _goals = _repo.objectives(widget.surah.number);
  late Future<List<MukhtasarVerse>> _verses = _repo.surah(widget.surah.number);

  void _reload() => setState(() {
        _goals = _repo.objectives(widget.surah.number);
        _verses = _repo.surah(widget.surah.number);
      });

  @override
  Widget build(BuildContext context) {
    final s = widget.surah;
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Présentation de la sourate'),
      body: FutureBuilder<List<MukhtasarVerse>>(
        future: _verses,
        builder: (context, snap) {
          final verses = snap.data;
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: PremiumHero(
                color: _green,
                medal: '${s.number}',
                kicker: 'Sourate ${s.number}',
                title: s.englishName,
                arabic: s.name,
                overlap: 34,
              ),
            ),
            SliverToBoxAdapter(
              child: OverlapCard(
                overlap: 34,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _Fact(Icons.place_outlined, s.revelationType),
                    _Fact(Icons.format_list_numbered_rounded, '${s.ayahCount} versets'),
                    _Fact(Icons.menu_book_outlined, 'Page ${sl<MushafRepository>().startPageOf(s)}'),
                    _Fact(Icons.bookmark_outline_rounded, 'Juzʾ ${juzOfPage(sl<MushafRepository>().startPageOf(s))}'),
                  ]),
                  const SizedBox(height: 12),
                  GoldButton(
                    icon: Icons.auto_stories_rounded,
                    label: 'Lire dans le Mushaf',
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => MushafReaderPage(initialPage: s.startPage, startSerial: s.firstSerial))),
                  ),
                ]),
              ),
            ),
            SliverToBoxAdapter(
              child: Transform.translate(
                offset: const Offset(0, -20),
                child: FutureBuilder<String?>(
                  future: _goals,
                  builder: (context, g) {
                    final text = g.data;
                    if (text == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                        decoration: BoxDecoration(
                          color: P.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: P.gold, width: 1),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          const SectionTitle('OBJECTIFS DE LA SOURATE', padding: EdgeInsets.only(bottom: 8)),
                          Text(text, style: _latin.copyWith(fontSize: 15, height: 1.55, color: P.ink)),
                        ]),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: SectionTitle('EXPLICATION ABRÉGÉE, VERSET PAR VERSET'),
              ),
            ),
            if (snap.hasError)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(children: [
                    Icon(Icons.wifi_off_rounded, color: P.gold, size: 34),
                    const SizedBox(height: 8),
                    Text(userMessage(snap.error!, fallback: 'L\'explication n\'a pas pu être chargée. Réessayez.'),
                        textAlign: TextAlign.center, style: _latin.copyWith(color: P.ink)),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Réessayer', style: _latin),
                    ),
                  ]),
                ),
              )
            else if (verses == null)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                sliver: SliverList.builder(
                  itemCount: verses.length,
                  itemBuilder: (context, i) => _VerseCard(verse: verses[i]),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                child: Column(children: [
                  const Ornament(),
                  const SizedBox(height: 10),
                  Text(
                    'Source : ${QuranEncRepository.sourceLabel}. Contenu repris sans modification. '
                    'Téléchargé à la première lecture, puis gardé sur le téléphone.',
                    textAlign: TextAlign.center,
                    style: _latin.copyWith(fontSize: 11.5, height: 1.45, color: P.muted),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: P.tone(_green).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: P.goldLine, width: 0.8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: P.tone(_green)),
          const SizedBox(width: 6),
          Text(text, style: _latin.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: P.ink)),
        ]),
      );
}

class _VerseCard extends StatelessWidget {
  const _VerseCard({required this.verse});
  final MukhtasarVerse verse;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: P.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: P.goldLine, width: 0.8),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            StarMedal(label: '${verse.ayah}', color: _green, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(verse.arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 21, height: 1.8, color: P.arabic)),
            ),
          ]),
          const SizedBox(height: 8),
          SelectableText(verse.explanation, style: _latin.copyWith(fontSize: 14.5, height: 1.55, color: P.ink)),
          if (verse.footnotes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(verse.footnotes,
                style: _latin.copyWith(fontSize: 12.5, height: 1.45, fontStyle: FontStyle.italic, color: P.muted)),
          ],
        ]),
      );
}
