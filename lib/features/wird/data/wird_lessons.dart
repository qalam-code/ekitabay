import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../injection_container.dart';
import '../../arabic/data/arabic_content_repository.dart';
import '../../arabic/presentation/pages/arabic_grammar_pages.dart';
import '../../fiqh/data/fiqh_content.dart';
import '../../fiqh/presentation/pages/fiqh_pages.dart';
import '../../tajwid/data/tajwid_lessons.dart';
import '../../tajwid/presentation/pages/tajwid_lesson_page.dart';
import '../../tajwid/presentation/tajwid_provider.dart';
import '../../../core/review/review_store.dart';

/// Cours proposés pour un wird « Leçon ».
const lessonModules = {
  'fiqh': 'Fiqh des piliers',
  'arabic': 'Arabe : naḥw et ṣarf',
  'tajwid': 'Tajwid',
};

/// Avancement d'un cours : leçons validées, total, et leçon à reprendre.
class LessonPlan {
  const LessonPlan({
    required this.done,
    required this.total,
    required this.next,
    required this.page,
    required this.titleOf,
    required this.markDone,
    this.quiz,
    this.ok = const [],
    this.ids = const [],
  });

  /// Identifiant de chaque leçon (pour les révisions).
  final List<String> ids;

  /// Leçon par leçon : validée ou non.
  final List<bool> ok;
  final int done;
  final int total;

  /// Première leçon non validée (la dernière si tout est fait).
  final int next;
  final Widget Function(int index) page;

  /// Titre de la leçon.
  final String Function(int index) titleOf;

  /// Valide la leçon sans passer par l'exercice.
  final Future<void> Function(int index) markDone;

  /// Exercice de la leçon (valide la leçon à 75 %), s'il existe.
  final Widget Function(int index)? quiz;

  String nextLabel(int i) => 'Leçon ${i + 1}';
}

/// Avancement du cours [module] ; télécharge son contenu si besoin.
Future<LessonPlan> lessonPlan(String module) async {
  switch (module) {
    case 'fiqh':
      final repo = sl<FiqhContentRepository>();
      final course = await repo.course();
      final scores = await repo.scores();
      final ok = [for (final l in course.lessons) (scores[l.id] ?? 0) >= 75];
      return _plan(
        ok,
        ids: [for (final l in course.lessons) l.id],
        (i) => FiqhLessonPage(course: course, index: i),
        titleOf: (i) => course.lessons[i].title,
        markDone: (i) => repo.saveScore(course.lessons[i].id, 100),
        quiz: (i) => FiqhQuizPage(lesson: course.lessons[i]),
      );
    case 'arabic':
      final course = ArabicCourse.fromJson(await sl<ArabicContentRepository>().load('lessons.json'));
      final prefs = await SharedPreferences.getInstance();
      final scores = {
        for (final e in prefs.getStringList('arabic_lessons_score_v1') ?? const <String>[])
          if (e.contains(':')) e.split(':').first: int.tryParse(e.split(':').last) ?? 0,
      };
      final ok = [for (final l in course.lessons) (scores[l.id] ?? 0) >= 75];
      return _plan(
        ok,
        ids: [for (final l in course.lessons) l.id],
        (i) => ArabicLessonPage(course: course, index: i),
        titleOf: (i) => course.lessons[i].title,
        markDone: (i) async {
          final p = await SharedPreferences.getInstance();
          scores[course.lessons[i].id] = 100;
          await ReviewStore.instance.result('arabic', course.lessons[i].id, good: true);
          await p.setStringList('arabic_lessons_score_v1', [for (final e in scores.entries) '${e.key}:${e.value}']);
        },
        quiz: (i) => ArabicQuizPage(lesson: course.lessons[i]),
      );
    default: // tajwid
      final t = sl<TajwidProvider>();
      final ok = [for (final l in tajwidLessons) t.isDone(l.id)];
      return _plan(
        ok,
        ids: [for (final l in tajwidLessons) l.id],
        (i) => TajwidLessonPage(index: i),
        titleOf: (i) => tajwidLessons[i].title,
        markDone: (i) async {
          if (!t.isDone(tajwidLessons[i].id)) await t.toggle(tajwidLessons[i].id);
        },
      );
  }
}

LessonPlan _plan(
  List<bool> ok,
  Widget Function(int) page, {
  required String Function(int) titleOf,
  required Future<void> Function(int) markDone,
  Widget Function(int)? quiz,
  List<String> ids = const [],
}) {
  final first = ok.indexWhere((x) => !x);
  return LessonPlan(
    done: ok.where((x) => x).length,
    total: ok.length,
    next: first >= 0 ? first : (ok.isEmpty ? 0 : ok.length - 1),
    page: page,
    titleOf: titleOf,
    markDone: markDone,
    quiz: quiz,
    ok: ok,
    ids: ids,
  );
}
