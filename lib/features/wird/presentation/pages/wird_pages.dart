import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/notifications/notification_service.dart';
import '../../../../injection_container.dart';
import '../../../adhkar/presentation/adhkar_provider.dart';
import '../../../adhkar/presentation/pages/adhkar_category_page.dart';
import '../../../bookmarks/bookmarks_provider.dart';
import '../../../hadith/data/hadith_repository.dart';
import '../../../hadith/presentation/pages/hadith_library_page.dart';
import '../../../hadith/presentation/pages/hadith_page.dart';
import '../../../hifz/presentation/hifz_provider.dart';
import '../../../hifz/presentation/pages/hifz_recite_page.dart';
import '../../../hifz/presentation/pages/hifz_surah_page.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf/presentation/pages/mushaf_reader_page.dart';
import '../../data/wird.dart';
import '../../data/wird_lessons.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get wirdColor => P.tone(const Color(0xFF6B3E75));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
Color get _line => P.line;
const _latin = TextStyle(fontFamily: 'Roboto');
Color get _good => P.tone(const Color(0xFF2E7D32));

const _dayLetters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
const _dayNames = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

IconData _icon(WirdKind k) => switch (k) {
      WirdKind.quranRead => Icons.menu_book_rounded,
      WirdKind.quranMemorize => Icons.psychology_alt_outlined,
      WirdKind.hadith => Icons.format_quote_rounded,
      WirdKind.lesson => Icons.school_outlined,
      WirdKind.adhkar => Icons.wb_twilight_rounded,
      WirdKind.other => Icons.star_outline_rounded,
    };

String _days(Set<int> d) {
  if (d.length == 7) return 'Tous les jours';
  if (d.length == 5 && !d.contains(6) && !d.contains(7)) return 'Du lundi au vendredi';
  return [for (final x in d.toList()..sort()) _dayNames[x - 1]].join(', ');
}

/// Le wird : les pratiques régulières de l'utilisateur, à cocher chaque jour.
class WirdHomePage extends StatelessWidget {
  const WirdHomePage({super.key, this.highlight});

  /// Wird ouvert depuis sa notification (mis en évidence).
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WirdProvider>();
    final today = DateTime.now();
    final due = p.items.where((w) => w.isDue(today)).toList();
    final others = p.items.where((w) => !w.isDue(today)).toList();
    final doneToday = due.where((w) => w.isDone(today)).length;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF6B3E75)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/wird.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Mon wird', style: _latin),
        ]),
        actions: [
          IconButton(
            tooltip: 'Rappels quotidiens',
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => const RemindersSettingsPage())),
          ),
        ],
      ),
      floatingActionButton: p.items.isEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: const Color(0xFFD9B36C),
              foregroundColor: const Color(0xFF2A1630),
              shape: const StadiumBorder(side: BorderSide(color: Color(0xFFFFF1C9), width: 0.8)),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WirdEditPage())),
              icon: const Icon(Icons.add_rounded),
              label: Text('Nouveau wird', style: _latin.copyWith(fontWeight: FontWeight.w700)),
            ),
      body: p.items.isEmpty
          ? _empty(context)
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                _TodayHero(items: p.items, today: today, due: due.length, done: doneToday),
                const SizedBox(height: 16),
                if (due.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: SectionTitle('AUJOURD\'HUI'),
                  ),
                for (final w in due)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: _WirdCard(wird: w, today: today, highlighted: w.id == highlight),
                  ),
                if (others.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: SectionTitle('LES AUTRES JOURS'),
                  ),
                  for (final w in others)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: _WirdCard(wird: w, today: today, highlighted: w.id == highlight),
                    ),
                ],
              ],
            ),
    );
  }

  Widget _empty(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const StarMedal(label: '', color: Color(0xFF6B3E75), size: 76),
            const SizedBox(height: 16),
            Text('Votre wird quotidien',
                style: _latin.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: _ink)),
            const SizedBox(height: 8),
            Text(
              'Choisissez une pratique régulière : des pages du Coran à lire, des versets à mémoriser, '
              'un hadith, une leçon… L\'application vous la rappelle aux jours et à l\'heure voulus, '
              'et vous la cochez une fois faite.',
              textAlign: TextAlign.center,
              style: _latin.copyWith(fontSize: 14, color: _muted, height: 1.45),
            ),
            const SizedBox(height: 22),
            GoldButton(
              icon: Icons.add_rounded,
              label: 'Créer mon premier wird',
              arrow: false,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WirdEditPage())),
            ),
          ]),
        ),
      );
}

/// Bandeau du jour : date, anneau doré d'avancement, meilleure série et
/// la semaine en cours (jour accompli en or, jour partiel en demi-teinte).
class _TodayHero extends StatelessWidget {
  const _TodayHero({required this.items, required this.today, required this.due, required this.done});
  final List<Wird> items;
  final DateTime today;
  final int due;
  final int done;

