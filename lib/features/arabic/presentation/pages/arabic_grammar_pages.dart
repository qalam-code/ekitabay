import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../injection_container.dart';
import '../../../../core/widgets/lesson_validation_note.dart';
import '../../data/arabic_content_repository.dart';
import 'arabic_home_page.dart';
import '../../../../core/resume/resume_service.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';
import '../../../../core/review/review_store.dart';

Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
Color get _line => P.line;
const _latin = TextStyle(fontFamily: 'Roboto');
Color get _good => P.tone(const Color(0xFF2E7D32));
Color get _bad => P.tone(const Color(0xFFC62828));

bool _hasArabic(String s) => RegExp(r'[؀-ۿ]').hasMatch(s);

/// Meilleur score de chaque leçon (en %), gardé sur l'appareil.
class _Progress {
  static const _key = 'arabic_lessons_score_v1';

  static Future<Map<String, int>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final e in prefs.getStringList(_key) ?? const <String>[])
        if (e.contains(':')) e.split(':').first: int.tryParse(e.split(':').last) ?? 0,
    };
  }

  static Future<void> save(String id, int percent) async {
    await ReviewStore.instance.result('arabic', id, good: percent >= 75);
    final all = await load();
    if ((all[id] ?? -1) >= percent) return;
    all[id] = percent;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [for (final e in all.entries) '${e.key}:${e.value}']);
  }
}

/// Charge un contenu GitHub et affiche attente / erreur / contenu.
class _Loader<T> extends StatefulWidget {
  const _Loader({required this.file, required this.parse, required this.builder});

  final String file;
  final T Function(Map<String, dynamic>) parse;
  final Widget Function(BuildContext, T) builder;

  @override
  State<_Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<_Loader<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<T> _load() async => widget.parse(await sl<ArabicContentRepository>().load(widget.file));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasData) return widget.builder(context, snap.data as T);
        if (snap.hasError) {
          final e = '${snap.error}';
          final msg = e.contains('CERT') || e.contains('Handshake')
              ? 'Connexion refusée : ce réseau intercepte les échanges sécurisés. '
                  'Essayez avec un autre réseau.'
              : e.contains('404')
                  ? 'Ce contenu n\'est pas encore publié.'
                  : 'Téléchargement impossible. Vérifiez la connexion puis réessayez.';
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(msg, textAlign: TextAlign.center, style: _latin.copyWith(color: _bad)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: arabicOlive),
                  onPressed: () => setState(() => _future = _load()),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Réessayer', style: _latin),
                ),
              ]),
            ),
          );
        }
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircularProgressIndicator(color: arabicOlive),
            const SizedBox(height: 12),
            Text('Téléchargement du contenu…', style: _latin.copyWith(color: _muted)),
          ]),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Niveau 5 : le cours
// ---------------------------------------------------------------------------

/// Liste des leçons de naḥw et de ṣarf.
class ArabicLessonsPage extends StatefulWidget {
  const ArabicLessonsPage({super.key});

  @override
  State<ArabicLessonsPage> createState() => _ArabicLessonsPageState();
}

class _ArabicLessonsPageState extends State<ArabicLessonsPage> {
  Map<String, int> _scores = const {};

  @override
  void initState() {
    super.initState();
    _refreshScores();
  }

  Future<void> _refreshScores() async {
    final s = await _Progress.load();
    if (mounted) setState(() => _scores = s);
  }

