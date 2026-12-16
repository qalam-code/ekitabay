import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/palette.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../injection_container.dart';
import '../adhkar/presentation/pages/adhkar_category_page.dart';
import '../arabic/presentation/pages/arabic_grammar_pages.dart';
import '../arabic/presentation/pages/arabic_home_page.dart';
import '../fiqh/presentation/pages/fiqh_pages.dart';
import '../tajwid/presentation/pages/tajwid_home_page.dart';
import '../hadith/data/hadeethenc_repository.dart';
import '../hadith/presentation/pages/hadeethenc_pages.dart';
import '../hifz/data/review_schedule.dart';
import '../hifz/presentation/hifz_provider.dart';
import '../hifz/presentation/pages/hifz_quiz_page.dart';
import '../hifz/presentation/pages/hifz_surah_page.dart';
import '../mushaf/data/mushaf_repository.dart';
import '../usul/data/usul_progress.dart';
import '../usul/data/usul_repository.dart';
import '../usul/presentation/pages/usul_book_page.dart';
import '../usul/presentation/pages/usul_exercise_page.dart';
import '../usul/presentation/pages/usul_reader_page.dart';
import '../usul/presentation/usul_provider.dart';
import '../wird/data/wird.dart';
import '../wird/data/wird_lessons.dart';
import '../wird/presentation/pages/wird_pages.dart';
import '../../core/review/review_store.dart';
import '../review/review_count.dart';
import '../review/review_page.dart';

const _green = Color(0xFF006437);
const _latin = TextStyle(fontFamily: 'Roboto');
const _manualKey = 'learning_manual_v1';

/// Un élément précis à apprendre : une leçon, une sourate, un chapitre, un hadith…
class _Item {
  const _Item({
    required this.title,
    this.subtitle = '',
    this.done = false,
    this.progress,
    this.open,
    this.exercise,
    this.manualId,
  });

  final String title;
  final String subtitle;
  final bool done;

  /// Avancement partiel (0 à 1), affiché tant que l'élément n'est pas fait.
  final double? progress;
  final Widget Function()? open;

  /// Exercice qui valide l'élément.
  final Widget Function()? exercise;

  /// Élément à cocher soi-même (rien ne permet de le mesurer).
  final String? manualId;
}

/// Une étape d'un niveau : ce qu'il faut apprendre, élément par élément.
class _Step {
  const _Step(this.title, this.goal, this.icon, this.items);
  final String title;

  /// Ce qui valide l'étape, en une phrase.
  final String goal;
  final IconData icon;
  final Future<List<_Item>> Function(BuildContext context, _Ctx ctx) items;
}

class _Level {
  const _Level(this.title, this.subtitle, this.steps);
  final String title;
  final String subtitle;
  final List<_Step> steps;
}

/// Données partagées le temps d'un affichage (cours, cases cochées…).
class _Ctx {
  _Ctx(this.manual);
  final Set<String> manual;
  final Map<String, Future<LessonPlan?>> _plans = {};

  Future<LessonPlan?> plan(String module) => _plans[module] ??= () async {
        try {
          return await lessonPlan(module);
        } catch (_) {
          return null; // cours pas encore téléchargé ou hors ligne
        }
      }();
}

// --- Fabriques d'éléments ------------------------------------------------------

/// Leçons [from] à [to] (incluses, à partir de 1) d'un cours ; [to] null = jusqu'à la fin.
_Step _lessons(String title, String module, int from, int? to, IconData icon, Widget Function() home) =>
    _Step(title, 'Chaque leçon validée (exercice réussi ou leçon marquée apprise)', icon, (c, ctx) async {
      final p = await ctx.plan(module);
      if (p == null) {
        return [
          _Item(
            title: 'Ouvrir le cours pour le télécharger',
            subtitle: 'Une connexion est nécessaire la première fois',
            open: home,
          ),
        ];
      }
      final last = math.min(to ?? p.total, p.total);
      return [
        for (var i = from - 1; i < last; i++)
          _Item(
            title: 'Leçon ${i + 1} · ${p.titleOf(i)}',
            subtitle: i < p.ok.length && p.ok[i] ? 'Validée' : (p.quiz != null ? 'À lire, puis exercice' : 'À étudier'),
            done: i < p.ok.length && p.ok[i],
            open: () => p.page(i),
            exercise: p.quiz == null ? null : () => p.quiz!(i),
          ),
      ];
    });