  static const _months = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
    'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
  ];

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xFFE8D3A6);
    final best = items.fold<int>(0, (m, w) => math.max(m, w.streak(today)));
    final monday = DateTime(today.year, today.month, today.day).subtract(Duration(days: today.weekday - 1));
    final date = '${_dayNames[today.weekday - 1]} ${today.day} ${_months[today.month - 1]}';

    Widget day(int i) {
      final d = monday.add(Duration(days: i));
      final isToday = d.weekday == today.weekday;
      final future = d.isAfter(today) && !isToday;
      final dueThen = items.where((w) => w.isDue(d)).toList();
      final doneThen = dueThen.where((w) => w.isDone(d)).length;
      final full = dueThen.isNotEmpty && doneThen == dueThen.length;
      final part = doneThen > 0 && !full;
      return Column(children: [
        Text(_dayLetters[i],
            style: _latin.copyWith(
                fontSize: 11,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                color: isToday ? const Color(0xFFF3E3B5) : cream.withValues(alpha: 0.75))),
        const SizedBox(height: 5),
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: full
                ? const Color(0xFFE8C46A)
                : part
                    ? const Color(0xFFE8C46A).withValues(alpha: 0.4)
                    : Colors.white.withValues(alpha: future ? 0.04 : 0.1),
            border: Border.all(
                color: isToday ? const Color(0xFFF3E3B5) : cream.withValues(alpha: 0.35),
                width: isToday ? 1.6 : 0.8),
          ),
          child: full
              ? const Icon(Icons.check_rounded, size: 15, color: Color(0xFF3B1F42))
              : dueThen.isEmpty
                  ? null
                  : Center(
                      child: Text('${dueThen.length}',
                          style: _latin.copyWith(fontSize: 10.5, color: cream.withValues(alpha: 0.85)))),
        ),
      ]);
    }

    return Container(
      color: P.moduleBar(const Color(0xFF6B3E75)),
      child: Stack(children: [
        const Positioned.fill(child: StarPattern()),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('◆ ${date.toUpperCase()}',
                      style: _latin.copyWith(
                          fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.3, color: cream)),
                  const SizedBox(height: 4),
                  Text(
                    due == 0
                        ? 'Aucun wird prévu aujourd\'hui'
                        : done == due
                            ? 'Tout est fait, bārak Allāhu fīk !'
                            : '$done sur $due accompli${done > 1 ? 's' : ''}',
                    style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: P.onBar),
                  ),
                  if (best > 0) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cream.withValues(alpha: 0.5), width: 0.8),
                      ),
                      child: Text('🔥 Meilleure série : $best jour${best > 1 ? 's' : ''}',
                          style: _latin.copyWith(fontSize: 12, color: const Color(0xFFF3E3B5))),
                    ),
                  ],
                ]),
              ),
              if (due > 0)
                SizedBox(
                  width: 64,
                  height: 64,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: done / due,
                        strokeWidth: 5,
                        strokeCap: StrokeCap.round,
                        color: const Color(0xFFE8C46A),
                        backgroundColor: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                    Text('${(done * 100 / due).round()} %',
                        style: _latin.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800, color: P.onBar)),
                  ]),
                ),
            ]),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var i = 0; i < 7; i++) day(i)]),
          ]),
        ),
      ]),
    );
  }
}

class _WirdCard extends StatefulWidget {
  const _WirdCard({required this.wird, required this.today, this.highlighted = false});
  final Wird wird;
  final DateTime today;
  final bool highlighted;

  @override
  State<_WirdCard> createState() => _WirdCardState();
}

class _WirdCardState extends State<_WirdCard> {
  Wird get wird => widget.wird;
  Future<LessonPlan>? _lesson;

  @override
  void initState() {
    super.initState();
    _loadLesson();
  }

  @override
  void didUpdateWidget(covariant _WirdCard old) {
    super.didUpdateWidget(old);
    if (old.wird.module != wird.module) _loadLesson();
  }

