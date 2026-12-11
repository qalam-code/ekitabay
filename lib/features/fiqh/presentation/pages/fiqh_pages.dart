import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../injection_container.dart';
import '../../../../core/widgets/lesson_validation_note.dart';
import '../../../usul/presentation/pages/usul_book_page.dart';
import '../../data/fiqh_content.dart';
import '../../../../core/resume/resume_service.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get fiqhColor => P.tone(const Color(0xFF2F5D62));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
Color get _line => P.line;
const _latin = TextStyle(fontFamily: 'Roboto');
Color get _gold => P.tone(const Color(0xFFB8913A));
Color get _good => P.tone(const Color(0xFF2E7D32));
Color get _bad => P.tone(const Color(0xFFC62828));
Color get _verse => P.tone(const Color(0xFF1B6B3A));

/// Module Fiqh : les cinq piliers de l'islam, avec la purification.
/// Pour chaque pilier : des leçons courtes avec exercice, et les livres
/// complets à lire.
class FiqhHomePage extends StatefulWidget {
  const FiqhHomePage({super.key});

  @override
  State<FiqhHomePage> createState() => _FiqhHomePageState();
}

class _FiqhHomePageState extends State<FiqhHomePage> {
  final _repo = sl<FiqhContentRepository>();
  late Future<FiqhCourse> _future = _repo.course();
  Map<String, int> _scores = const {};

  @override
  void initState() {
    super.initState();
    _refreshScores();
  }

  Future<void> _refreshScores() async {
    final s = await _repo.scores();
    if (mounted) setState(() => _scores = s);
  }

  Future<void> _openLesson(FiqhCourse course, int index) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FiqhLessonPage(course: course, index: index)),
    );
    _refreshScores();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF2F5D62)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/fiqh.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Fiqh des piliers', style: _latin),
        ]),
      ),
      body: FutureBuilder<FiqhCourse>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            final e = '${snap.error}';
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    e.contains('404')
                        ? 'Les leçons ne sont pas encore publiées.'
                        : e.contains('CERT') || e.contains('Handshake')
                            ? 'Connexion refusée : ce réseau intercepte les échanges sécurisés. Essayez un autre réseau.'
                            : 'Téléchargement des leçons impossible. Vérifiez la connexion puis réessayez.',
                    textAlign: TextAlign.center,
                    style: _latin.copyWith(color: _bad),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: fiqhColor),
                    onPressed: () => setState(() => _future = _repo.course()),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Réessayer', style: _latin),
                  ),
                ]),
              ),
            );
          }
          final course = snap.data;
          if (course == null) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(color: fiqhColor),
                const SizedBox(height: 12),
                Text('Téléchargement des leçons…', style: _latin.copyWith(color: _muted)),
              ]),
            );
          }
          final done = course.lessons.where((l) => (_scores[l.id] ?? 0) >= 75).length;
          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                padding: const EdgeInsets.all(18),
                decoration: PremiumBannerDecoration(color: const Color(0xFF2F5D62), radius: 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Les piliers de l\'islam et de l\'adoration',
                      style: _latin.copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(
                    'Pour chaque pilier : des leçons courtes avec leurs preuves et un exercice '
                    '(validé à 75 %), puis les livres complets à lire.',
                    style: _latin.copyWith(fontSize: 13, height: 1.4, color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: course.lessons.isEmpty ? 0 : done / course.lessons.length,
                      minHeight: 8,
                      color: const Color(0xFFE9D7A6),
                      backgroundColor: Colors.white24,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('$done / ${course.lessons.length} leçons validées',
                      style: _latin.copyWith(fontSize: 12, color: Colors.white)),
                ]),
              ),
              for (final (n, pillar) in course.pillars.indexed) ..._pillar(course, n, pillar),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Text(course.credit, style: _latin.copyWith(fontSize: 12, height: 1.4, color: _muted)),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _pillar(FiqhCourse course, int n, FiqhPillar pillar) {
    final lessons = [
      for (final (i, l) in course.lessons.indexed)
        if (l.pillar == pillar.id) (i, l),
    ];
    final books = fiqhBooksFor(pillar.id);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
        child: Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: pillar.title.toUpperCase()),
                if (pillar.note != null)
                  TextSpan(
                      text: '  ·  ${pillar.note}',
                      style: const TextStyle(fontWeight: FontWeight.w400, letterSpacing: 0)),
              ]),
              style: _latin.copyWith(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: _muted),
            ),
          ),
          Text(pillar.arabic,
              textDirection: TextDirection.rtl, style: TextStyle(fontSize: 18, color: fiqhColor)),
        ]),
      ),
      for (final (i, l) in lessons)
        _Tile(
          leading: _Badge(number: i + 1, passed: (_scores[l.id] ?? 0) >= 75),
          title: l.title,
          subtitle: _scores[l.id] == null ? l.goal : '${l.goal}  ·  meilleur score : ${_scores[l.id]} %',
          onTap: () => _openLesson(course, i),
        ),
      for (final b in books)
        _Tile(
          leading: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFFF3EBD6), borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.menu_book_rounded, color: _gold, size: 20),
          ),
          title: b.title,
          subtitle: 'Livre · ${b.author}',
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => UsulBookPage(text: b))),
        ),
    ];
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.number, required this.passed});
  final int number;
  final bool passed;

  @override
  Widget build(BuildContext context) =>
      StarMedal(label: '$number', color: const Color(0xFF2F5D62), done: passed);
}