/// Sourates à mémoriser (validées quand tous les versets sont mémorisés).
_Step _surahs(String title, List<int> numbers) =>
    _Step(title, 'Tous les versets mémorisés ; le quiz aide à réviser', Icons.psychology_alt_outlined,
        (c, ctx) async {
      final h = c.read<HifzProvider>();
      final surahs = sl<MushafRepository>().surahs;
      return [
        for (final n in numbers)
          () {
            final s = surahs[n - 1];
            final m = h.memorizedIn(s);
            return _Item(
              title: 'Sourate $n · ${s.englishName}',
              subtitle: '$m / ${s.ayahCount} versets mémorisés',
              done: m >= s.ayahCount,
              progress: m / s.ayahCount,
              open: () => HifzSurahPage(surahNumber: n),
              exercise: h.isReady && s.ayahCount >= 3 ? () => HifzQuizPage(surah: s) : null,
            );
          }(),
      ];
    });

/// Les [count] premiers hadiths expliqués d'un thème de HadeethEnc.
_Step _hadiths(String title, String categoryId, String theme, int count) =>
    _Step(title, 'Chaque hadith étudié (bouton « J\'ai étudié ce hadith »)', Icons.format_quote_rounded,
        (c, ctx) async {
      final repo = HadeethEncRepository.instance;
      await repo.load();
      try {
        final page = await repo.list(categoryId, 1, perPage: count);
        final items = page.items.take(count).toList();
        final read = repo.readIds ?? const <String>{};
        return [
          for (var i = 0; i < items.length; i++)
            _Item(
              title: items[i].title,
              subtitle: read.contains(items[i].id) ? 'Étudié' : 'À étudier',
              done: read.contains(items[i].id),
              open: () => HecHadithPage(items: items, index: i, title: theme, categoryIds: [categoryId]),
            ),
        ];
      } catch (_) {
        return [
          _Item(
            title: 'Connexion nécessaire pour charger ces hadiths',
            subtitle: 'Ils restent ensuite sur le téléphone',
            open: () => const HecHomePage(),
          ),
        ];
      }
    });

/// Un texte de Usul, chapitre par chapitre, validé par l'exercice de chaque chapitre.
_Step _usul(String title, String textId) => _Step(
        title, 'Chaque chapitre lu, puis validé par son exercice (${UsulProgress.passScore} % minimum)',
        Icons.account_balance_outlined, (c, ctx) async {
      final text = usulTexts.firstWhere((t) => t.id == textId);
      final p = c.read<UsulProvider>();
      final prog = UsulProgress.instance;
      await prog.load();
      final lang = p.langFor(text);
      var sections = p.sections(text, lang);
      if (sections == null && await p.repository.isDownloaded(text, lang)) {
        await p.load(text, lang);
        sections = p.sections(text, lang);
      }
      if (sections == null) {
        return [
          _Item(
            title: 'Télécharger « ${text.title} »',
            subtitle: 'Une seule fois ; le texte reste ensuite sur le téléphone',
            open: () => UsulBookPage(text: text),
          ),
        ];
      }
      final all = sections;
      return [
        for (var i = 0; i < all.length; i++)
          _Item(
            title: all[i].title.trim().isEmpty ? '${text.title} (${i + 1})' : all[i].title.trim(),
            subtitle: prog.isValidated(textId, lang, i)
                ? 'Validé · ${prog.score(textId, lang, i)} %'
                : prog.score(textId, lang, i) != null
                    ? 'Exercice : ${prog.score(textId, lang, i)} % · à refaire'
                    : prog.isRead(textId, lang, i)
                        ? 'Lu · exercice à faire'
                        : 'À lire, puis exercice',
            done: prog.isValidated(textId, lang, i),
            open: () => UsulReaderPage(text: text, lang: lang, initialSection: i),
            exercise: () => UsulExercisePage(text: text, lang: lang, sections: all, section: i),
          ),
      ];
    });

/// Éléments à cocher soi-même.
_Step _manual(String title, String goal, IconData icon, List<(String, String, String, Widget Function())> items) =>
    _Step(title, goal, icon, (c, ctx) async => [
          for (final (id, t, sub, open) in items)
            _Item(title: t, subtitle: sub, done: ctx.manual.contains(id), open: open, manualId: id),
        ]);