  void _loadLesson() {
    _lesson = wird.kind == WirdKind.lesson && wird.module != null ? lessonPlan(wird.module!) : null;
  }

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m, style: _latin)));
  }

  // --- ouverture ---

  /// Lecture : ouvre le Mushaf au verset où reprendre ; au retour, la
  /// dernière page affichée donne l'avancement (jamais en arrière).
  Future<void> _read() async {
    final repo = sl<MushafRepository>();
    final p = context.read<WirdProvider>();
    final resume = wird.resumeSerial;
    final page = resume != null ? repo.pageOf(resume) : (wird.pageFrom ?? 1).clamp(1, 604);
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => MushafReaderPage(initialPage: page, focusSerial: resume)));
    final last = sl<BookmarksProvider>().lastPage;
    final s = wird.startSerial, e = wird.endSerial;
    if (last == null || s == null || e == null) return;
    final ayahs = repo.layout(last).ayahs;
    if (ayahs.isEmpty) return;
    final reached = math.min(ayahs.last.serial, e);
    if (reached >= s && reached > (wird.readSerial ?? s - 1)) await p.setRead(wird, reached);
  }

  /// Mémorisation : versets de la séance (dans une même sourate).
  (int, int)? get _portion {
    final from = wird.resumeSerial;
    if (from == null || wird.readFinished) return null;
    final ref = sl<MushafRepository>().refOf(from);
    var to = from + (wird.perSession ?? 3) - 1;
    final lastOfSurah = ref.surah.firstSerial + ref.surah.ayahCount - 1;
    if (to > lastOfSurah) to = lastOfSurah;
    if (wird.endSerial != null && to > wird.endSerial!) to = wird.endSerial!;
    return (from, to);
  }

  Future<void> _memorize({required bool recite}) async {
    final portion = _portion;
    if (portion == null) return;
    final hifz = sl<HifzProvider>();
    if (!hifz.isReady) {
      _toast('Préparation du texte du Coran…');
      await hifz.ensureText();
      if (!hifz.isReady) {
        _toast(hifz.errorMessage ?? 'Texte du Coran indisponible.');
        return;
      }
    }
    if (!mounted) return;
    final repo = sl<MushafRepository>();
    final a = repo.refOf(portion.$1), b = repo.refOf(portion.$2);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => recite
            ? HifzRecitePage(surah: a.surah, ayah: a.ayah, lastAyah: b.ayah)
            : HifzSurahPage(surahNumber: a.surah.number),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _hadith() async {
    final p = context.read<WirdProvider>();
    final c = HadithRepository.byId(wird.collection ?? 'nawawi');
    _toast('Ouverture de ${c.title}…');
    try {
      final book = await sl<HadithRepository>().book(c, 'fr');
      final list = book.hadiths;
      if (list.isEmpty || !mounted) return;
      if (wird.goal != list.length) {
        wird.goal = list.length;
        await p.setCount(wird, wird.count);
      }
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HadithPage(
            hadiths: list,
            initialIndex: wird.count.clamp(0, list.length - 1),
            onIndexChanged: (i) {
              if (i + 1 > wird.count) p.setCount(wird, i + 1);
            },
          ),
        ),
      );
      await p.setCount(wird, wird.count, reschedule: true); // notification à jour
    } catch (e) {
      _toast('Téléchargement du recueil impossible. Vérifiez la connexion.');
    }
  }

  Future<void> _lessonOpen() async {
    try {
      final plan = await (_lesson ?? lessonPlan(wird.module ?? 'fiqh'));
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => plan.page(plan.next)));
      if (mounted) setState(_loadLesson);
    } catch (e) {
      _toast('Téléchargement du cours impossible. Vérifiez la connexion.');
    }
  }

  /// Valider la leçon en cours : par l'exercice (s'il existe) ou directement.
  Future<void> _validateLesson(LessonPlan plan) async {
    final i = plan.next;
    // Leçons avec exercice (fiqh, arabe) : validées uniquement en réussissant l'exercice.
    if (plan.quiz != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => plan.quiz!(i)));
      if (mounted) setState(_loadLesson);
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: _paper,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Leçon ${i + 1} : ${plan.titleOf(i)}',
                textAlign: TextAlign.center,
                style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: _good, minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.pop(ctx, 'done'),
              icon: const Icon(Icons.task_alt_rounded),
              label: const Text('Marquer la leçon comme apprise', style: _latin),
            ),
          ]),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    await plan.markDone(i);
    if (mounted) setState(_loadLesson);
  }

  Future<void> _adhkar() async {
    final a = sl<AdhkarProvider>();
    if (a.categories == null) unawaited(a.load());
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => AdhkarCategoryPage(categoryId: wird.chapter ?? 1)));
  }

  /// Le bouton principal de la carte : libellé et action.
  (String, VoidCallback)? get _action => switch (wird.kind) {
        WirdKind.quranRead => (wird.readSerial != null && !wird.readFinished ? 'Reprendre' : 'Lire', _read),
        WirdKind.quranMemorize when _portion != null => ('Apprendre', () => _memorize(recite: false)),
        WirdKind.hadith when wird.collection != null => ('Lire', _hadith),
        WirdKind.hadith => ('Ouvrir', () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const HadithLibraryPage()))),
        WirdKind.lesson when wird.module != null => ('Leçon suivante', _lessonOpen),
        WirdKind.adhkar => ('Réciter', _adhkar),
        _ => null,
      };

  // --- avancement ---

  Future<void> _editRead({required String title}) async {
    final p = context.read<WirdProvider>();
    final picked = await pickVerse(context, title: title, initial: wird.readSerial ?? wird.startSerial ?? 1);
    if (picked == null) return;
    final s = wird.startSerial ?? 1, e = wird.endSerial ?? 6236;
    await p.setRead(wird, picked < s ? null : math.min(picked, e));
  }

  Widget _bar(double? value, String label, List<Widget> actions) => Padding(
        padding: const EdgeInsets.fromLTRB(50, 6, 4, 0),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (value != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: value.clamp(0.0, 1.0),
                    minHeight: 5,
                    color: value >= 1 ? _good : P.gold,
                    backgroundColor: P.line,
                  ),
                ),
              const SizedBox(height: 4),
              Text(label, style: _latin.copyWith(fontSize: 12, color: _muted)),
            ]),
          ),
          ...actions,
        ]),
      );

  IconButton _iconBtn(String tip, IconData icon, VoidCallback? onTap) => IconButton(
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, color: wirdColor),
        onPressed: onTap,
      );

  Widget _progress() {
    final p = context.read<WirdProvider>();
    final ref = Wird.describeSerial;
    switch (wird.kind) {
      case WirdKind.quranRead when wird.startSerial != null && wird.endSerial != null:
        final total = wird.endSerial! - wird.startSerial! + 1;
        final done = wird.readSerial == null ? 0 : wird.readSerial! - wird.startSerial! + 1;
        return _bar(
          wird.readProgress ?? 0,
          wird.readFinished
              ? 'Lecture terminée ($total versets)'
              : done == 0
                  ? 'Pas encore commencé · $total versets'
                  : 'Lu jusqu\'à ${ref?.call(wird.readSerial!) ?? ''} · $done / $total',
          [
            _iconBtn('Régler l\'avancement', Icons.edit_note_rounded, () => _editRead(title: 'Lu jusqu\'à')),
            if (wird.readFinished) _iconBtn('Recommencer', Icons.restart_alt_rounded, () => p.setRead(wird, null)),
          ],
        );
      case WirdKind.quranMemorize when wird.startSerial != null:
        // Avancement : versets mémorisés à la suite depuis le départ (statut
        // « mémorisé » de la Mémorisation), ou réglé à la main.
        final h = context.watch<HifzProvider>();
        final start = wird.startSerial!;
        final end = wird.endSerial;
        var auto = start - 1;
        while (auto + 1 <= (end ?? 6236) && h.statusOf(auto + 1) == HifzStatus.memorized) {
          auto++;
        }
        final pos = math.max(wird.readSerial ?? start - 1, auto);
        if (pos > (wird.readSerial ?? start - 1)) {
          WidgetsBinding.instance.addPostFrameCallback((_) => p.setRead(wird, pos));
        }
        final done = pos - start + 1;
        final total = end != null ? end - start + 1 : null;
        final portion = _portion;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _bar(
            total != null ? done / total : null,
            total != null
                ? (done >= total ? 'Objectif atteint ($total versets)' : '$done / $total versets mémorisés')
                : done == 0
                    ? 'Pas encore commencé'
                    : '$done verset${done > 1 ? 's' : ''} mémorisé${done > 1 ? 's' : ''} · jusqu\'à ${ref?.call(pos) ?? ''}',
            [
              _iconBtn('Régler l\'avancement', Icons.edit_note_rounded, () => _editRead(title: 'Mémorisé jusqu\'à')),
              if (wird.readFinished) _iconBtn('Recommencer', Icons.restart_alt_rounded, () => p.setRead(wird, null)),
            ],
          ),
          if (portion != null)
            Padding(
              padding: const EdgeInsets.only(left: 50, top: 2),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: wirdColor, visualDensity: VisualDensity.compact),
                  onPressed: () => _memorize(recite: true),
                  icon: const Icon(Icons.mic_none_rounded, size: 18),
                  label: const Text('Réciter la séance (IA)', style: _latin),
                ),
              ),
            ),
        ]);
      case WirdKind.hadith when wird.collection != null:
        final g = wird.goal;
        return _bar(
          g != null && g > 0 ? wird.count / g : null,
          g != null ? '${wird.count} / $g hadiths lus' : '${wird.count} hadiths lus',
          [
            _iconBtn('Un de moins', Icons.remove_circle_outline,
                wird.count > 0 ? () => p.setCount(wird, wird.count - 1, reschedule: true) : null),
            _iconBtn('Un de plus', Icons.add_circle_outline,
                g == null || wird.count < g ? () => p.setCount(wird, wird.count + 1, reschedule: true) : null),
          ],
        );
      case WirdKind.lesson when _lesson != null:
        return FutureBuilder<LessonPlan>(
          future: _lesson,
          builder: (_, snap) {
            final plan = snap.data;
            if (plan == null) {
              return _bar(null, snap.hasError ? 'Cours non téléchargé' : 'Chargement du cours…', const []);
            }
            final finished = plan.done >= plan.total;
            return _bar(
              plan.total == 0 ? 0 : plan.done / plan.total,
              finished
                  ? 'Cours terminé (${plan.total} leçons)'
                  : '${plan.done} / ${plan.total} leçons validées · prochaine : leçon ${plan.next + 1}',
              [
                if (!finished)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: _good, visualDensity: VisualDensity.compact),
                    onPressed: () => _validateLesson(plan),
                    icon: Icon(plan.quiz != null ? Icons.quiz_outlined : Icons.task_alt_rounded, size: 18),
                    label: Text(plan.quiz != null ? 'Exercice' : 'Valider', style: _latin),
                  ),
              ],
            );
          },
        );
      case WirdKind.adhkar:
        final n = wird.done.length;
        return _bar(null, n == 0 ? 'Pas encore récité' : 'Récité $n fois', const []);
      default:
        final g = wird.goal;
        if (g == null || g <= 0) return const SizedBox.shrink();
        return _bar(wird.count / g, '${wird.count} / $g accompli${wird.count > 1 ? 's' : ''}', [
          _iconBtn('Retirer un', Icons.remove_circle_outline,
              wird.count > 0 ? () => p.setCount(wird, wird.count - 1) : null),
          _iconBtn('Ajouter un', Icons.add_circle_outline,
              wird.count < g ? () => p.setCount(wird, wird.count + 1) : null),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.read<WirdProvider>();
    final today = widget.today;
    final due = wird.isDue(today);
    final done = wird.isDone(today);
    final streak = wird.streak(today);
    final action = _action;

    Widget chip(IconData icon, String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
          decoration: BoxDecoration(
            color: wirdColor.withValues(alpha: P.dark ? 0.2 : 0.07),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 12.5, color: wirdColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _latin.copyWith(fontSize: 11.5, color: _ink.withValues(alpha: 0.8))),
            ),
          ]),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: done ? (P.dark ? const Color(0xFF163126) : const Color(0xFFEFF6EE)) : P.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
              color: widget.highlighted ? P.gold : (done ? _good.withValues(alpha: 0.5) : P.goldLine),
              width: widget.highlighted ? 1.8 : 0.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => WirdEditPage(wird: wird)));
            if (mounted) setState(_loadLesson);
          },
          // liseré du module à gauche ; vert quand c'est fait
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                  left: BorderSide(color: done ? _good : P.moduleBar(const Color(0xFF6B3E75)), width: 4)),
            ),
            child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 10, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: P.moduleBar(const Color(0xFF6B3E75)),
                          border: Border.all(color: P.gold, width: 1),
                        ),
                        child: Icon(_icon(wird.kind), color: const Color(0xFFE8C46A), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(wird.title,
                              style: _latin.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700, color: _ink)),
                          if (wird.detail.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(wird.detail, style: _latin.copyWith(fontSize: 13, color: _muted)),
                          ],
                          const SizedBox(height: 6),
                          Wrap(spacing: 6, runSpacing: 4, children: [
                            chip(Icons.event_repeat_rounded, _days(wird.weekdays)),
                            chip(wird.reminder ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
                                wird.reminder ? wird.timeLabel : 'Sans rappel'),
                          ]),
                        ]),
                      ),
                      if (due)
                        Semantics(
                          button: true,
                          label: done ? 'Marquer comme non fait' : 'Marquer comme fait',
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => p.toggleDone(wird, today),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: done ? _good : Colors.transparent,
                                border: Border.all(color: done ? _good : P.gold, width: 1.6),
                              ),
                              child: Icon(Icons.check_rounded,
                                  size: 20, color: done ? Colors.white : P.gold.withValues(alpha: 0.55)),
                            ),
                          ),
                        ),
                    ]),
                    _progress(),
                    if (streak > 0 || action != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(children: [
                          if (streak > 0)
                            Container(
                              margin: const EdgeInsets.only(left: 52),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFB0571C).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text('🔥 $streak jour${streak > 1 ? 's' : ''} de suite',
                                  style: _latin.copyWith(
                                      fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFFB0571C))),
                            ),
                          const Spacer(),
                          if (action != null)
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: wirdColor,
                                side: BorderSide(color: P.gold),
                                shape: const StadiumBorder(),
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              onPressed: action.$2,
                              icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                              label: Text(action.$1, style: _latin.copyWith(fontWeight: FontWeight.w600)),
                            ),
                        ]),
                      ),
                  ]),
                ),
          ),
        ),
      ),
    );
  }
}

