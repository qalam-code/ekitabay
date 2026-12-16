import '../../core/review/review_store.dart';
import '../../injection_container.dart';
import '../hifz/data/review_schedule.dart';
import '../hifz/presentation/hifz_provider.dart';
import '../mushaf/data/mushaf_repository.dart';

/// Sourates mémorisées à réviser le jour [day] (calendrier de la mémorisation).
List<int> hifzDue([DateTime? day]) {
  if (!ReviewStore.instance.isOn('hifz')) return const [];
  final h = sl<HifzProvider>();
  final memorized = [
    for (final s in sl<MushafRepository>().surahs)
      if (h.memorizedIn(s) > 0) s.number,
  ];
  return ReviewSchedule.instance.due(memorized, day ?? DateTime.now());
}

/// Sourates dont la révision tombe exactement le jour [day].
List<int> hifzPlannedOn(DateTime day) {
  if (!ReviewStore.instance.isOn('hifz')) return const [];
  final h = sl<HifzProvider>();
  final d = DateTime(day.year, day.month, day.day);
  final today = DateTime.now();
  return [
    for (final s in sl<MushafRepository>().surahs)
      if (h.memorizedIn(s) > 0 && ReviewSchedule.instance.nextOf(s.number, today) == d) s.number,
  ];
}

/// Nombre total de révisions du jour [day] : leçons des cours et sourates.
int reviewsDueCount([DateTime? day]) => ReviewStore.instance.due(day).length + hifzDue(day).length;