final _levels = <_Level>[
  _Level('Niveau 1 · Les bases', 'Lire l\'arabe, réciter correctement et connaître l\'essentiel', [
    _manual('Lire l\'arabe', 'Chaque partie étudiée, puis cochée', Icons.abc_rounded, [
      ('ar_alpha', 'L\'alphabet', 'Les 28 lettres et leurs formes', () => const AlphabetPage()),
      ('ar_signs', 'Les voyelles et les signes', 'Fatḥa, kasra, ḍamma, sukûn, shadda, tanwîn', () => const SignsPage()),
      ('ar_quiz', 'Exercice : reconnaître les lettres', 'Jusqu\'à les reconnaître sans hésiter', () => const LetterQuizPage()),
      ('ar_words', 'Lire ses premiers mots', '28 mots courants', () => const WordsPage()),
    ]),
    _lessons('Tajwid : les premières règles', 'tajwid', 1, 5, Icons.record_voice_over_rounded,
        () => const TajwidHomePage()),
    _surahs('Mémoriser al-Fātiḥa et les trois dernières sourates', const [1, 112, 113, 114]),
    _lessons('Fiqh : la purification et la prière', 'fiqh', 1, 3, Icons.mosque_outlined, () => const FiqhHomePage()),
    _usul('Usul : Les trois fondements', 'thalatha'),
    _hadiths('Hadiths : les mérites du Coran', '12', 'Les mérites du Coran', 5),
    _manual('Les invocations du matin et du soir', 'Apprises et récitées chaque jour', Icons.wb_twilight_rounded, [
      ('adhkar_1', 'Invocations du matin et du soir', 'Ḥiṣn al-Muslim', () => const AdhkarCategoryPage(categoryId: 1)),
    ]),
  ]),
  _Level('Niveau 2 · Approfondir', 'Régularité, compréhension et mémorisation', [
    _Step('Un wird quotidien', 'Un wird créé et suivi', Icons.event_repeat_rounded, (c, ctx) async {
      final items = c.read<WirdProvider>().items;
      return [
        _Item(
          title: 'Créer un wird quotidien',
          subtitle: items.isEmpty ? 'Lecture, mémorisation, hadith ou leçon, avec rappel' : '${items.length} wird(s) créé(s)',
          done: items.isNotEmpty,
          open: () => const WirdHomePage(),
        ),
      ];
    }),
    _surahs('Mémoriser de ad-Ḍuḥā à an-Nās', [for (var n = 93; n <= 114; n++) if (![112, 113, 114].contains(n)) n]),
    _lessons('Tajwid : la suite du cours', 'tajwid', 6, null, Icons.record_voice_over_rounded, () => const TajwidHomePage()),
    _lessons('Fiqh : les piliers de l\'islam', 'fiqh', 4, null, Icons.mosque_outlined, () => const FiqhHomePage()),
    _lessons('Arabe : grammaire, leçons 1 à 10', 'arabic', 1, 10, Icons.translate_rounded, () => const ArabicLessonsPage()),
    _usul('Usul : Les quatre règles', 'qawaid'),
    _hadiths('Hadiths : le dogme', '3', 'Le dogme', 15),
  ]),
  _Level('Niveau 3 · Avancé', 'Mémorisation solide, croyance approfondie, constance', [
    _surahs('Mémoriser de an-Nabaʾ à al-Layl', [for (var n = 78; n <= 92; n++) n]),
    _surahs('Mémoriser al-Mulk', const [67]),
    _lessons('Arabe : grammaire, de la leçon 11 à la fin', 'arabic', 11, null, Icons.translate_rounded,
        () => const ArabicLessonsPage()),
    _usul('Usul : Le livre du monothéisme', 'tawhid'),
    _hadiths('Hadiths : les vertus et les convenances', '5', 'Les vertus et les convenances', 30),
    _Step('Tenir un wird 30 jours de suite', 'Une série de 30 jours', Icons.local_fire_department_outlined,
        (c, ctx) async {
      final today = DateTime.now();
      final best = c.read<WirdProvider>().items.fold<int>(0, (m, w) => math.max(m, w.streak(today)));
      return [
        _Item(
          title: 'Série actuelle : $best jour${best > 1 ? 's' : ''}',
          subtitle: 'Objectif : 30 jours sans interruption',
          done: best >= 30,
          progress: (best / 30).clamp(0.0, 1.0),
          open: () => const WirdHomePage(),
        ),
      ];
    }),
  ]),
];

// --- Écrans -----------------------------------------------------------------------

/// Parcours d'apprentissage par niveau et tableau de progression.
class LearningPage extends StatefulWidget {
  const LearningPage({super.key});

  @override
  State<LearningPage> createState() => _LearningPageState();
}

class _LearningPageState extends State<LearningPage> {
  int _level = 0;
  late Future<List<List<_Item>>> _items = _load();

  Future<List<List<_Item>>> _load() async {
    await HadeethEncRepository.instance.load();
    await ReviewSchedule.instance.load();
    await UsulProgress.instance.load();
    final prefs = await SharedPreferences.getInstance();
    final ctx = _Ctx((prefs.getStringList(_manualKey) ?? const []).toSet());
    if (!mounted) return const [];
    return Future.wait([for (final s in _levels[_level].steps) s.items(context, ctx)]);
  }