/// Choix d'un verset : sourate puis numéro du verset. Renvoie son numéro (1 à 6236).
/// [endOfSurah] : pour un verset de fin, changer de sourate propose son dernier verset.
Future<int?> pickVerse(BuildContext context, {required String title, int initial = 1, bool endOfSurah = false}) {
  final repo = sl<MushafRepository>();
  final ref = repo.refOf(initial.clamp(1, 6236));
  var surah = ref.surah.number;
  final ayah = TextEditingController(text: '${ref.ayah}');
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final s = repo.surahs[surah - 1];
        return AlertDialog(
          title: Text(title, style: _latin),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<int>(
              value: surah,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Sourate'),
              items: [
                for (final x in repo.surahs)
                  DropdownMenuItem(value: x.number, child: Text('${x.number}. ${x.englishName}', style: _latin)),
              ],
              onChanged: (v) => setD(() {
                surah = v ?? surah;
                ayah.text = endOfSurah ? '${repo.surahs[surah - 1].ayahCount}' : '1';
              }),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ayah,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Verset (1 à ${s.ayahCount})'),
              style: _latin,
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler', style: _latin)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: wirdColor),
              onPressed: () {
                final a = (int.tryParse(ayah.text.trim()) ?? 1).clamp(1, s.ayahCount);
                Navigator.pop(ctx, s.firstSerial + a - 1);
              },
              child: const Text('Valider', style: _latin),
            ),
          ],
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Création / modification d'un wird
// ---------------------------------------------------------------------------

class WirdEditPage extends StatefulWidget {
  const WirdEditPage({super.key, this.wird});
  final Wird? wird;

  @override
  State<WirdEditPage> createState() => _WirdEditPageState();
}

class _WirdEditPageState extends State<WirdEditPage> {
  late final _title = TextEditingController(text: widget.wird?.title ?? '');
  late final _note = TextEditingController(text: widget.wird?.note ?? '');
  late final _goal = TextEditingController(text: widget.wird?.goal?.toString() ?? '');
  late WirdKind _kind = widget.wird?.kind ?? WirdKind.quranRead;

  // Lecture et mémorisation : premier et dernier verset (numéros 1 à 6236).
  late int _start = widget.wird?.startSerial ?? _legacyPage(widget.wird?.pageFrom, first: true) ?? 1;
  late int _end = widget.wird?.endSerial ?? _legacyPage(widget.wird?.pageTo ?? widget.wird?.pageFrom, first: false) ?? 7;
  late bool _hasEnd = widget.wird?.kind != WirdKind.quranMemorize || widget.wird?.endSerial != null;
  late int _per = widget.wird?.perSession ?? 3;

  late String _collection = widget.wird?.collection ?? 'nawawi';
  late int _hadithPer = widget.wird?.kind == WirdKind.hadith ? (widget.wird?.perSession ?? 1) : 1;
  late String _module = lessonModules.containsKey(widget.wird?.module) ? widget.wird!.module! : 'fiqh';
  late int _chapter = widget.wird?.chapter ?? 1;

  late final Set<int> _days = {...(widget.wird?.weekdays ?? {1, 2, 3, 4, 5, 6, 7})};
  late int _minutes = widget.wird?.minutes ?? 20 * 60;
  late bool _reminder = widget.wird?.reminder ?? true;

  /// Anciens wirds réglés en pages : premier ou dernier verset de la page.
  static int? _legacyPage(int? page, {required bool first}) {
    if (page == null) return null;
    final ayahs = sl<MushafRepository>().layout(page.clamp(1, 604)).ayahs;
    if (ayahs.isEmpty) return null;
    return first ? ayahs.first.serial : ayahs.last.serial;
  }

  @override
  void initState() {
    super.initState();
    final a = sl<AdhkarProvider>();
    // après la première image (prévenir pendant un build est interdit)
    if (a.categories == null) WidgetsBinding.instance.addPostFrameCallback((_) => a.load());
  }

  @override
  void dispose() {
    for (final c in [_title, _note, _goal]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  String _defaultTitle() => switch (_kind) {
        WirdKind.quranRead => 'Lecture du Coran',
        WirdKind.quranMemorize => 'Mémorisation',
        WirdKind.hadith => HadithRepository.byId(_collection).title,
        WirdKind.lesson => lessonModules[_module] ?? 'Leçon',
        WirdKind.adhkar => sl<AdhkarProvider>().byId(_chapter)?.title ?? 'Adhkâr',
        WirdKind.other => 'Mon wird',
      };

  /// Contenu à télécharger avant d'enregistrer (recueil, cours) : une fenêtre
  /// d'attente pendant le téléchargement. Renvoie false en cas d'échec.
  Future<bool> _download(String message, Future<void> Function() task) async {
    var ok = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(color: wirdColor),
          const SizedBox(width: 16),
          Expanded(child: Text(message, style: _latin)),
        ]),
      ),
    );
    try {
      await task();
    } catch (e) {
      ok = false;
    }
    if (mounted) Navigator.of(context, rootNavigator: true).pop();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Téléchargement impossible. Vérifiez la connexion.', style: _latin)));
    }
    return ok;
  }

  Future<void> _save() async {
    final quran = _kind == WirdKind.quranRead || _kind == WirdKind.quranMemorize;
    if (quran && (_kind == WirdKind.quranRead || _hasEnd) && _end < _start) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le verset de fin doit venir après celui du début.', style: _latin)));
      return;
    }
    if (_days.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Choisissez au moins un jour.', style: _latin)));
      return;
    }
    // Télécharger ce qu'il faut, si ce n'est pas déjà fait.
    int? hadithCount;
    if (_kind == WirdKind.hadith) {
      final c = HadithRepository.byId(_collection);
      final ok = await _download('Téléchargement de ${c.title}…', () async {
        hadithCount = (await sl<HadithRepository>().book(c, 'fr')).hadiths.length;
      });
      if (!ok) return;
    } else if (_kind == WirdKind.lesson) {
      final ok = await _download('Téléchargement du cours…', () => lessonPlan(_module));
      if (!ok) return;
    }

    final old = widget.wird;
    final w = old ?? Wird(id: DateTime.now().microsecondsSinceEpoch.toString(), title: '', kind: _kind);
    final sameRange = old != null && old.kind == _kind && old.startSerial == _start;
    final sameBook = old != null && old.kind == _kind && old.collection == _collection;
    w
      ..title = _title.text.trim().isEmpty ? _defaultTitle() : _title.text.trim()
      ..kind = _kind
      ..note = _kind == WirdKind.other ? _note.text.trim() : ''
      ..pageFrom = null
      ..pageTo = null
      ..surah = null
      ..ayahFrom = null
      ..ayahTo = null
      ..startSerial = quran ? _start : null
      ..endSerial = _kind == WirdKind.quranRead || (_kind == WirdKind.quranMemorize && _hasEnd) ? _end : null
      // avancement gardé s'il reste dans la nouvelle plage
      ..readSerial = quran && sameRange && w.readSerial != null && (w.endSerial == null || w.readSerial! <= w.endSerial!)
          ? w.readSerial
          : null
      ..perSession = _kind == WirdKind.quranMemorize ? _per : (_kind == WirdKind.hadith ? _hadithPer : null)
      ..collection = _kind == WirdKind.hadith ? _collection : null
      ..module = _kind == WirdKind.lesson ? _module : null
      ..chapter = _kind == WirdKind.adhkar ? _chapter : null
      ..subject = switch (_kind) {
        WirdKind.hadith => HadithRepository.byId(_collection).title,
        WirdKind.lesson => lessonModules[_module],
        WirdKind.adhkar => sl<AdhkarProvider>().byId(_chapter)?.title,
        _ => null,
      }
      ..goal = switch (_kind) {
        WirdKind.hadith => hadithCount,
        WirdKind.other => _int(_goal),
        _ => null,
      }
      ..count = switch (_kind) {
        WirdKind.hadith => sameBook ? w.count : 0,
        WirdKind.other => w.count,
        _ => 0,
      }
      ..weekdays = _days
      ..minutes = _minutes
      ..reminder = _reminder;
    if (_reminder) await sl<NotificationService>().requestPermission();
    if (!mounted) return;
    await context.read<WirdProvider>().upsert(w);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce wird ?', style: _latin),
        content: const Text('Son rappel et son suivi seront effacés.', style: _latin),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler', style: _latin)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer', style: _latin)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<WirdProvider>().remove(widget.wird!.id);
    if (mounted) Navigator.pop(context);
  }

  InputDecoration _field(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: P.card,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  /// Sourate et verset (début, fin…).
  /// Dernier verset (numéro en série) de la sourate du verset [serial].
  int _lastOfSurah(int serial) => sl<MushafRepository>().refOf(serial.clamp(1, 6236)).surah.lastSerial;

  Widget _verseTile(String label, int serial, ValueChanged<int> onPicked, {bool end = false}) {
    final ref = sl<MushafRepository>().refOf(serial.clamp(1, 6236));
    return Material(
      color: P.card,
      shape: premiumCardShape(12),
      child: ListTile(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFBDB5C2))),
        leading: Icon(Icons.bookmark_border_rounded, color: wirdColor),
        title: Text(label, style: _latin.copyWith(fontSize: 12.5, color: _muted)),
        subtitle: Text('${ref.surah.number}. ${ref.surah.englishName}, verset ${ref.ayah}',
            style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          final v = await pickVerse(context, title: label, initial: serial, endOfSurah: end);
          if (v != null) onPicked(v);
        },
      ),
    );
  }

  /// Nombre réglable (versets ou hadiths par séance).
  Widget _stepper(String label, int value, int min, int max, ValueChanged<int> onChanged) => Material(
        color: P.card,
        shape: premiumCardShape(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
          child: Row(children: [
            Expanded(child: Text(label, style: _latin.copyWith(fontSize: 15, color: _ink))),
            IconButton(
              tooltip: 'Moins',
              onPressed: value > min ? () => onChanged(value - 1) : null,
              icon: Icon(Icons.remove_circle_outline, color: wirdColor),
            ),
            SizedBox(
              width: 34,
              child: Text('$value',
                  textAlign: TextAlign.center,
                  style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: _ink)),
            ),
            IconButton(
              tooltip: 'Plus',
              onPressed: value < max ? () => onChanged(value + 1) : null,
              icon: Icon(Icons.add_circle_outline, color: wirdColor),
            ),
          ]),
        ),
      );

  List<Widget> _kindFields() {
    switch (_kind) {
      case WirdKind.quranRead:
        return [
          _verseTile('Début', _start, (v) => setState(() {
                _start = v;
                _end = _lastOfSurah(v);
              })),
          const SizedBox(height: 8),
          _verseTile('Fin', _end, (v) => setState(() => _end = v), end: true),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _end >= _start ? '${_end - _start + 1} versets' : 'La fin doit venir après le début.',
              style: _latin.copyWith(fontSize: 12.5, color: _end >= _start ? _muted : Colors.red.shade700),
            ),
          ),
        ];
      case WirdKind.quranMemorize:
        return [
          _verseTile('Commencer à', _start, (v) => setState(() {
                _start = v;
                _end = _lastOfSurah(v);
              })),
          const SizedBox(height: 8),
          _stepper('Versets par séance', _per, 1, 20, (v) => setState(() => _per = v)),
          const SizedBox(height: 4),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _hasEnd,
            activeColor: wirdColor,
            title: const Text('Fixer un objectif final', style: _latin),
            subtitle: Text('Ex. la fin de la sourate ou du juzʾ', style: _latin.copyWith(fontSize: 12.5)),
            onChanged: (v) => setState(() => _hasEnd = v),
          ),
          if (_hasEnd) _verseTile('Jusqu\'à', _end, (v) => setState(() => _end = v), end: true),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'L\'avancement suit les versets marqués « mémorisé » dans la Mémorisation, à partir du verset de départ.',
              style: _latin.copyWith(fontSize: 12.5, color: _muted, height: 1.35),
            ),
          ),
        ];
      case WirdKind.hadith:
        return [
          DropdownButtonFormField<String>(
            value: _collection,
            isExpanded: true,
            decoration: _field('Recueil'),
            items: [
              for (final c in HadithRepository.all.where((c) => !c.maintenance))
                DropdownMenuItem(value: c.id, child: Text('${c.title} · ${c.size}', style: _latin)),
            ],
            onChanged: (v) => setState(() => _collection = v ?? _collection),
          ),
          const SizedBox(height: 8),
          _stepper('Hadiths par séance', _hadithPer, 1, 20, (v) => setState(() => _hadithPer = v)),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Le recueil est téléchargé à l\'enregistrement s\'il ne l\'est pas déjà.',
                style: _latin.copyWith(fontSize: 12.5, color: _muted)),
          ),
        ];
      case WirdKind.lesson:
        return [
          DropdownButtonFormField<String>(
            value: _module,
            isExpanded: true,
            decoration: _field('Cours'),
            items: [
              for (final e in lessonModules.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value, style: _latin)),
            ],
            onChanged: (v) => setState(() => _module = v ?? _module),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                'L\'avancement suit les leçons validées (exercice réussi) ; « Leçon suivante » ouvre la première non validée.',
                style: _latin.copyWith(fontSize: 12.5, color: _muted, height: 1.35)),
          ),
        ];
      case WirdKind.adhkar:
        final cats = context.watch<AdhkarProvider>().categories;
        if (cats == null) {
          return [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: wirdColor)),
                const SizedBox(width: 12),
                Text('Chargement des chapitres…', style: _latin.copyWith(color: _muted)),
              ]),
            ),
          ];
        }
        final daily = [for (final id in AdhkarProvider.daily) ...cats.where((c) => c.id == id)];
        final others = cats.where((c) => !AdhkarProvider.daily.contains(c.id));
        return [
          DropdownButtonFormField<int>(
            value: cats.any((c) => c.id == _chapter) ? _chapter : cats.first.id,
            isExpanded: true,
            decoration: _field('Chapitre de Ḥiṣn al-Muslim'),
            items: [
              for (final c in [...daily, ...others])
                DropdownMenuItem(
                    value: c.id,
                    child: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _latin)),
            ],
            onChanged: (v) => setState(() => _chapter = v ?? _chapter),
          ),
        ];
      case WirdKind.other:
        return [
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: _field('Précision (facultatif)', hint: 'ex. réviser avant de dormir'),
            style: _latin,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _goal,
            keyboardType: TextInputType.number,
            decoration: _field('Objectif (facultatif)', hint: 'ex. 30 jours'),
            style: _latin,
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF6B3E75)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.wird == null ? 'Nouveau wird' : 'Modifier le wird', style: _latin),
        actions: [
          if (widget.wird != null)
            IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Type de pratique', style: _latin.copyWith(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in WirdKind.values)
              ChoiceChip(
                avatar: Icon(_icon(k), size: 18, color: _kind == k ? Colors.white : wirdColor),
                label: Text(k.label, style: _latin.copyWith(color: _kind == k ? Colors.white : _ink)),
                selected: _kind == k,
                selectedColor: wirdColor,
                showCheckmark: false,
                onSelected: (_) => setState(() => _kind = k),
              ),
          ]),
          const SizedBox(height: 16),
          TextField(controller: _title, decoration: _field('Nom', hint: _defaultTitle()), style: _latin),
          const SizedBox(height: 12),
          ..._kindFields(),
          const SizedBox(height: 20),
          Text('Jours', style: _latin.copyWith(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var d = 1; d <= 7; d++)
              GestureDetector(
                onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _days.contains(d) ? wirdColor : P.card,
                    border: Border.all(color: _days.contains(d) ? wirdColor : _line),
                  ),
                  child: Text(_dayLetters[d - 1],
                      style: _latin.copyWith(fontWeight: FontWeight.w700, color: _days.contains(d) ? Colors.white : _ink)),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          Material(
            color: P.card,
            shape: premiumCardShape(14),
            child: Column(children: [
              SwitchListTile(
                value: _reminder,
                activeColor: wirdColor,
                title: const Text('Me le rappeler', style: _latin),
                subtitle: Text('Une notification aux jours choisis', style: _latin.copyWith(fontSize: 12.5)),
                onChanged: (v) => setState(() => _reminder = v),
              ),
              ListTile(
                enabled: _reminder,
                leading: const Icon(Icons.schedule_rounded),
                title: const Text('Heure du rappel', style: _latin),
                trailing: Text(
                  '${(_minutes ~/ 60).toString().padLeft(2, '0')}:${(_minutes % 60).toString().padLeft(2, '0')}',
                  style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: wirdColor),
                ),
                onTap: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
                  );
                  if (t != null) setState(() => _minutes = t.hour * 60 + t.minute);
                },
              ),
            ]),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: wirdColor, minimumSize: const Size.fromHeight(50)),
            onPressed: _save,
            child: const Text('Enregistrer', style: _latin),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Rappels quotidiens
