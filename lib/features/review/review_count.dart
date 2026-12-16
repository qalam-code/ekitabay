import '../../core/review/review_store.dart';
import '../../injection_container.dart';
import '../hifz/data/review_schedule.dart';
import '../hifz/presentation/hifz_provider.dart';
import '../mushaf/data/mushaf_repository.dart';

/// Sourates mémorisées à réviser le jour [day] (calendrier de la mémorisation).
List<int> hifzDue([DateTime? day]) {
  final h = sl<HifzProvider>();
  final memorized = [
    for (final s in sl<MushafRepository>().surahs)
      if (h.memorizedIn(s) > 0) s.number,
  ];
  return ReviewSchedule.instance.due(memorized, day ?? DateTime.now());
}

/// Nombre total de révisions du jour [day] : leçons des cours et sourates.
int reviewsDueCount([DateTime? day]) => ReviewStore.instance.due(day).length + hifzDue(day).length;