  void _reload() => setState(() => _items = _load());

  @override
  Widget build(BuildContext context) {
    context.watch<HifzProvider>();
    context.watch<WirdProvider>();
    final level = _levels[_level];
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Apprendre'),
      body: FutureBuilder<List<List<_Item>>>(
        future: _items,
        builder: (context, snap) {
          final items = snap.data;
          final doneSteps = items == null
              ? 0
              : items.where((l) => l.isNotEmpty && l.every((i) => i.done)).length;
          return ListView(padding: const EdgeInsets.only(bottom: 28), children: [
            PremiumHero(
              color: _green,
              medal: '${_level + 1}',
              kicker: 'Mon parcours',
              title: items == null
                  ? level.title.split(' · ').last
                  : '${level.title.split(' · ').last} : $doneSteps étape${doneSteps > 1 ? 's' : ''} sur ${level.steps.length}',
              overlap: 34,
            ),
            const OverlapCard(overlap: 34, child: _Dashboard()),
            Transform.translate(
              offset: const Offset(0, -20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const _ReviewsEntry(),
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
                        onSelected: (i) => setState(() {
                          _level = i;
                          _items = _load();
                        }),
                      ),
                    ],
                  ),
                ),
                SectionTitle(level.title.toUpperCase(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 2)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Text(level.subtitle, style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
                ),
                if (items == null)
                  const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
                else
                  for (var i = 0; i < level.steps.length && i < items.length; i++)
                    _StepTile(index: i, step: level.steps[i], items: items[i], onReturn: _reload, level: level),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

/// « Mes révisions » : aujourd'hui, demain, et l'accès au calendrier.
class _ReviewsEntry extends StatelessWidget {
  const _ReviewsEntry();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([ReviewStore.instance, ReviewSchedule.instance]),
        builder: (context, _) {
          final today = reviewsDueCount();
          final now = DateTime.now();
          final tomorrow = DateTime(now.year, now.month, now.day + 1);
          final next = ReviewStore.instance.plannedOn(tomorrow).length + hifzPlannedOn(tomorrow).length;
          return PremiumTile(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            leading: Icon(Icons.event_repeat_rounded, color: P.gold, size: 28),
            title: 'Mes révisions',
            subtitle: today > 0
                ? '$today à faire aujourd\'hui${next > 0 ? ' · $next demain' : ''}'
                : next > 0
                    ? 'Rien aujourd\'hui · $next demain'
                    : 'Le programme des 7 prochains jours et les réglages',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (today > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: P.gold, borderRadius: BorderRadius.circular(12)),
                  child: Text('$today',
                      style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              Icon(Icons.chevron_right_rounded, color: P.gold),
            ]),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewPage())),
          );
        },
      );
}

/// Une étape dans la liste du niveau : ses éléments en aperçu et l'avancement.
class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.index,
    required this.step,
    required this.items,
    required this.onReturn,
    required this.level,
  });
  final int index;
  final _Step step;
  final List<_Item> items;
  final VoidCallback onReturn;
  final _Level level;

  @override
  Widget build(BuildContext context) {
    final done = items.where((i) => i.done).length;
    final ok = items.isNotEmpty && done == items.length;
    final preview = items.take(3).map((i) => i.title).join(' · ');
    return PremiumTile(
      selected: ok,
      leading: StarMedal(label: '${index + 1}', color: _green, size: 40, done: ok),
      title: step.title,
      subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          items.length > 3 ? '$preview · …' : preview,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _latin.copyWith(fontSize: 12, height: 1.35, color: P.muted),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(value: items.isEmpty ? 0 : done / items.length, minHeight: 3),
            ),
          ),
          const SizedBox(width: 8),
          Text('$done / ${items.length}', style: _latin.copyWith(fontSize: 11.5, color: P.muted)),
        ]),
      ]),
      trailing: Icon(Icons.chevron_right_rounded, color: P.gold),
      onTap: () async {
        await Navigator.push(
            context, MaterialPageRoute(builder: (_) => _StepPage(level: level, index: index)));
        onReturn();
      },
    );
  }
}

/// Une étape : la liste précise de ce qu'il faut apprendre et valider.
class _StepPage extends StatefulWidget {
  const _StepPage({required this.level, required this.index});
  final _Level level;
  final int index;

  @override
  State<_StepPage> createState() => _StepPageState();
}

class _StepPageState extends State<_StepPage> {
  late Future<List<_Item>> _items = _load();
  _Ctx? _ctx;

  _Step get _step => widget.level.steps[widget.index];