  Future<void> _open(ArabicCourse course, int index) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ArabicLessonPage(course: course, index: index)),
    );
    _refreshScores();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
        foregroundColor: P.onBar,
        title: const Text('Comprendre l\'arabe', style: _latin),
      ),
      body: _Loader<ArabicCourse>(
        file: 'lessons.json',
        parse: ArabicCourse.fromJson,
        builder: (context, course) {
          Widget section(String label, String part) {
            final items = [
              for (final (i, l) in course.lessons.indexed)
                if (l.part == part) (i, l),
            ];
            if (items.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: SectionTitle(label),
              ),
              for (final (i, l) in items)
                _LessonTile(
                  number: i + 1,
                  lesson: l,
                  score: _scores[l.id],
                  onTap: () => _open(course, i),
                ),
            ]);
          }

          final done = course.lessons.where((l) => (_scores[l.id] ?? 0) >= 75).length;
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                padding: const EdgeInsets.all(18),
                decoration:
                    PremiumBannerDecoration(color: const Color(0xFF5B6B2E), radius: 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Naḥw et ṣarf, pas à pas',
                      style: _latin.copyWith(
                          fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(
                    'Chaque leçon : une règle expliquée, des exemples à écouter, le vocabulaire, '
                    'puis un exercice. Une leçon est validée à partir de 75 % de bonnes réponses.',
                    style: _latin.copyWith(fontSize: 13, height: 1.4, color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: course.lessons.isEmpty ? 0 : done / course.lessons.length,
                      minHeight: 8,
                      color: const Color(0xFFF3E3B5),
                      backgroundColor: Colors.white24,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('$done / ${course.lessons.length} leçons validées',
                      style: _latin.copyWith(fontSize: 12, color: Colors.white)),
                ]),
              ),
              section('NAḤW · LA GRAMMAIRE (النَّحْو)', 'nahw'),
              section('ṢARF · LA MORPHOLOGIE (الصَّرْف)', 'sarf'),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Text(course.credit,
                    style: _latin.copyWith(fontSize: 12, height: 1.4, color: _muted)),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.number,
    required this.lesson,
    required this.score,
    required this.onTap,
  });

  final int number;
  final ArabicLesson lesson;
  final int? score;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final passed = (score ?? 0) >= 75;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Material(
        color: P.card,
        shape: premiumCardShape(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: P.goldLine, width: 0.8),
            ),
            child: Row(children: [
              StarMedal(label: '$number', color: const Color(0xFF5B6B2E), done: passed),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(lesson.title,
                      style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: _ink)),
                  Text(
                    score == null ? lesson.goal : '${lesson.goal}  ·  meilleur score : $score %',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _latin.copyWith(fontSize: 12, color: _muted),
                  ),
                ]),
              ),
              const SizedBox(width: 8),
              Text(lesson.arabic,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontSize: 16, color: arabicOlive)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Une leçon : explications, exemples (à écouter), vocabulaire, exercice.
class ArabicLessonPage extends StatelessWidget {
  const ArabicLessonPage({super.key, required this.course, required this.index});

  final ArabicCourse course;
  final int index;

  @override
  Widget build(BuildContext context) =>
      ResumeMarker(kind: 'arabic_lesson', args: {'index': index}, child: Builder(builder: _resumable));

  Widget _resumable(BuildContext context) {
    final lesson = course.lessons[index];
    final hasNext = index < course.lessons.length - 1;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(),
        backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Leçon ${index + 1}', style: _latin),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          PremiumHero(
            color: const Color(0xFF5B6B2E),
            medal: '${index + 1}',
            kicker: 'Leçon ${index + 1} · ${lesson.part == 'sarf' ? 'Ṣarf' : 'Naḥw'}',
            title: lesson.title,
            arabic: lesson.arabic,
          ),
          OverlapCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(children: [
              Icon(Icons.track_changes_rounded, color: P.gold, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Objectif : ', style: TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: lesson.goal),
                  ]),
                  style: _latin.copyWith(fontSize: 13.5, height: 1.4, color: _ink),
                ),
              ),
            ]),
          ),
          Transform.translate(
            offset: const Offset(0, -26),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (lesson.quiz.isNotEmpty) ...[
                  LessonValidationNote(
                    color: arabicOlive,
                    text: 'Cette leçon est validée quand vous réussissez l\'exercice en bas de page '
                        '(au moins 75 % de bonnes réponses). Vous pouvez le refaire autant de fois que nécessaire.',
                  ),
                  const SizedBox(height: 14),
                ],
                for (final b in lesson.blocks) ...[
                  _BlockView(block: b),
                  const SizedBox(height: 14),
                ],
                if (lesson.vocab.isNotEmpty) ...[
                  const _Heading('Vocabulaire · touchez pour écouter'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final v in lesson.vocab) _VocabChip(pair: v)],
                  ),
                  const SizedBox(height: 22),
                ],
                if (lesson.quiz.isNotEmpty)
                  GoldButton(
                    icon: Icons.quiz_outlined,
                    label: 'Faire l\'exercice (${lesson.quiz.length} questions)',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ArabicQuizPage(lesson: lesson)),
                    ),
                  ),
                if (hasNext) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: arabicOlive,
                        side: BorderSide(color: P.goldLine),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        minimumSize: const Size.fromHeight(46)),
                    onPressed: () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => ArabicLessonPage(course: course, index: index + 1)),
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: Text('Leçon suivante : ${course.lessons[index + 1].title}',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: _latin),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Texte français où les mots arabes ressortent (couleur du module, plus grands).
TextSpan _richFr(String text, TextStyle base) {
  final spans = <TextSpan>[];
  final arabicRun = RegExp(r'[\u0600-\u06FF][\u0600-\u06FF\u064B-\u065F\u0670\s]*[\u0600-\u06FF\u064B-\u065F\u0670]|[\u0600-\u06FF]');
  var last = 0;
  for (final m in arabicRun.allMatches(text)) {
    if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
    spans.add(TextSpan(
      text: m.group(0),
      style: TextStyle(
          fontFamily: 'UthmanicHafs',
          fontSize: (base.fontSize ?? 15) + 4,
          fontWeight: FontWeight.w700,
          color: arabicOlive),
    ));
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  return TextSpan(style: base, children: spans);
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SectionTitle(text.toUpperCase()),
      );
}