class _Tile extends StatelessWidget {
  const _Tile({required this.leading, required this.title, required this.subtitle, required this.onTap});
  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Material(
          color: P.card,
          shape: premiumCardShape(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration:
                  BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: P.goldLine, width: 0.8)),
              child: Row(children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: _ink)),
                    Text(subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _latin.copyWith(fontSize: 12, color: _muted)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: P.muted.withValues(alpha: 0.5)),
              ]),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Une leçon
// ---------------------------------------------------------------------------

class FiqhLessonPage extends StatelessWidget {
  const FiqhLessonPage({super.key, required this.course, required this.index});

  final FiqhCourse course;
  final int index;

  @override
  Widget build(BuildContext context) =>
      ResumeMarker(kind: 'fiqh_lesson', args: {'index': index}, child: Builder(builder: _resumable));

  Widget _resumable(BuildContext context) {
    final lesson = course.lessons[index];
    final hasNext = index < course.lessons.length - 1;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF2F5D62)),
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
            color: const Color(0xFF2F5D62),
            medal: '${index + 1}',
            kicker: 'Leçon ${index + 1} sur ${course.lessons.length}',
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
              color: fiqhColor,
              text: 'Cette leçon est validée quand vous réussissez l\'exercice en bas de page '
                  '(au moins 75 % de bonnes réponses). Vous pouvez le refaire autant de fois que nécessaire.',
            ),
          ],
          const SizedBox(height: 16),
          for (final b in lesson.blocks) ...[
            _BlockView(block: b),
            const SizedBox(height: 14),
          ],
          if (lesson.sources.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text('Sources : ${lesson.sources}',
                  style: _latin.copyWith(fontSize: 12, color: _muted, height: 1.4, fontStyle: FontStyle.italic)),
            ),
          if (lesson.quiz.isNotEmpty)
            GoldButton(
              icon: Icons.quiz_outlined,
              label: 'Faire l\'exercice (${lesson.quiz.length} questions)',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => FiqhQuizPage(lesson: lesson)),
              ),
            ),
          if (hasNext) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: fiqhColor,
                  side: BorderSide(color: P.goldLine),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  minimumSize: const Size.fromHeight(46)),
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => FiqhLessonPage(course: course, index: index + 1)),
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

class _BlockView extends StatelessWidget {
  const _BlockView({required this.block});
  final FiqhBlock block;

  static TextStyle get _body => TextStyle(fontFamily: 'Roboto', fontSize: 15, height: 1.55, color: _ink);

  @override
  Widget build(BuildContext context) {
    return switch (block) {
      FiqhText(:final fr) => Text(fr, style: _body),
      FiqhRule(:final fr) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFE9F1F1),
            borderRadius: BorderRadius.circular(14),
            border: Border(left: BorderSide(color: fiqhColor, width: 4)),
          ),
          child: Text(fr, style: _body.copyWith(fontWeight: FontWeight.w600)),
        ),
      FiqhNote(:final fr) => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFBF3E2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFEBD9AE)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline_rounded, color: _gold, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(fr, style: _body.copyWith(fontSize: 13.5, color: const Color(0xFF5A4A22)))),
          ]),
        ),
      FiqhEvidence(:final ar, :final fr, :final ref) => Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: P.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _verse.withValues(alpha: 0.35)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(ar,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 21, height: 1.9, color: _verse)),
            const SizedBox(height: 6),
            Text(fr, style: _body.copyWith(fontSize: 14, fontStyle: FontStyle.italic)),
            const SizedBox(height: 4),
            Text(ref, style: _latin.copyWith(fontSize: 12, color: _muted)),
          ]),
        ),
      FiqhList(:final title, :final items) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(title, style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: fiqhColor)),
            ),
          for (final (i, it) in items.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.only(top: 1),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFE4ECEC), borderRadius: BorderRadius.circular(7)),
                  child: Text('${i + 1}',
                      style: _latin.copyWith(fontSize: 12, fontWeight: FontWeight.w800, color: fiqhColor)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(it.fr, style: _body),
                    if (it.ar != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(it.ar!,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(fontSize: 17, color: fiqhColor, height: 1.6)),
                      ),
                    if (it.note != null)
                      Text(it.note!, style: _latin.copyWith(fontSize: 12.5, color: _muted)),
                  ]),
                ),
              ]),
            ),
        ]),
      FiqhTable(:final head, :final rows) => ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Table(
            border: TableBorder.all(color: P.goldLine, width: 0.8),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(color: fiqhColor),
                children: [
                  for (final h in head)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(h,
                          style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white)),
                    ),
                ],
              ),
              for (final (i, r) in rows.indexed)
                TableRow(
                  decoration: BoxDecoration(color: i.isEven ? P.card : const Color(0xFFF4F6F5)),
                  children: [
                    for (var c = 0; c < head.length; c++)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(c < r.length ? r[c] : '',
                            style: _latin.copyWith(
                                fontSize: 12.5,
                                height: 1.35,
                                color: _ink,
                                fontWeight: c == 0 ? FontWeight.w700 : FontWeight.w400)),
                      ),
                  ],
                ),
            ],
          ),
        ),
    };
  }
}