  Future<List<_Item>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _ctx = _Ctx((prefs.getStringList(_manualKey) ?? const []).toSet());
    if (!mounted) return const [];
    return _step.items(context, _ctx!);
  }

  Future<void> _go(Widget Function() page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page()));
    if (mounted) setState(() => _items = _load());
  }

  Future<void> _toggle(String id) async {
    final m = _ctx!.manual;
    m.contains(id) ? m.remove(id) : m.add(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_manualKey, m.toList());
    setState(() => _items = _load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar(widget.level.title.split(' · ').first),
      body: FutureBuilder<List<_Item>>(
        future: _items,
        builder: (context, snap) {
          final items = snap.data;
          final done = items?.where((i) => i.done).length ?? 0;
          return ListView(padding: const EdgeInsets.only(bottom: 28), children: [
            PremiumHero(
              color: _green,
              medal: '${widget.index + 1}',
              kicker: '${widget.level.title} · étape ${widget.index + 1}',
              title: _step.title,
              overlap: 30,
            ),
            OverlapCard(
              overlap: 30,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(Icons.flag_rounded, color: P.gold, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Pour valider : ${_step.goal.toLowerCase()}.',
                        style: _latin.copyWith(fontSize: 13.5, height: 1.4, color: P.ink)),
                  ),
                ]),
                if (items != null) ...[
                  const SizedBox(height: 10),
                  ReadingProgress(index: done - 1, total: items.length, prefix: 'Validés'),
                ],
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SectionTitle(
                    items == null ? 'À APPRENDRE' : 'À APPRENDRE · ${items.length} ÉLÉMENT${items.length > 1 ? 'S' : ''}',
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10)),
                if (items == null)
                  const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
                else
                  for (var i = 0; i < items.length; i++) _itemTile(i, items[i]),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  Widget _itemTile(int i, _Item it) {
    return PremiumTile(
      selected: it.done,
      leading: StarMedal(label: '${i + 1}', color: _green, size: 36, done: it.done),
      title: it.title,
      subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (it.subtitle.isNotEmpty)
          Text(it.subtitle,
              style: _latin.copyWith(fontSize: 12, color: it.done ? const Color(0xFF2E8A5C) : P.muted)),
        if (!it.done && it.progress != null && it.progress! > 0) ...[
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(value: it.progress, minHeight: 3),
          ),
        ],
      ]),
      trailing: it.manualId != null
          ? IconButton(
              tooltip: it.done ? 'Marquer comme à faire' : 'Marquer comme appris',
              icon: GoldCheck(it.done),
              onPressed: () => _toggle(it.manualId!),
            )
          : it.exercise != null
              ? TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: P.tone(_green), visualDensity: VisualDensity.compact),
                  onPressed: () => _go(it.exercise!),
                  icon: const Icon(Icons.quiz_outlined, size: 18),
                  label: const Text('Exercice', style: _latin),
                )
              : Icon(Icons.chevron_right_rounded, color: P.gold),
      onTap: it.open == null ? null : () => _go(it.open!),
    );
  }
}

/// Tableau de progression : chiffres clés et semaine du wird.
class _Dashboard extends StatelessWidget {
  const _Dashboard();

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HifzProvider>();
    final wirds = context.watch<WirdProvider>().items;
    final surahs = sl<MushafRepository>().surahs;
    final today = DateTime.now();
    final memorized = [for (final s in surahs) if (h.memorizedIn(s) > 0) s.number];
    final due = ReviewSchedule.instance.due(memorized, today).length;
    final usul = UsulProgress.instance;
    var usulDone = 0;
    for (final t in usulTexts) {
      for (final l in UsulLang.values) {
        usulDone += usul.validatedCount(t.id, l);
      }
    }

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
                textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 11, height: 1.25, color: P.muted)),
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
        tile(Icons.account_balance_outlined, '$usulDone', 'chapitres de\nUsul validés', const Color(0xFF3A4A6B)),
        FutureBuilder<Map<int, int>>(
          future: HifzQuizScores.all(),
          builder: (context, s) {
            final v = s.data?.values ?? const <int>[];
            final avg = v.isEmpty ? null : (v.reduce((a, b) => a + b) / v.length).round();
            return tile(Icons.quiz_outlined, avg == null ? '—' : '$avg %', 'moyenne\ndes quiz', const Color(0xFF8E2F3C));
          },
        ),
        tile(Icons.event_repeat_rounded, plannedDays == 0 ? '—' : '$fullDays/$plannedDays',
            'jours de wird\ncette semaine', const Color(0xFF6B3E75)),
      ]),
    ]);
  }
}
