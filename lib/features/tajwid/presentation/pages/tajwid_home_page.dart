import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../data/tajwid_lessons.dart';
import '../tajwid_provider.dart';
import 'tajwid_lesson_page.dart';
import 'tajwid_surah_page.dart';
import '../../../../core/theme/palette.dart';

Color get tajwidRed => P.tone(const Color(0xFF8E2F3C));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Module Tajwid : les leçons dans l'ordre, et la lecture d'une sourate en couleurs.
class TajwidHomePage extends StatelessWidget {
  const TajwidHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<TajwidProvider>();
    final total = tajwidLessons.length;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF8E2F3C)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/tajwid.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Tajwid', style: _latin),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: tajwidRed, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                    child: Text('Les règles de récitation',
                        style: _latin.copyWith(
                            fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                  const Text('التجويد',
                      style: TextStyle(
                          fontFamily: 'UthmanicHafs', fontSize: 20, color: Color(0xFFF3E3B5))),
                ]),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: p.doneCount / total,
                    minHeight: 6,
                    color: const Color(0xFFE8C46A),
                    backgroundColor: Colors.white24,
                  ),
                ),
                const SizedBox(height: 8),
                Text('${p.doneCount} leçon${p.doneCount > 1 ? 's' : ''} sur $total · riwaya Hafs ʿan ʿĀsim',
                    style: _latin.copyWith(fontSize: 13, color: Colors.white70)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Material(
              color: P.card,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const _SurahPicker())),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: P.line),
                  ),
                  child: Row(children: [
                    Icon(Icons.palette_outlined, color: tajwidRed),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Lire une sourate en couleurs',
                              style: _latin.copyWith(
                                  fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
                          Text('Chaque règle a sa couleur ; touchez un passage coloré pour son nom',
                              style: _latin.copyWith(fontSize: 12, color: _muted)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ]),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
            child: Text('LEÇONS',
                style: _latin.copyWith(
                    fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: _muted)),
          ),
          for (var i = 0; i < total; i++)
            InkWell(
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => TajwidLessonPage(index: i))),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: P.line)),
                ),
                child: Row(children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6E7EA),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('${i + 1}',
                        style: _latin.copyWith(fontWeight: FontWeight.w700, color: tajwidRed)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tajwidLessons[i].title,
                            style: _latin.copyWith(
                                fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
                        Text(tajwidLessons[i].arabic,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(fontSize: 14, color: _muted)),
                      ],
                    ),
                  ),
                  Icon(
                    p.isDone(tajwidLessons[i].id)
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: p.isDone(tajwidLessons[i].id)
                        ? const Color(0xFF2E8A5C)
                        : Colors.black26,
                  ),
                ]),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'Le tajwid s\'apprend avant tout à l\'oreille, auprès d\'un maître. Ces leçons aident '
              'à comprendre et à réviser. Couleurs du texte : édition « quran-tajweed » d\'alquran.cloud.',
              style: _latin.copyWith(fontSize: 12, color: _muted, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _SurahPicker extends StatelessWidget {
  const _SurahPicker();

  @override
  Widget build(BuildContext context) {
    final surahs = sl<MushafRepository>().surahs;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), backgroundColor: P.moduleBar(const Color(0xFF8E2F3C)),
      foregroundColor: P.onBar,
      surfaceTintColor: Colors.transparent, title: const Text('Choisir une sourate', style: _latin)),
      body: ListView.builder(
        itemCount: surahs.length,
        itemBuilder: (_, i) {
          final s = surahs[i];
          return ListTile(
            leading: Text('${s.number}',
                style: _latin.copyWith(fontWeight: FontWeight.w700, color: tajwidRed)),
            title: Text(s.englishName, style: _latin),
            subtitle: Text('${s.ayahCount} versets', style: _latin.copyWith(fontSize: 12)),
            trailing: Text(s.name,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 18, color: tajwidRed)),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => TajwidSurahPage(surahNumber: s.number))),
          );
        },
      ),
    );
  }
}