class _BlockView extends StatelessWidget {
  const _BlockView({required this.block});
  final LessonBlock block;

  @override
  Widget build(BuildContext context) {
    switch (block) {
      case LessonText(:final fr):
        return Text.rich(_richFr(fr, _latin.copyWith(fontSize: 15, height: 1.6, color: _ink)));
      case LessonRule(:final fr):
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: P.soft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: P.goldLine, width: 0.8),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('◆ RÈGLE',
                style: _latin.copyWith(
                    fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3,
                    color: P.dark ? P.gold : const Color(0xFF9A7B3C))),
            const SizedBox(height: 6),
            Text.rich(_richFr(fr, _latin.copyWith(fontSize: 14.5, height: 1.55, color: _ink))),
          ]),
        );
      case LessonExamples(:final items):
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Heading('Exemples · touchez pour écouter'),
          for (final e in items) _ExampleCard(pair: e),
        ]);
      case LessonTable(:final head, :final rows):
        return Container(
          decoration: BoxDecoration(
            color: P.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: P.goldLine, width: 0.8),
          ),
          child: Column(children: [
            if (head.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFFF3F1E8),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                ),
                child: Row(children: [
                  for (final h in head)
                    Expanded(
                      child: Text(h,
                          style: _latin.copyWith(
                              fontSize: 12, fontWeight: FontWeight.w700, color: _muted)),
                    ),
                ]),
              ),
            for (final r in rows)
              InkWell(
                onTap: () {
                  final ar = r.firstWhere(_hasArabic, orElse: () => '');
                  if (ar.isNotEmpty) speakArabic(context, ar);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: _line))),
                  child: Row(children: [
                    for (final c in r)
                      Expanded(
                        child: _hasArabic(c) && !RegExp('[A-Za-z]').hasMatch(c)
                            ? Text(c,
                                textDirection: TextDirection.rtl,
                                textAlign: TextAlign.start,
                                style: TextStyle(fontSize: 20, color: _ink, height: 1.6))
                            : Text(c, style: _latin.copyWith(fontSize: 13.5, color: _ink)),
                      ),
                  ]),
                ),
              ),
          ]),
        );
    }
  }
}

class _ExampleCard extends StatelessWidget {
  const _ExampleCard({required this.pair});
  final ArabicPair pair;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: P.card,
        shape: premiumCardShape(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => speakArabic(context, pair.ar.replaceAll('←', '،')),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.volume_up_rounded, size: 20, color: arabicOlive),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(pair.ar,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 23, color: _ink, height: 1.7)),
                ),
              ]),
              Text(pair.fr, style: _latin.copyWith(fontSize: 13.5, color: _muted)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _VocabChip extends StatelessWidget {
  const _VocabChip({required this.pair});
  final ArabicPair pair;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => speakArabic(context, pair.ar),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: arabicOlive.withValues(alpha: P.dark ? 0.22 : 0.10),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(pair.ar,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontSize: 19, color: _ink, height: 1.6)),
          const SizedBox(width: 8),
          Text(pair.fr, style: _latin.copyWith(fontSize: 12, color: _muted)),
        ]),
      ),
    );
  }
}

/// Exercice d'une leçon : une question à la fois, réponses mélangées,
/// explication après chaque réponse, score à la fin.
class ArabicQuizPage extends StatefulWidget {
  const ArabicQuizPage({super.key, required this.lesson});
  final ArabicLesson lesson;

  @override
  State<ArabicQuizPage> createState() => _ArabicQuizPageState();
}

class _ArabicQuizPageState extends State<ArabicQuizPage> {
  final _rnd = Random();
  late List<QuizQuestion> _questions;
  late List<int> _order; // ordre d'affichage des réponses de la question en cours
  int _index = 0;
  int _score = 0;
  int? _picked;

