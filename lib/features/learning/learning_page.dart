import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/palette.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../injection_container.dart';
import '../adhkar/presentation/pages/adhkar_home_page.dart';
import '../arabic/presentation/pages/arabic_home_page.dart';
import '../fiqh/presentation/pages/fiqh_pages.dart';
import '../hadith/data/hadeethenc_repository.dart';
import '../hadith/presentation/pages/hadeethenc_pages.dart';
import '../hifz/data/review_schedule.dart';
import '../hifz/presentation/hifz_provider.dart';
import '../hifz/presentation/pages/hifz_home_page.dart';
import '../hifz/presentation/pages/hifz_quiz_page.dart';
import '../hifz/presentation/pages/hifz_surah_page.dart';
import '../mushaf/data/mushaf_repository.dart';
import '../tajwid/presentation/pages/tajwid_home_page.dart';
import '../usul/presentation/pages/usul_home_page.dart';
import '../wird/data/wird.dart';
import '../wird/data/wird_lessons.dart';
import '../wird/presentation/pages/wird_pages.dart';

const _green = Color(0xFF006437);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Avancement mesuré dans les modules, lu une fois à l'ouverture.
class _Stats {
  const _Stats({
    required this.fiqh,
    required this.tajwid,
    required this.arabic,
    required this.quiz,
    required this.manual,
  });
  final (int, int) fiqh, tajwid, arabic; // (validées, total)
  final Map<int, int> quiz;
  final Set<String> manual;
}

/// Une étape du parcours : ouvre un module ; validée automatiquement quand
/// c'est mesurable, sinon cochée par l'utilisateur.
class _Step {
  const _Step(this.id, this.title, this.hint, this.icon, this.open, {this.auto});
  final String id;
  final String title;
  final String hint;
  final IconData icon;
  final Widget Function() open;

  /// Avancement mesuré (0 à 1), ou null : étape à cocher soi-même.
  final double Function(BuildContext context, _Stats s)? auto;
}

class _Level {
  const _Level(this.title, this.subtitle, this.steps);
  final String title;
  final String subtitle;
  final List<_Step> steps;
}

/// Parcours d'apprentissage par niveau et tableau de progression.
class LearningPage extends StatefulWidget {
  const LearningPage({super.key});

  @override
  State<LearningPage> createState() => _LearningPageState();
}

class _LearningPageState extends State<LearningPage> {
  static const _manualKey = 'learning_manual_v1';
  late Future<_Stats> _stats = _load();
  int _level = 0;

  Future<(int, int)> _plan(String module) async {
    try {
      final p = await lessonPlan(module);
      return (p.done, p.total);
    } catch (_) {
      return (0, 0); // cours pas encore téléchargé
    }
  }

  Future<_Stats> _load() async {
    await HadeethEncRepository.instance.load();
    await ReviewSchedule.instance.load();
    final prefs = await SharedPreferences.getInstance();
    final r = await Future.wait([_plan('fiqh'), _plan('tajwid'), _plan('arabic')]);
    return _Stats(
      fiqh: r[0],
      tajwid: r[1],
      arabic: r[2],
      quiz: await HifzQuizScores.all(),
      manual: (prefs.getStringList(_manualKey) ?? const []).toSet(),
    );
  }

  Future<void> _toggle(_Stats s, String id) async {
    s.manual.contains(id) ? s.manual.remove(id) : s.manual.add(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_manualKey, s.manual.toList());
    setState(() {});
  }

  // --- Mesures ---------------------------------------------------------------

  static double _surahs(BuildContext c, Iterable<int> numbers) {
    final h = c.read<HifzProvider>();
    final surahs = sl<MushafRepository>().surahs;
    var done = 0, total = 0;
    for (final n in numbers) {
      done += h.memorizedIn(surahs[n - 1]);
      total += surahs[n - 1].ayahCount;
    }
    return total == 0 ? 0 : done / total;
  }

  static double _ratio((int, int) p, [int? goal]) {
    final target = goal == null ? p.$2 : math.min(goal, p.$2 == 0 ? goal : p.$2);
    return target == 0 ? 0 : (p.$1 / target).clamp(0.0, 1.0);
  }

  static double _hadiths(int goal) => (HadeethEncRepository.instance.totalRead / goal).clamp(0.0, 1.0);

  static int _bestStreak(BuildContext c) {
    final today = DateTime.now();
    return c.read<WirdProvider>().items.fold<int>(0, (m, w) => math.max(m, w.streak(today)));
  }

