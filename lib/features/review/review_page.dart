import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/review/review_store.dart';
import '../../core/theme/palette.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../injection_container.dart';
import '../hifz/data/review_schedule.dart';
import '../hifz/presentation/hifz_provider.dart';
import 'review_count.dart';
import '../hifz/presentation/pages/hifz_home_page.dart';
import '../mushaf/data/mushaf_repository.dart';
import '../usul/data/usul_repository.dart';
import '../usul/presentation/pages/usul_exercise_page.dart';
import '../usul/presentation/pages/usul_reader_page.dart';
import '../usul/presentation/usul_provider.dart';
import '../wird/data/wird_lessons.dart';

const _green = Color(0xFF006437);
const _latin = TextStyle(fontFamily: 'Roboto');

const _modules = <String, (String, IconData)>{
  'usul': ('Usul', Icons.account_balance_outlined),
  'tajwid': ('Tajwid', Icons.record_voice_over_rounded),
  'fiqh': ('Fiqh', Icons.mosque_outlined),
  'arabic': ('Arabe', Icons.translate_rounded),
};

/// « À réviser aujourd'hui » : les leçons validées qui reviennent ce jour,
/// tous modules confondus. Chaque ligne ouvre l'exercice (ou la leçon).
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  final _plans = <String, Future<LessonPlan?>>{};

  Future<LessonPlan?> _plan(String module) => _plans[module] ??= () async {
        try {
          return await lessonPlan(module);
        } catch (_) {
          return null; // contenu pas encore téléchargé, hors ligne
        }
      }();

  @override
  void initState() {
    super.initState();
    ReviewStore.instance.load();
    ReviewSchedule.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('À réviser aujourd\'hui', color: _green),
      body: ListenableBuilder(
        listenable: Listenable.merge([ReviewStore.instance, ReviewSchedule.instance, sl<HifzProvider>()]),
        builder: (context, _) {
          final due = ReviewStore.instance.due();
          final hifz = hifzDue();
          if (due.isEmpty && hifz.isEmpty) {
            return const PremiumEmpty(
              icon: Icons.task_alt_rounded,
              title: 'Rien à réviser aujourd\'hui',
              text: 'Chaque leçon validée revient après 1, 3, 7, 14, 30 puis 60 jours, '
                  'pour ne pas l\'oublier. Revenez demain.',
            );
          }
          final byModule = <String, List<ReviewEntry>>{};
          for (final e in due) {
            byModule.putIfAbsent(e.module, () => []).add(e);
          }
          return ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                'Refaites l\'exercice, ou relisez la leçon puis dites si vous vous en souvenez. '
                'Réussie, la révision revient plus tard ; « À revoir », elle revient demain.',
                style: _latin.copyWith(fontSize: 13, height: 1.45, color: P.muted),
              ),
            ),
            if (hifz.isNotEmpty) ...[
              _header('MÉMORISATION'),
              PremiumTile(
                leading: Icon(Icons.psychology_alt_outlined, color: P.gold),
                title: hifz.length == 1 ? '1 sourate à réviser' : '${hifz.length} sourates à réviser',
                subtitle: [for (final n in hifz.take(4)) sl<MushafRepository>().surahs[n - 1].englishName].join(' · ') +
                    (hifz.length > 4 ? '…' : ''),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HifzHomePage())),
              ),
            ],
            for (final m in _modules.keys)
              if (byModule[m] != null) ...[
                _header(_modules[m]!.$1.toUpperCase()),
                for (final e in byModule[m]!) _entry(e),
              ],
          ]);
        },
      ),
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: SectionTitle(t),
      );

  Widget _entry(ReviewEntry e) {
    final late = DateTime.now().difference(ReviewStore.instance.nextOf(e)).inDays;
    final when = late <= 0 ? 'Prévue aujourd\'hui' : 'En retard de $late jour${late > 1 ? 's' : ''}';
    if (e.module == 'usul') return _usulEntry(e, when);
    return FutureBuilder<LessonPlan?>(
      future: _plan(e.module),
      builder: (context, snap) {
        final p = snap.data;
        final i = p == null ? -1 : p.ids.indexOf(e.ref);
        final title = i >= 0 ? 'Leçon ${i + 1} · ${p!.titleOf(i)}' : 'Leçon ${e.ref}';
        return _card(
          e,
          icon: _modules[e.module]!.$2,
          title: title,
          when: when,
          exercise: i >= 0 && p!.quiz != null ? () => p.quiz!(i) : null,
          lesson: i >= 0 ? () => p!.page(i) : null,
        );
      },
    );
  }

  Widget _usulEntry(ReviewEntry e, String when) {
    // ref : « texte|langue|chapitre »
    final parts = e.ref.split('|');
    final text = parts.length == 3 ? usulTexts.where((t) => t.id == parts[0]).firstOrNull : null;
    final lang = parts.length == 3 ? UsulLang.values.where((l) => l.name == parts[1]).firstOrNull : null;
    final section = parts.length == 3 ? int.tryParse(parts[2]) : null;
    if (text == null || lang == null || section == null) return const SizedBox.shrink();
    return _card(
      e,
      icon: _modules['usul']!.$2,
      title: '${text.title} · chapitre ${section + 1}',
      when: when,
      exercise: () => _UsulExerciseLauncher(text: text, lang: lang, section: section),
      lesson: () => UsulReaderPage(text: text, lang: lang, initialSection: section),
    );
  }

  Widget _card(
    ReviewEntry e, {
    required IconData icon,
    required String title,
    required String when,
    Widget Function()? exercise,
    Widget Function()? lesson,
  }) {
    void open(Widget Function() page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page()));
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: P.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: P.goldLine, width: 0.8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, color: P.gold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: P.ink)),
              Text(when, style: _latin.copyWith(fontSize: 12, color: P.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (exercise != null)
            FilledButton.icon(
              onPressed: () => open(exercise),
              icon: const Icon(Icons.quiz_outlined, size: 18),
              label: const Text('Exercice', style: _latin),
            ),
          if (lesson != null)
            OutlinedButton.icon(
              onPressed: () => open(lesson),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('Relire', style: _latin),
            ),
          TextButton.icon(
            onPressed: () => ReviewStore.instance.result(e.module, e.ref, good: true),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Je m\'en souviens', style: _latin),
          ),
          TextButton.icon(
            onPressed: () => ReviewStore.instance.result(e.module, e.ref, good: false),
            icon: const Icon(Icons.replay_rounded, size: 18),
            label: const Text('À revoir', style: _latin),
          ),
        ]),
      ]),
    );
  }
}

/// Charge les chapitres du texte (déjà sur le téléphone) puis ouvre l'exercice.
class _UsulExerciseLauncher extends StatefulWidget {
  const _UsulExerciseLauncher({required this.text, required this.lang, required this.section});
  final UsulText text;
  final UsulLang lang;
  final int section;

  @override
  State<_UsulExerciseLauncher> createState() => _UsulExerciseLauncherState();
}

class _UsulExerciseLauncherState extends State<_UsulExerciseLauncher> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<UsulProvider>().load(widget.text, widget.lang));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<UsulProvider>();
    final sections = p.sections(widget.text, widget.lang);
    if (sections != null && widget.section < sections.length) {
      return UsulExercisePage(text: widget.text, lang: widget.lang, sections: sections, section: widget.section);
    }
    final error = p.error(widget.text, widget.lang);
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Exercice', color: const Color(0xFF3A4A6B)),
      body: Center(
        child: error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(error, textAlign: TextAlign.center, style: _latin.copyWith(color: P.muted)),
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}