  @override
  void initState() {
    super.initState();
    _questions = [...widget.lesson.quiz]..shuffle(_rnd);
    _shuffle();
  }

  void _shuffle() {
    _order = List.generate(_questions[_index].options.length, (i) => i)..shuffle(_rnd);
    _picked = null;
  }

  void _pick(int option) {
    if (_picked != null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _picked = option;
      if (option == _questions[_index].answer) _score++;
    });
  }

  void _next() {
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _shuffle();
      });
    } else {
      final percent = (_score * 100 / _questions.length).round();
      _Progress.save(widget.lesson.id, percent);
      setState(() => _index = _questions.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final finished = _index >= _questions.length;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
        foregroundColor: P.onBar,
        title: Text(widget.lesson.title, style: _latin.copyWith(fontSize: 16)),
      ),
      body: finished ? _result() : _question(),
    );
  }

  Widget _result() {
    final percent = (_score * 100 / _questions.length).round();
    final passed = percent >= 75;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(passed ? Icons.emoji_events_rounded : Icons.replay_rounded,
              size: 64, color: passed ? arabicOlive : _muted),
          const SizedBox(height: 12),
          Text('$_score / ${_questions.length}  ·  $percent %',
              style: _latin.copyWith(fontSize: 22, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 8),
          Text(
            passed
                ? 'Leçon validée, bārak Allāhu fīk !'
                : 'Relisez la leçon puis réessayez : il faut 75 % pour la valider.',
            textAlign: TextAlign.center,
            style: _latin.copyWith(fontSize: 14, color: _muted, height: 1.4),
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: arabicOlive, minimumSize: const Size.fromHeight(48)),
            onPressed: () => Navigator.pop(context),
            child: const Text('Revenir à la leçon', style: _latin),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() {
              _questions.shuffle(_rnd);
              _index = 0;
              _score = 0;
              _shuffle();
            }),
            child: Text('Recommencer', style: _latin.copyWith(color: arabicOlive)),
          ),
        ]),
      ),
    );
  }

  Widget _question() {
    final q = _questions[_index];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: (_index + 1) / _questions.length,
            minHeight: 6,
            color: arabicOlive,
            backgroundColor: const Color(0xFFE6E3D6),
          ),
        ),
        const SizedBox(height: 6),
        Text('Question ${_index + 1} / ${_questions.length}',
            style: _latin.copyWith(fontSize: 12, color: _muted)),
        const SizedBox(height: 14),
        Text(q.question,
            style: _latin.copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: _ink, height: 1.4)),
        const SizedBox(height: 16),
        for (final i in _order)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _OptionButton(
              text: q.options[i],
              state: _picked == null
                  ? _OptionState.idle
                  : i == q.answer
                      ? _OptionState.correct
                      : i == _picked
                          ? _OptionState.wrong
                          : _OptionState.dimmed,
              onTap: () => _pick(i),
            ),
          ),
        if (_picked != null) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _picked == q.answer ? const Color(0xFFE8F3E8) : const Color(0xFFFBEAEA),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${_picked == q.answer ? 'Juste !' : 'Pas tout à fait.'} ${q.why}',
              style: _latin.copyWith(fontSize: 14, height: 1.45, color: _ink),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: arabicOlive, minimumSize: const Size.fromHeight(48)),
            onPressed: _next,
            child: Text(_index < _questions.length - 1 ? 'Question suivante' : 'Voir le résultat',
                style: _latin),
          ),
        ],
      ],
    );
  }
}