// ---------------------------------------------------------------------------

class RemindersSettingsPage extends StatefulWidget {
  const RemindersSettingsPage({super.key});

  @override
  State<RemindersSettingsPage> createState() => _RemindersSettingsPageState();
}

class _RemindersSettingsPageState extends State<RemindersSettingsPage> with WidgetsBindingObserver {
  final _service = sl<NotificationService>();
  final Map<String, bool> _on = {};
  final Map<String, int> _min = {};
  bool _restricted = false; // économie de batterie active pour l'appli
  bool _exact = true; // rappels à l'heure exacte autorisés

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Retour des réglages du téléphone : on relit l'état.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadStatus();
  }

  Future<void> _load() async {
    for (final r in dailyReminders) {
      _on[r.id] = await _service.isEnabled(r);
      _min[r.id] = await _service.minutesOf(r);
    }
    await _loadStatus();
  }

  Future<void> _loadStatus() async {
    _restricted = await _service.backgroundRestricted();
    final exact = await _service.exactAllowed();
    if (exact && !_exact) unawaited(_service.reschedule());
    _exact = exact;
    if (mounted) setState(() {});
  }

  /// Ce qui peut empêcher les rappels d'arriver quand l'appli est fermée.
  Widget _reliability() {
    Widget row(bool ok, String title, String text, String? action, VoidCallback? onTap) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                size: 20, color: ok ? _good : const Color(0xFFB26A00)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: _latin.copyWith(fontWeight: FontWeight.w700, color: _ink)),
                Text(text, style: _latin.copyWith(fontSize: 12.5, color: _muted, height: 1.35)),
                if (action != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor: wirdColor, padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                      onPressed: onTap,
                      child: Text(action, style: _latin.copyWith(fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
            ),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: P.card, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Recevoir les rappels application fermée',
            style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
        row(
          !_restricted,
          'Économie de batterie',
          _restricted
              ? 'Le téléphone peut bloquer les rappels quand eKitabay est fermée.'
              : 'eKitabay n\'est pas limitée par l\'économie de batterie.',
          _restricted ? 'Ne plus limiter eKitabay' : null,
          _service.allowBackground,
        ),
        row(
          _exact,
          'Heure exacte',
          _exact
              ? 'Les rappels sont programmés à l\'heure précise.'
              : 'Les rappels peuvent être retardés : autorisez « Alarmes et rappels ».',
          _exact ? null : 'Autoriser',
          () async {
            await _service.requestExact();
            await _loadStatus();
          },
        ),
        row(
          true,
          'Démarrage automatique (Tecno, Infinix, itel, Xiaomi, Oppo…)',
          'Sur ces téléphones, activez aussi le démarrage automatique de eKitabay, '
              'sinon fermer l\'appli peut couper ses rappels.',
          'Ouvrir le réglage',
          _service.openAutostart,
        ),
      ]),
    );
  }

  String _time(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF6B3E75)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: const Text('Rappels quotidiens', style: _latin),
      ),
      body: _on.length < dailyReminders.length
          ? Center(child: CircularProgressIndicator(color: wirdColor))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  'Chaque rappel arrive à sa propre heure. Touchez l\'heure pour la changer.',
                  style: _latin.copyWith(fontSize: 13, color: _muted, height: 1.4),
                ),
                const SizedBox(height: 6),
                if (defaultTargetPlatform == TargetPlatform.android) _reliability(),
                for (final r in dailyReminders)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: P.card,
                      shape: premiumCardShape(14),
                      child: Row(children: [
                        Expanded(
                          child: SwitchListTile(
                            value: _on[r.id]!,
                            activeColor: wirdColor,
                            title: Text(r.title, style: _latin.copyWith(fontWeight: FontWeight.w700)),
                            subtitle: Text(r.subtitle, style: _latin.copyWith(fontSize: 12.5)),
                            onChanged: (v) async {
                              setState(() => _on[r.id] = v);
                              if (v) await _service.requestPermission();
                              await _service.setReminder(r, enabled: v);
                            },
                          ),
                        ),
                        TextButton(
                          onPressed: !_on[r.id]!
                              ? null
                              : () async {
                                  final m = _min[r.id]!;
                                  final t = await showTimePicker(
                                    context: context,
                                    initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
                                  );
                                  if (t == null) return;
                                  setState(() => _min[r.id] = t.hour * 60 + t.minute);
                                  await _service.setReminder(r, minutes: t.hour * 60 + t.minute);
                                },
                          child: Text(_time(_min[r.id]!),
                              style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 8),
                      ]),
                    ),
                  ),
                const SizedBox(height: 6),
                const _SalawatCard(),
              ],
            ),
    );
  }
}