// ---------------------------------------------------------------------------
// Exercice
// ---------------------------------------------------------------------------

class FiqhQuizPage extends StatefulWidget {
  const FiqhQuizPage({super.key, required this.lesson});
  final FiqhLesson lesson;

  @override
  State<FiqhQuizPage> createState() => _FiqhQuizPageState();
}

class _FiqhQuizPageState extends State<FiqhQuizPage> {
  final _rnd = Random();
  late List<(FiqhQuestion, List<int>)> _questions;
  int _index = 0;
  int _score = 0;
  int? _picked;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    // Questions dans l'ordre, réponses mélangées.
    _questions = [
      for (final q in widget.lesson.quiz) (q, List.generate(q.options.length, (i) => i)..shuffle(_rnd)),
    ];
    _index = 0;
    _score = 0;
    _picked = null;
    _saved = false;
  }

  void _pick(int option) {
    if (_picked != null) return;
    final (q, _) = _questions[_index];
    final right = option == q.answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    setState(() {
      _picked = option;
      if (right) _score++;
    });
  }

  void _next() {
    setState(() {
      _index++;
      _picked = null;
    });
    if (_index >= _questions.length && !_saved) {
      _saved = true;
      final percent = (_score * 100 / _questions.length).round();
      sl<FiqhContentRepository>().saveScore(widget.lesson.id, percent);
    }
  }

  @override
  Widget build(BuildContext context) {
    final finished = _index >= _questions.length;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF2F5D62)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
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
              size: 56, color: passed ? _gold : fiqhColor),
          const SizedBox(height: 10),
          Text('$percent %',
              style: _latin.copyWith(fontSize: 34, fontWeight: FontWeight.w800, color: passed ? _good : _bad)),
          Text(
            passed
                ? 'Leçon validée, bārak Allāhu fīk !'
                : 'Relisez la leçon puis réessayez : il faut 75 % pour la valider.',
            textAlign: TextAlign.center,
            style: _latin.copyWith(fontSize: 14.5, color: _muted, height: 1.4),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: fiqhColor, minimumSize: const Size(220, 46)),
            onPressed: () => setState(_reset),
            icon: const Icon(Icons.replay_rounded),
            label: const Text('Recommencer', style: _latin),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Retour à la leçon', style: _latin.copyWith(color: fiqhColor)),
          ),
        ]),
      ),
    );
  }

  Widget _question() {
    final (q, order) = _questions[_index];
    final picked = _picked;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: _index / _questions.length,
            minHeight: 6,
            color: fiqhColor,
            backgroundColor: const Color(0xFFE4ECEC),
          ),
        ),
        const SizedBox(height: 6),
        Text('Question ${_index + 1} / ${_questions.length}', style: _latin.copyWith(fontSize: 12, color: _muted)),
        const SizedBox(height: 14),
        Text(q.question, style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: _ink, height: 1.4)),
        const SizedBox(height: 16),
        for (final o in order)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: picked == null
                  ? P.card
                  : o == q.answer
                      ? const Color(0xFFE3F1E4)
                      : o == picked
                          ? const Color(0xFFFBE4E4)
                          : P.card,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _pick(o),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: picked != null && o == q.answer
                          ? _good
                          : picked == o
                              ? _bad
                              : _line,
                    ),
                  ),
                  child: Row(children: [
                    Expanded(child: Text(q.options[o], style: _latin.copyWith(fontSize: 15, color: _ink))),
                    if (picked != null && o == q.answer) Icon(Icons.check_circle_rounded, color: _good),
                    if (picked == o && o != q.answer) Icon(Icons.cancel_rounded, color: _bad),
                  ]),
                ),
              ),
            ),
          ),
        if (picked != null) ...[
          const SizedBox(height: 8),
          Text(q.why, style: _latin.copyWith(fontSize: 13.5, color: _muted, height: 1.45)),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: fiqhColor, minimumSize: const Size.fromHeight(48)),
            onPressed: _next,
            child: Text(_index == _questions.length - 1 ? 'Voir le résultat' : 'Question suivante', style: _latin),
          ),
        ],
      ],
    );
  }
}
