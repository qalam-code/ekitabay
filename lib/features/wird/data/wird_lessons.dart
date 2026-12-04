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

/// Cours proposés pour un wird « Leçon ».
const lessonModules = {
  'fiqh': 'Fiqh des piliers',
  'arabic': 'Arabe : naḥw et ṣarf',
  'tajwid': 'Tajwid',
};

/// Avancement d'un cours : leçons validées, total, et leçon à reprendre.
class LessonPlan {
  const LessonPlan({required this.done, required this.total, required this.next, required this.page});
  final int done;
  final int total;

  /// Première leçon non validée (la dernière si tout est fait).
  final int next;
  final Widget Function(int index) page;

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
      return _plan(ok, (i) => FiqhLessonPage(course: course, index: i));
    case 'arabic':
      final course = ArabicCourse.fromJson(await sl<ArabicContentRepository>().load('lessons.json'));
      final prefs = await SharedPreferences.getInstance();
      final scores = {
        for (final e in prefs.getStringList('arabic_lessons_score_v1') ?? const <String>[])
          if (e.contains(':')) e.split(':').first: int.tryParse(e.split(':').last) ?? 0,
      };
      final ok = [for (final l in course.lessons) (scores[l.id] ?? 0) >= 75];
      return _plan(ok, (i) => ArabicLessonPage(course: course, index: i));
    default: // tajwid
      final t = sl<TajwidProvider>();
      final ok = [for (final l in tajwidLessons) t.isDone(l.id)];
      return _plan(ok, (i) => TajwidLessonPage(index: i));
  }
}

LessonPlan _plan(List<bool> ok, Widget Function(int) page) {
  final first = ok.indexWhere((x) => !x);
  return LessonPlan(
    done: ok.where((x) => x).length,
    total: ok.length,
    next: first >= 0 ? first : (ok.isEmpty ? 0 : ok.length - 1),
    page: page,
  );
}
