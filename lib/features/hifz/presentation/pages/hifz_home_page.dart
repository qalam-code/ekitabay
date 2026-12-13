import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/models/mushaf_models.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../hifz_provider.dart';
import '../../data/review_schedule.dart';
import 'hifz_quiz_page.dart';
import 'hifz_surah_page.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get _violet => P.tone(const Color(0xFF4B3B8F));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Module Mémorisation : progression globale, sourates en cours, toutes les sourates.
class HifzHomePage extends StatefulWidget {
  const HifzHomePage({super.key});

  @override
  State<HifzHomePage> createState() => _HifzHomePageState();
}

class _HifzHomePageState extends State<HifzHomePage> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => context.read<HifzProvider>().ensureText());
    ReviewSchedule.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HifzProvider>();
    final surahs = sl<MushafRepository>().surahs;
    final inProgress = surahs.where(h.started).toList();
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? surahs
        : surahs
            .where((s) =>
                s.englishName.toLowerCase().contains(q) ||
                s.name.contains(_query.trim()) ||
                '${s.number}' == q)
            .toList();

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF4B3B8F)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/hifz.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Mémorisation', style: _latin),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            padding: const EdgeInsets.all(18),
            decoration: PremiumBannerDecoration(color: const Color(0xFF4B3B8F), radius: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Mon apprentissage du Coran',
                    style: _latin.copyWith(
                        fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: h.memorizedTotal / 6236,
                    minHeight: 6,
                    color: const Color(0xFFE8C46A),
                    backgroundColor: Colors.white24,
                  ),
                ),
                const SizedBox(height: 8),
                Text('${h.memorizedTotal} versets mémorisés sur 6 236 · '
                    '${inProgress.length} sourate${inProgress.length > 1 ? 's' : ''} commencée${inProgress.length > 1 ? 's' : ''}',
                    style: _latin.copyWith(fontSize: 13, color: Colors.white70)),
              ],
            ),
          ),
          if (h.isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(
                  'Téléchargement du texte du Coran… ${(h.receivedBytes / 1048576).toStringAsFixed(1)} Mo',
                  style: _latin.copyWith(color: _muted)),
            ),
          if (h.errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(children: [
                Expanded(
                    child: Text(h.errorMessage!,
                        style: _latin.copyWith(color: Colors.red.shade700))),
                TextButton(onPressed: h.ensureText, child: const Text('Réessayer', style: _latin)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Rechercher une sourate (nom ou numéro)',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: P.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE6E0D2)),
                ),
              ),
            ),
          ),
          if (q.isEmpty)
            ListenableBuilder(
              listenable: ReviewSchedule.instance,
              builder: (context, _) {
                final today = DateTime.now();
                final memorized = [for (final s in surahs) if (h.memorizedIn(s) > 0) s.number];
                final due = ReviewSchedule.instance.due(memorized, today);
                if (due.isEmpty) return const SizedBox.shrink();
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _header('À réviser aujourd\'hui'),
                  for (final n in due.take(5)) _ReviewRow(surah: surahs[n - 1]),
                ]);
              },
            ),
          if (q.isEmpty && inProgress.isNotEmpty) ...[
            _header('En cours'),
            for (final s in inProgress) _SurahRow(surah: s),
          ],
          _header(q.isEmpty ? 'Toutes les sourates' : 'Résultats'),
          for (final s in filtered) _SurahRow(surah: s),
        ],
      ),
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
        child: SectionTitle(t.toUpperCase()),
      );
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({required this.surah});
  final MushafSurah surah;

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HifzProvider>();
    final done = h.memorizedIn(surah);
    return InkWell(
      onTap: h.isReady
          ? () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => HifzSurahPage(surahNumber: surah.number)))
          : null,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: P.line)),
        ),
        child: Row(children: [
          StarMedal(label: '${surah.number}', color: const Color(0xFF4B3B8F), size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(surah.englishName,
                    style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: done / surah.ayahCount,
                    minHeight: 4,
                    color: const Color(0xFF2E8A5C),
                    backgroundColor: P.line,
                  ),
                ),
                const SizedBox(height: 3),
                Text('$done / ${surah.ayahCount} versets',
                    style: _latin.copyWith(fontSize: 11, color: _muted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(surah.name,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 18, color: _violet)),
        ]),
      ),
    );
  }
}

/// Sourate à réviser : quiz (compte comme révision) ou « Révisée ».
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.surah});
  final MushafSurah surah;

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HifzProvider>();
    return PremiumTile(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      leading: StarMedal(label: '${surah.number}', color: const Color(0xFF4B3B8F), size: 40, gold: true),
      title: surah.englishName,
      subtitle: '${h.memorizedIn(surah)} versets mémorisés · révision espacée',
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (h.isReady && surah.ayahCount >= 3)
          IconButton(
            tooltip: 'Réviser avec un quiz',
            icon: Icon(Icons.quiz_outlined, color: _violet),
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => HifzQuizPage(surah: surah))),
          ),
        IconButton(
          tooltip: 'Révisée',
          icon: Icon(Icons.task_alt_rounded, color: P.gold),
          onPressed: () => ReviewSchedule.instance.reviewed(surah.number),
        ),
      ]),
      onTap: h.isReady
          ? () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => HifzSurahPage(surahNumber: surah.number)))
          : null,
    );
  }
}
