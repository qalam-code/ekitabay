import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/review/review_store.dart';
import '../../core/theme/palette.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../injection_container.dart';
import '../hifz/data/review_schedule.dart';
import '../hifz/presentation/hifz_provider.dart';
import '../hifz/presentation/pages/hifz_home_page.dart';
import '../mushaf/data/mushaf_repository.dart';
import '../usul/data/usul_repository.dart';
import '../usul/presentation/pages/usul_exercise_page.dart';
import '../usul/presentation/pages/usul_reader_page.dart';
import '../usul/presentation/usul_provider.dart';
import '../wird/data/wird_lessons.dart';
import 'review_count.dart';
import 'review_settings_page.dart';

const _green = Color(0xFF006437);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Modules : nom, icône et couleur (celle du module sur l'accueil).
const _modules = <String, (String, IconData, Color)>{
  'hifz': ('Mémorisation', Icons.psychology_alt_outlined, Color(0xFF4B3B8F)),
  'usul': ('Usul', Icons.account_balance_outlined, Color(0xFF3A4A6B)),
  'tajwid': ('Tajwid', Icons.record_voice_over_rounded, Color(0xFF8E2F3C)),
  'fiqh': ('Fiqh', Icons.mosque_outlined, Color(0xFF2F5D62)),
  'arabic': ('Arabe', Icons.translate_rounded, Color(0xFF5B6B2E)),
};

const _dayShort = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
const _dayLong = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _months = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

/// « Mes révisions » : ce qui revient aujourd'hui, la semaine à venir, et
/// pour chaque leçon l'exercice ou la relecture en un geste.
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  final _plans = <String, Future<LessonPlan?>>{};
  int _sel = 0; // jour choisi dans la bande (0 = aujourd'hui)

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

  /// Nombre de révisions par module, pour le jour [d] (0 = aujourd'hui).
  Map<String, int> _countsOn(int d) {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day + d);
    final lessons = d == 0 ? ReviewStore.instance.due() : ReviewStore.instance.plannedOn(day);
    final surahs = d == 0 ? hifzDue() : hifzPlannedOn(day);
    return {
      if (surahs.isNotEmpty) 'hifz': surahs.length,
      for (final m in _modules.keys)
        if (lessons.any((e) => e.module == m)) m: lessons.where((e) => e.module == m).length,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Mes révisions', color: _green, actions: [
        IconButton(
          tooltip: 'Réglages des révisions',
          icon: const Icon(Icons.tune_rounded),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewSettingsPage())),
        ),
      ]),
      body: ListenableBuilder(
        listenable: Listenable.merge([ReviewStore.instance, ReviewSchedule.instance, sl<HifzProvider>()]),
        builder: (context, _) {
          final store = ReviewStore.instance;
          final due = store.due();
          final hifz = hifzDue();
          final todo = due.length + hifz.length;
          final done = store.doneToday;
          final byModule = <String, List<ReviewEntry>>{};
          for (final e in due) {
            byModule.putIfAbsent(e.module, () => []).add(e);
          }
          return ListView(padding: const EdgeInsets.only(bottom: 28), children: [
            PremiumHero(
              color: _green,
              medal: todo == 0 ? '✓' : '$todo',
              kicker: done > 0 ? 'Aujourd\'hui · $done faite${done > 1 ? 's' : ''}' : 'Aujourd\'hui',
              title: todo == 0
                  ? (done > 0 ? 'Tout est révisé, bravo' : 'Rien à réviser aujourd\'hui')
                  : '$todo révision${todo > 1 ? 's' : ''} à faire',
              overlap: 40,
            ),
            OverlapCard(overlap: 40, padding: const EdgeInsets.fromLTRB(10, 12, 10, 12), child: _week()),
            Transform.translate(
              offset: const Offset(0, -24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (todo == 0)
                  _emptyToday(done)
                else ...[
                  const SectionTitle('À FAIRE AUJOURD\'HUI', padding: EdgeInsets.fromLTRB(20, 4, 20, 10)),
                  if (hifz.isNotEmpty) _hifzCard(hifz),
                  for (final m in _modules.keys)
                    for (final e in byModule[m] ?? const <ReviewEntry>[]) _entry(e),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 2, 22, 0),
                    child: Text(
                      'Réussie, une révision revient plus tard ; « À revoir », elle revient demain.',
                      textAlign: TextAlign.center,
                      style: _latin.copyWith(fontSize: 12, height: 1.4, color: P.muted),
                    ),
                  ),
                ],
              ]),
            ),
          ]);
        },
      ),
    );
  }

  // --- semaine ---

  Widget _week() {
    final now = DateTime.now();
    final counts = [for (var d = 0; d < 7; d++) _countsOn(d)];
    final totals = [for (final c in counts) c.values.fold<int>(0, (a, b) => a + b)];
    final sel = counts[_sel];
    final day = DateTime(now.year, now.month, now.day + _sel);
    final label = _sel == 0
        ? 'Aujourd\'hui'
        : _sel == 1
            ? 'Demain'
            : '${_dayLong[day.weekday - 1][0].toUpperCase()}${_dayLong[day.weekday - 1].substring(1)} ${day.day} ${_months[day.month - 1]}';
    final preset = ReviewStore.presets[ReviewStore.instance.preset]!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        for (var d = 0; d < 7; d++) Expanded(child: _dayChip(d, DateTime(now.year, now.month, now.day + d), totals[d])),
      ]),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          totals[_sel] == 0
              ? '$label · aucune révision'
              : '$label · ${totals[_sel]} révision${totals[_sel] > 1 ? 's' : ''}',
          style: _latin.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: P.ink),
        ),
      ),
      if (sel.isNotEmpty) ...[
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in sel.entries) _modulePill(e.key, e.value),
          ]),
        ),
      ],
      const SizedBox(height: 10),
      Divider(height: 1, color: P.line),
      InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewSettingsPage())),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 2),
          child: Row(children: [
            Icon(Icons.timelapse_rounded, size: 18, color: P.gold),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Rythme ${preset.$1.toLowerCase()} · ${preset.$3.join(', ')} jours',
                  style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
            ),
            Text('Modifier', style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: P.gold)),
          ]),
        ),
      ),
    ]);
  }

  Widget _dayChip(int d, DateTime day, int n) {
    final on = d == _sel;
    final bg = on ? P.moduleBar(_green) : Colors.transparent;
    final fg = on ? P.onBar : P.ink;
    return GestureDetector(
      onTap: () => setState(() => _sel = d),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: on ? Colors.transparent : P.goldLine, width: 0.8),
        ),
        child: Column(children: [
          Text(d == 0 ? 'Auj.' : _dayShort[day.weekday - 1],
              style: _latin.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: on ? P.onBar : P.muted)),
          const SizedBox(height: 2),
          Text('${day.day}', style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: fg)),
          const SizedBox(height: 4),
          Container(
            constraints: const BoxConstraints(minWidth: 20),
            height: 18,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: n == 0 ? Colors.transparent : (on ? P.gold : P.soft),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(n == 0 ? '·' : '$n',
                style: _latin.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: n == 0 ? P.muted : (on ? Colors.white : P.gold))),
          ),
        ]),
      ),
    );
  }

  Widget _modulePill(String m, int n) {
    final (name, icon, color) = _modules[m]!;
    final c = P.tone(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: c),
        const SizedBox(width: 5),
        Text('$name $n', style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: c)),
      ]),
    );
  }

  // --- aujourd'hui ---

  Widget _emptyToday(int done) => Container(
        margin: const EdgeInsets.fromLTRB(14, 4, 14, 0),
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
        decoration: BoxDecoration(
          color: P.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: P.goldLine, width: 0.8),
        ),
        child: Column(children: [
          StarMedal(label: '', color: _green, gold: true, size: 52),
          const SizedBox(height: 12),
          Text(done > 0 ? 'Révisions du jour terminées' : 'Rien à réviser aujourd\'hui',
              textAlign: TextAlign.center,
              style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: P.ink)),
          const SizedBox(height: 6),
          Text(
            'Chaque exercice réussi (ou leçon de tajwid apprise) revient ici au bon moment, '
            'pour ne pas l\'oublier. Touchez un jour de la semaine pour voir ce qui arrive.',
            textAlign: TextAlign.center,
            style: _latin.copyWith(fontSize: 13, height: 1.45, color: P.muted),
          ),
        ]),
      );

  Widget _hifzCard(List<int> hifz) {
    final surahs = sl<MushafRepository>().surahs;
    return _shell(
      module: 'hifz',
      title: hifz.length == 1 ? '1 sourate à réviser' : '${hifz.length} sourates à réviser',
      subtitle: [for (final n in hifz.take(4)) surahs[n - 1].englishName].join(' · ') + (hifz.length > 4 ? '…' : ''),
      actions: [
        _primary(Icons.play_arrow_rounded, 'Réviser',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HifzHomePage()))),
      ],
    );
  }

  Widget _entry(ReviewEntry e) {
    final late = DateTime.now().difference(ReviewStore.instance.nextOf(e)).inDays;
    final when = late <= 0 ? 'Prévue aujourd\'hui' : 'En retard de $late jour${late > 1 ? 's' : ''}';
    if (e.module == 'usul') return _usulEntry(e, when, late > 0);
    return FutureBuilder<LessonPlan?>(
      future: _plan(e.module),
      builder: (context, snap) {
        final p = snap.data;
        final i = p == null ? -1 : p.ids.indexOf(e.ref);
        return _card(
          e,
          title: i >= 0 ? p!.titleOf(i) : 'Leçon',
          kicker: i >= 0 ? 'Leçon ${i + 1}' : null,
          when: when,
          late: late > 0,
          exercise: i >= 0 && p!.quiz != null ? () => p.quiz!(i) : null,
          lesson: i >= 0 ? () => p!.page(i) : null,
        );
      },
    );
  }

  Widget _usulEntry(ReviewEntry e, String when, bool late) {
    // ref : « texte|langue|chapitre »
    final parts = e.ref.split('|');
    final text = parts.length == 3 ? usulTexts.where((t) => t.id == parts[0]).firstOrNull : null;
    final lang = parts.length == 3 ? UsulLang.values.where((l) => l.name == parts[1]).firstOrNull : null;
    final section = parts.length == 3 ? int.tryParse(parts[2]) : null;
    if (text == null || lang == null || section == null) return const SizedBox.shrink();
    return _card(
      e,
      title: text.title,
      kicker: 'Chapitre ${section + 1}',
      when: when,
      late: late,
      exercise: () => _UsulExerciseLauncher(text: text, lang: lang, section: section),
      lesson: () => UsulReaderPage(text: text, lang: lang, initialSection: section),
    );
  }

  Widget _card(
    ReviewEntry e, {
    required String title,
    String? kicker,
    required String when,
    required bool late,
    Widget Function()? exercise,
    Widget Function()? lesson,
  }) {
    void open(Widget Function() page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page()));
    return _shell(
      module: e.module,
      kicker: kicker,
      title: title,
      subtitle: when,
      late: late,
      actions: [
        if (exercise != null)
          _primary(Icons.quiz_outlined, 'Exercice', () => open(exercise))
        else if (lesson != null)
          _primary(Icons.menu_book_outlined, 'Relire', () => open(lesson)),
        if (exercise != null && lesson != null)
          _secondary(Icons.menu_book_outlined, 'Relire', P.gold, () => open(lesson)),
        _secondary(Icons.check_rounded, 'Je m\'en souviens', P.tone(const Color(0xFF2E7D32)),
            () => ReviewStore.instance.result(e.module, e.ref, good: true)),
        _secondary(Icons.replay_rounded, 'À revoir', P.tone(const Color(0xFFB3261E)),
            () => ReviewStore.instance.result(e.module, e.ref, good: false)),
      ],
    );
  }

  /// Carte d'une révision : pastille du module, titre, puis les boutons.
  Widget _shell({
    required String module,
    String? kicker,
    required String title,
    required String subtitle,
    bool late = false,
    required List<Widget> actions,
  }) {
    final (name, icon, color) = _modules[module]!;
    final c = P.tone(color);
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      decoration: BoxDecoration(
        color: P.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: P.goldLine, width: 0.8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: P.moduleBar(color), borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, color: const Color(0xFFF3E3B5), size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((kicker == null ? name : '$name · $kicker').toUpperCase(),
                    style: _latin.copyWith(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: c)),
                const SizedBox(height: 2),
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _latin.copyWith(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w700, color: P.ink)),
                const SizedBox(height: 3),
                Row(children: [
                  Icon(late ? Icons.schedule_rounded : Icons.today_rounded,
                      size: 14, color: late ? P.tone(const Color(0xFFB3261E)) : P.muted),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _latin.copyWith(
                            fontSize: 12, color: late ? P.tone(const Color(0xFFB3261E)) : P.muted)),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: P.soft.withValues(alpha: 0.55),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(18)),
          ),
          child: Wrap(spacing: 8, runSpacing: 8, children: actions),
        ),
      ]),
    );
  }

  Widget _primary(IconData icon, String label, VoidCallback onTap) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: P.moduleBar(_green),
          foregroundColor: P.onBar,
          visualDensity: VisualDensity.compact,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label, style: _latin.copyWith(fontWeight: FontWeight.w700)),
      );

  Widget _secondary(IconData icon, String label, Color color, VoidCallback onTap) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withValues(alpha: 0.45)),
          visualDensity: VisualDensity.compact,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 17),
        label: Text(label, style: _latin.copyWith(fontSize: 13)),
      );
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