enum _OptionState { idle, correct, wrong, dimmed }

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.text, required this.state, required this.onTap});

  final String text;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border) = switch (state) {
      _OptionState.correct => (const Color(0xFFE8F3E8), _good),
      _OptionState.wrong => (const Color(0xFFFBEAEA), _bad),
      _OptionState.dimmed => (Colors.white, _line),
      _OptionState.idle => (Colors.white, _line),
    };
    final arabic = _hasArabic(text) && !RegExp('[A-Za-z]').hasMatch(text);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: state == _OptionState.idle ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: state == _OptionState.idle ? 1 : 2),
          ),
          child: Row(children: [
            Expanded(
              child: Text(
                text,
                textDirection: arabic ? TextDirection.rtl : null,
                textAlign: arabic ? TextAlign.right : TextAlign.left,
                style: arabic
                    ? TextStyle(
                        fontSize: 22,
                        height: 1.6,
                        color: state == _OptionState.dimmed ? P.muted.withValues(alpha: 0.7) : _ink)
                    : _latin.copyWith(
                        fontSize: 15,
                        color: state == _OptionState.dimmed ? P.muted.withValues(alpha: 0.7) : _ink),
              ),
            ),
            if (state == _OptionState.correct)
              Icon(Icons.check_circle_rounded, color: _good)
            else if (state == _OptionState.wrong)
              Icon(Icons.cancel_rounded, color: _bad),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Niveau 6 : l'Ājurrūmiyya
// ---------------------------------------------------------------------------

/// Sommaire du texte classique bilingue.
class ClassicTextPage extends StatelessWidget {
  const ClassicTextPage({super.key, this.file = 'ajurrumiyya.json'});

  final String file;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
        foregroundColor: P.onBar,
        title: const Text('Grammaire classique', style: _latin),
      ),
      body: _Loader<ClassicText>(
        file: file,
        parse: ClassicText.fromJson,
        builder: (context, text) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            Text(text.arabicTitle,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: 28, color: arabicOlive, height: 1.6)),
            Text(text.title,
                textAlign: TextAlign.center,
                style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
            Text(text.author,
                textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 13, color: _muted)),
            const SizedBox(height: 10),
            Text(
              'Le texte de grammaire que l\'on apprenait par cœur juste après le Coran. '
              'Chaque paragraphe en arabe vocalisé, suivi de sa traduction.',
              textAlign: TextAlign.center,
              style: _latin.copyWith(fontSize: 13, height: 1.4, color: _muted),
            ),
            const SizedBox(height: 16),
            for (final (i, c) in text.chapters.indexed)
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ClassicChapterPage(text: text, index: i)),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _line))),
                  child: Row(children: [
                    StarMedal(label: '${i + 1}', color: const Color(0xFF5B6B2E), size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(c.fr, style: _latin.copyWith(fontSize: 14.5, color: _ink)),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(c.ar,
                          textDirection: TextDirection.rtl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 17, color: arabicOlive)),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 16),
            Text(text.credit, style: _latin.copyWith(fontSize: 12, height: 1.4, color: _muted)),
          ],
        ),
      ),
    );
  }
}

/// Un chapitre : chaque paragraphe en arabe (touchez pour écouter), puis sa traduction.
class ClassicChapterPage extends StatefulWidget {
  const ClassicChapterPage({super.key, required this.text, required this.index});

  final ClassicText text;
  final int index;

  @override
  State<ClassicChapterPage> createState() => _ClassicChapterPageState();
}

class _ClassicChapterPageState extends State<ClassicChapterPage> {
  bool _translation = true;

  @override
  Widget build(BuildContext context) {
    final chapter = widget.text.chapters[widget.index];
    final hasNext = widget.index < widget.text.chapters.length - 1;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Chapitre ${widget.index + 1} / ${widget.text.chapters.length}',
            style: _latin.copyWith(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: _translation ? 'Masquer la traduction' : 'Afficher la traduction',
            icon: Icon(_translation ? Icons.translate_rounded : Icons.subtitles_off_outlined),
            onPressed: () => setState(() => _translation = !_translation),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          PremiumHero(
            color: const Color(0xFF5B6B2E),
            medal: '${widget.index + 1}',
            kicker: '${widget.text.title} · chapitre ${widget.index + 1}',
            title: chapter.fr,
            arabic: chapter.ar,
            overlap: 0,
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final p in chapter.paragraphs)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                color: P.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: P.goldLine, width: 0.8),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                InkWell(
                  onTap: () => speakArabic(context, p.ar),
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: '${p.ar}\n${p.fr}'));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Paragraphe copié', style: _latin),
                        duration: Duration(seconds: 1)));
                  },
                  child: Text(p.ar,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.justify,
                      style: TextStyle(fontSize: 22, height: 2.0, color: _ink)),
                ),
                if (_translation) ...[
                  Divider(height: 18, color: _line),
                  Text(p.fr, style: _latin.copyWith(fontSize: 14.5, height: 1.5, color: _muted)),
                ],
              ]),
            ),
          if (hasNext) ...[
            const SizedBox(height: 4),
            GoldButton(
              label: 'Chapitre suivant : ${widget.text.chapters[widget.index + 1].fr}',
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                    builder: (_) => ClassicChapterPage(text: widget.text, index: widget.index + 1)),
              ),
            ),
          ],
            ]),
          ),
        ],
      ),
    );
  }
}