  static final _levels = <_Level>[
    _Level('Niveau 1 · Les bases', 'Lire, réciter correctement et connaître l\'essentiel', [
      _Step('alphabet', 'Apprendre l\'alphabet arabe', 'Lettres, voyelles et premiers mots',
          Icons.abc_rounded, () => const ArabicHomePage()),
      _Step('tajwid_start', 'Premières règles de tajwid', '5 leçons de tajwid validées',
          Icons.record_voice_over_rounded, () => const TajwidHomePage(),
          auto: (c, s) => _ratio(s.tajwid, 5)),
      _Step('fatiha', 'Mémoriser al-Fātiḥa', 'Les 7 versets', Icons.auto_stories_rounded,
          () => const HifzSurahPage(surahNumber: 1),
          auto: (c, s) => _surahs(c, const [1])),
      _Step('last3', 'Mémoriser les trois dernières sourates', 'Al-Ikhlāṣ, al-Falaq, an-Nās',
          Icons.psychology_alt_outlined, () => const HifzHomePage(),
          auto: (c, s) => _surahs(c, const [112, 113, 114])),
      _Step('fiqh_start', 'La purification et la prière', '3 leçons de fiqh validées',
          Icons.mosque_outlined, () => const FiqhHomePage(),
          auto: (c, s) => _ratio(s.fiqh, 3)),
      _Step('hadith5', 'Étudier 5 hadiths expliqués', 'Traduction, explication, enseignements',
          Icons.format_quote_rounded, () => const HecHomePage(),
          auto: (c, s) => _hadiths(5)),
      _Step('adhkar', 'Les invocations du matin et du soir', 'Ḥiṣn al-Muslim',
          Icons.wb_twilight_rounded, () => const AdhkarHomePage()),
    ]),
    _Level('Niveau 2 · Approfondir', 'Régularité, compréhension et mémorisation', [
      _Step('wird', 'Créer un wird quotidien', 'Une pratique régulière, avec rappel',
          Icons.event_repeat_rounded, () => const WirdHomePage(),
          auto: (c, s) => c.read<WirdProvider>().items.isEmpty ? 0 : 1),
      _Step('juz_amma_part', 'Mémoriser de ad-Ḍuḥā à an-Nās', 'Sourates 93 à 114',
          Icons.psychology_alt_outlined, () => const HifzHomePage(),
          auto: (c, s) => _surahs(c, [for (var n = 93; n <= 114; n++) n])),
      _Step('tajwid_all', 'Terminer le cours de tajwid', 'Toutes les leçons validées',
          Icons.record_voice_over_rounded, () => const TajwidHomePage(),
          auto: (c, s) => _ratio(s.tajwid)),
      _Step('fiqh_all', 'Terminer le cours de fiqh', 'Les piliers de l\'islam',
          Icons.mosque_outlined, () => const FiqhHomePage(),
          auto: (c, s) => _ratio(s.fiqh)),
      _Step('arabic10', 'Grammaire arabe : 10 leçons', 'Naḥw et ṣarf',
          Icons.translate_rounded, () => const ArabicHomePage(),
          auto: (c, s) => _ratio(s.arabic, 10)),
      _Step('hadith30', 'Étudier 30 hadiths expliqués', 'Parcours thématiques',
          Icons.format_quote_rounded, () => const HecHomePage(),
          auto: (c, s) => _hadiths(30)),
      _Step('usul', 'Lire un texte de Uṣūl', 'Les fondements de la croyance',
          Icons.menu_book_rounded, () => const UsulHomePage()),
    ]),
    _Level('Niveau 3 · Avancé', 'Mémorisation solide et constance', [
      _Step('juz_amma', 'Mémoriser tout le Juzʾ ʿAmma', 'Sourates 78 à 114',
          Icons.psychology_alt_outlined, () => const HifzHomePage(),
          auto: (c, s) => _surahs(c, [for (var n = 78; n <= 114; n++) n])),
      _Step('mulk', 'Mémoriser al-Mulk', 'Sourate 67', Icons.auto_stories_rounded,
          () => const HifzSurahPage(surahNumber: 67),
          auto: (c, s) => _surahs(c, const [67])),
      _Step('quiz10', 'Réussir le quiz de 10 sourates', 'Au moins 80 % à chaque quiz',
          Icons.quiz_outlined, () => const HifzHomePage(),
          auto: (c, s) => (s.quiz.values.where((v) => v >= 80).length / 10).clamp(0.0, 1.0)),
      _Step('arabic_all', 'Terminer le cours d\'arabe', 'Toutes les leçons validées',
          Icons.translate_rounded, () => const ArabicHomePage(),
          auto: (c, s) => _ratio(s.arabic)),
      _Step('hadith100', 'Étudier 100 hadiths expliqués', 'Tous les thèmes',
          Icons.format_quote_rounded, () => const HecHomePage(),
          auto: (c, s) => _hadiths(100)),
      _Step('streak30', 'Tenir un wird 30 jours de suite', 'La constance avant la quantité',
          Icons.local_fire_department_outlined, () => const WirdHomePage(),
          auto: (c, s) => (_bestStreak(c) / 30).clamp(0.0, 1.0)),
    ]),
  ];

