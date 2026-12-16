import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/review/review_store.dart';

/// Révision espacée des sourates mémorisées : après chaque révision réussie,
/// la suivante est repoussée (1, 3, 7, 14, 30 puis 60 jours) ; une révision
/// difficile la ramène au lendemain.
class ReviewSchedule extends ChangeNotifier {
  ReviewSchedule._();
  static final instance = ReviewSchedule._();

  static const _key = 'hifz_review_v1';
  /// Même rythme que les autres révisions (réglages « Mes révisions »).
  static List<int> get intervals => ReviewStore.instance.intervals;

  /// Sourate -> (dernière révision, palier).
  final Map<int, (DateTime, int)> _data = {};
  bool _loaded = false;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = prefs.getString(_key);
      if (raw != null) {
        (json.decode(raw) as Map).forEach((k, v) {
          final l = v as List;
          _data[int.parse('$k')] = (DateTime.parse('${l[0]}'), (l[1] as num).toInt());
        });
      }
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  bool get loaded => _loaded;

  /// Prochaine révision de la sourate (aujourd'hui si jamais révisée).
  DateTime nextOf(int surah, DateTime today) {
    final r = _data[surah];
    if (r == null) return _day(today);
    return _day(r.$1).add(Duration(days: intervals[r.$2.clamp(0, intervals.length - 1)]));
  }

  bool isDue(int surah, DateTime today) => !nextOf(surah, today).isAfter(_day(today));

  /// Sourates de [memorized] à réviser aujourd'hui, les plus en retard d'abord.
  List<int> due(Iterable<int> memorized, DateTime today) =>
      memorized.where((s) => isDue(s, today)).toList()
        ..sort((a, b) => nextOf(a, today).compareTo(nextOf(b, today)));

  /// Révision faite : réussie (palier suivant) ou difficile (retour au début).
  Future<void> reviewed(int surah, {bool good = true}) async {
    final r = _data[surah];
    final step = good ? (r == null ? 0 : (r.$2 + 1).clamp(0, intervals.length - 1)) : 0;
    _data[surah] = (DateTime.now(), step);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key,
        json.encode({for (final e in _data.entries) '${e.key}': [e.value.$1.toIso8601String(), e.value.$2]}));
    notifyListeners();
  }

  /// Dans combien de jours (0 = aujourd'hui).
  int daysUntil(int surah, DateTime today) => nextOf(surah, today).difference(_day(today)).inDays;
}
