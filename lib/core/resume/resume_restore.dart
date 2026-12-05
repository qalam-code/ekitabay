import 'package:flutter/material.dart';

import '../../features/adhkar/presentation/adhkar_provider.dart';
import '../../features/adhkar/presentation/pages/adhkar_category_page.dart';
import '../../features/arabic/data/arabic_content_repository.dart';
import '../../features/arabic/presentation/pages/arabic_grammar_pages.dart';
import '../../features/bookmarks/bookmarks_provider.dart';
import '../../features/fiqh/data/fiqh_content.dart';
import '../../features/fiqh/presentation/pages/fiqh_pages.dart';
import '../../features/hadith/data/hadith_repository.dart';
import '../../features/hadith/presentation/pages/hadith_book_page.dart';
import '../../features/hifz/presentation/pages/hifz_surah_page.dart';
import '../../features/home/app_modules.dart';
import '../../features/mushaf/presentation/pages/mushaf_reader_page.dart';
import '../../features/tajwid/presentation/pages/tajwid_lesson_page.dart';
import '../../features/usul/data/usul_repository.dart';
import '../../features/usul/presentation/pages/usul_book_page.dart';
import '../../injection_container.dart';
import 'resume_service.dart';

/// Rouvre les écrans où l'utilisateur était quand le téléphone a fermé
/// l'application. Renvoie true si quelque chose a été rouvert.
Future<bool> restoreLastScreens(NavigatorState nav) async {
  final pending = await ResumeService.instance.takePending();
  var opened = false;
  for (final (kind, args) in pending) {
    try {
      final page = await _pageFor(kind, args);
      if (page == null || !nav.mounted) continue;
      // Sans attendre : les écrans s'empilent comme avant la fermeture.
      nav.push(MaterialPageRoute(builder: (_) => page));
      opened = true;
    } catch (e) {
      debugPrint('Reprise ($kind) : $e');
    }
  }
  return opened;
}

int _int(Map<String, dynamic> a, String k) => (a[k] as num?)?.toInt() ?? 0;

Future<Widget?> _pageFor(String kind, Map<String, dynamic> a) async {
  switch (kind) {
    case 'module':
      final m = appModules.where((m) => m.id == a['id'] && m.available).firstOrNull;
      return m == null ? null : ResumeMarker(kind: 'module', args: a, child: Builder(builder: m.builder!));
    case 'mushaf':
      final page = sl<BookmarksProvider>().lastPage ?? _int(a, 'page');
      return MushafReaderPage(initialPage: page < 1 ? 1 : page);
    case 'hifz_surah':
      return HifzSurahPage(surahNumber: _int(a, 'surah'));
    case 'tajwid_lesson':
      return TajwidLessonPage(index: _int(a, 'index'));
    case 'fiqh_lesson':
      final course = await sl<FiqhContentRepository>().course();
      final i = _int(a, 'index');
      return i < course.lessons.length ? FiqhLessonPage(course: course, index: i) : null;
    case 'arabic_lesson':
      final course = ArabicCourse.fromJson(await sl<ArabicContentRepository>().load('lessons.json'));
      final i = _int(a, 'index');
      return i < course.lessons.length ? ArabicLessonPage(course: course, index: i) : null;
    case 'usul_book':
      final t = [...usulTexts, for (final b in fiqhBooks) b.$2].where((t) => t.id == a['id']).firstOrNull;
      return t == null ? null : UsulBookPage(text: t);
    case 'hadith_book':
      final c = HadithRepository.all.where((c) => c.id == a['id'] && !c.maintenance).firstOrNull;
      return c == null ? null : HadithBookPage(collection: c);
    case 'adhkar_category':
      final adhkar = sl<AdhkarProvider>();
      if (adhkar.categories == null) await adhkar.load();
      return AdhkarCategoryPage(categoryId: _int(a, 'id'));
  }
  return null;
}