  double _progress(BuildContext c, _Step st, _Stats s) =>
      st.auto != null ? st.auto!(c, s) : (s.manual.contains(st.id) ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    context.watch<HifzProvider>();
    context.watch<WirdProvider>();
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Apprendre'),
      body: FutureBuilder<_Stats>(
        future: _stats,
        builder: (context, snap) {
          final s = snap.data;
          if (s == null) return const Center(child: CircularProgressIndicator());
          final level = _levels[_level];
          final done = level.steps.where((st) => _progress(context, st, s) >= 1).length;
          return RefreshIndicator(
            onRefresh: () async => setState(() => _stats = _load()),
            child: ListView(padding: const EdgeInsets.only(bottom: 28), children: [
              PremiumHero(
                color: _green,
                medal: '${_level + 1}',
                kicker: 'Mon parcours',
                title: '${level.title.split(' · ').last} : $done étape${done > 1 ? 's' : ''} sur ${level.steps.length}',
                overlap: 34,
              ),
              OverlapCard(overlap: 34, child: _Dashboard(stats: s)),
              Transform.translate(
                offset: const Offset(0, -20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(
                    height: 50,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      children: [
                        GoldChoices<int>(
                          values: const [0, 1, 2],
                          selected: _level,
                          label: (i) => 'Niveau ${i + 1}',
                          onSelected: (i) => setState(() => _level = i),
                        ),
                      ],
                    ),
                  ),
                  SectionTitle(level.title.toUpperCase(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 2)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Text(level.subtitle, style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
                  ),
                  for (var i = 0; i < level.steps.length; i++) _stepTile(context, i, level.steps[i], s),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }

  Widget _stepTile(BuildContext context, int i, _Step st, _Stats s) {
    final p = _progress(context, st, s);
    final ok = p >= 1;
    return PremiumTile(
      selected: ok,
      leading: StarMedal(label: '${i + 1}', color: _green, size: 40, done: ok),
      title: st.title,
      subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(st.hint, style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
        if (st.auto != null && !ok) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(value: p, minHeight: 3),
          ),
        ],
      ]),
      trailing: st.auto == null
          ? IconButton(
              tooltip: ok ? 'Marquer comme à faire' : 'Marquer comme fait',
              icon: GoldCheck(ok),
              onPressed: () => _toggle(s, st.id),
            )
          : Icon(Icons.chevron_right_rounded, color: P.gold),
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => st.open()));
        if (mounted) setState(() => _stats = _load());
      },
    );
  }
}

/// Tableau de progression : chiffres clés et semaine du wird.
class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.stats});
  final _Stats stats;

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HifzProvider>();
    final wirds = context.watch<WirdProvider>().items;
    final surahs = sl<MushafRepository>().surahs;
    final today = DateTime.now();
    final memorized = [for (final s in surahs) if (h.memorizedIn(s) > 0) s.number];
    final due = ReviewSchedule.instance.due(memorized, today).length;
    final lessons = stats.fiqh.$1 + stats.tajwid.$1 + stats.arabic.$1;
    final quizzes = stats.quiz.values;
    final quizAvg = quizzes.isEmpty ? null : (quizzes.reduce((a, b) => a + b) / quizzes.length).round();

    // Semaine du wird : jours où tout ce qui était prévu a été fait.
    final monday = DateTime(today.year, today.month, today.day).subtract(Duration(days: today.weekday - 1));
    var fullDays = 0, plannedDays = 0;
    for (var i = 0; i < today.weekday; i++) {
      final d = monday.add(Duration(days: i));
      final dueThen = wirds.where((w) => w.isDue(d)).toList();
      if (dueThen.isEmpty) continue;
      plannedDays++;
      if (dueThen.every((w) => w.isDone(d))) fullDays++;
    }

    Widget tile(IconData icon, String value, String label, Color color) => Expanded(
          child: Column(children: [
            Icon(icon, color: P.tone(color), size: 22),
            const SizedBox(height: 4),
            Text(value, style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: P.ink)),
            Text(label,
                textAlign: TextAlign.center,
                style: _latin.copyWith(fontSize: 11, height: 1.25, color: P.muted)),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('MA PROGRESSION', padding: EdgeInsets.only(bottom: 12)),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        tile(Icons.psychology_alt_outlined, '${h.memorizedTotal}', 'versets\nmémorisés', const Color(0xFF4B3B8F)),
        tile(Icons.replay_rounded, '$due', 'sourates\nà réviser', const Color(0xFF4B3B8F)),
        tile(Icons.format_quote_rounded, '${HadeethEncRepository.instance.totalRead}', 'hadiths\nétudiés',
            const Color(0xFF1F4E79)),
      ]),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        tile(Icons.school_outlined, '$lessons', 'leçons\nvalidées', const Color(0xFF2F5D62)),
        tile(Icons.quiz_outlined, quizAvg == null ? '—' : '$quizAvg %', 'moyenne\ndes quiz', const Color(0xFF8E2F3C)),
        tile(Icons.event_repeat_rounded, plannedDays == 0 ? '—' : '$fullDays/$plannedDays', 'jours de wird\ncette semaine',
            const Color(0xFF6B3E75)),
      ]),
    ]);
  }
}