/// Vendredi : rappels de la prière sur le Prophète ﷺ, heure de début et de
/// fin, et fréquence.
class _SalawatCard extends StatefulWidget {
  const _SalawatCard();

  @override
  State<_SalawatCard> createState() => _SalawatCardState();
}

class _SalawatCardState extends State<_SalawatCard> {
  final _service = sl<NotificationService>();
  ({bool on, int start, int end, int every})? _s;

  @override
  void initState() {
    super.initState();
    _service.salawatSettings().then((s) {
      if (mounted) setState(() => _s = s);
    });
  }

  Future<void> _update({bool? on, int? start, int? end, int? every}) async {
    final s = _s!;
    setState(() => _s = (
          on: on ?? s.on,
          start: start ?? s.start,
          end: end ?? s.end,
          every: every ?? s.every,
        ));
    if (on == true) await _service.requestPermission();
    await _service.setSalawat(on: on, start: start, end: end, every: every);
  }

  Future<int?> _pick(int m) async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
    return t == null ? null : t.hour * 60 + t.minute;
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    if (s == null) return const SizedBox.shrink();
    String hm(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
    String every(int m) => m < 60 ? '$m min' : '${m ~/ 60} h';
    final count = s.end < s.start ? 0 : (s.end - s.start) ~/ s.every + 1;
    return Material(
      color: P.card,
      shape: premiumCardShape(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SwitchListTile(
          value: s.on,
          activeColor: wirdColor,
          title: Text('Vendredi : prière sur le Prophète ﷺ', style: _latin.copyWith(fontWeight: FontWeight.w700)),
          subtitle: Text(
            s.on
                ? 'Chaque vendredi, toutes les ${every(s.every)} de ${hm(s.start)} à ${hm(s.end)} ($count rappels)'
                : 'Un rappel sonore régulier, chaque vendredi',
            style: _latin.copyWith(fontSize: 12.5),
          ),
          onChanged: (v) => _update(on: v),
        ),
        if (s.on)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('De', style: _latin.copyWith(color: _muted)),
                TextButton(
                  onPressed: () async {
                    final m = await _pick(s.start);
                    if (m != null) await _update(start: m);
                  },
                  child: Text(hm(s.start), style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                Text('à', style: _latin.copyWith(color: _muted)),
                TextButton(
                  onPressed: () async {
                    final m = await _pick(s.end);
                    if (m != null) await _update(end: m);
                  },
                  child: Text(hm(s.end), style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 4),
              Text('Fréquence', style: _latin.copyWith(fontSize: 13, color: _muted)),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final m in NotificationService.salawatEvery)
                  ChoiceChip(
                    label: Text('Toutes les ${every(m)}', style: _latin),
                    selected: s.every == m,
                    onSelected: (_) => _update(every: m),
                  ),
              ]),
              if (s.end < s.start)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('L\'heure de fin doit être après l\'heure de début.',
                      style: _latin.copyWith(fontSize: 12.5, color: Colors.red.shade700)),
                ),
            ]),
          ),
      ]),
    );
  }
}
