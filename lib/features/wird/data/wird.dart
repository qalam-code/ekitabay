import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nature d'un wird : ce qu'il faut faire, et ce que la notification ouvre.
enum WirdKind {
  quranRead('Lire le Coran', 'Pages à lire'),
  quranMemorize('Mémoriser le Coran', 'Versets à mémoriser ou réviser'),
  hadith('Hadith', 'Hadith à lire ou mémoriser'),
  lesson('Leçon', 'Leçon à apprendre'),
  adhkar('Invocations', 'Adhkâr à réciter'),
  other('Autre', 'Pratique libre');

  const WirdKind(this.label, this.hint);
  final String label;
  final String hint;
}

/// Un wird : une pratique régulière, avec ses jours et son heure de rappel.
class Wird {
  Wird({
    required this.id,
    required this.title,
    required this.kind,
    this.note = '',
    this.pageFrom,
    this.pageTo,
    this.surah,
    this.ayahFrom,
    this.ayahTo,
    this.module,
    Set<int>? weekdays,
    this.minutes = 20 * 60,
    this.reminder = true,
    Set<String>? done,
  })  : weekdays = weekdays ?? {1, 2, 3, 4, 5, 6, 7},
        done = done ?? {};

  final String id;
  String title;
  WirdKind kind;
  String note;

  /// Lecture du Coran : pages du Mushaf (1 à 604).
  int? pageFrom;
  int? pageTo;

  /// Mémorisation : sourate et versets.
  int? surah;
  int? ayahFrom;
  int? ayahTo;

  /// Leçon : module à ouvrir (fiqh, arabic, tajwid, usul…).
  String? module;

  /// Jours du rappel : 1 = lundi … 7 = dimanche (DateTime.weekday).
  Set<int> weekdays;

  /// Heure du rappel, en minutes depuis minuit.
  int minutes;
  bool reminder;

  /// Jours accomplis (aaaa-mm-jj).
  final Set<String> done;

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool isDue(DateTime d) => weekdays.contains(d.weekday);
  bool isDone(DateTime d) => done.contains(dayKey(d));

  /// Jours prévus accomplis à la suite, jusqu'à aujourd'hui (aujourd'hui non
  /// encore fait ne casse pas la série).
  int streak(DateTime today) {
    var n = 0;
    var d = DateTime(today.year, today.month, today.day);
    if (isDue(d) && !isDone(d)) d = d.subtract(const Duration(days: 1));
    for (var i = 0; i < 400; i++) {
      if (isDue(d)) {
        if (!isDone(d)) break;
        n++;
      }
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// Ce qu'il faut faire, en une ligne.
  String get detail {
    final parts = <String>[];
    switch (kind) {
      case WirdKind.quranRead:
        if (pageFrom != null) {
          parts.add(pageTo != null && pageTo != pageFrom ? 'Pages $pageFrom à $pageTo' : 'Page $pageFrom');
        }
      case WirdKind.quranMemorize:
        if (surah != null) {
          parts.add(ayahFrom != null
              ? 'Sourate $surah, versets $ayahFrom${ayahTo != null && ayahTo != ayahFrom ? ' à $ayahTo' : ''}'
              : 'Sourate $surah');
        }
      default:
        break;
    }
    if (note.trim().isNotEmpty) parts.add(note.trim());
    return parts.isEmpty ? kind.hint : parts.join(' · ');
  }

  String get timeLabel =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'kind': kind.name,
        'note': note,
        'pageFrom': pageFrom,
        'pageTo': pageTo,
        'surah': surah,
        'ayahFrom': ayahFrom,
        'ayahTo': ayahTo,
        'module': module,
        'weekdays': weekdays.toList()..sort(),
        'minutes': minutes,
        'reminder': reminder,
        // on ne garde qu'un an d'historique
        'done': (done.toList()..sort()).reversed.take(366).toList(),
      };

  static Wird fromJson(Map<String, dynamic> j) => Wird(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        kind: WirdKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => WirdKind.other),
        note: j['note'] as String? ?? '',
        pageFrom: j['pageFrom'] as int?,
        pageTo: j['pageTo'] as int?,
        surah: j['surah'] as int?,
        ayahFrom: j['ayahFrom'] as int?,
        ayahTo: j['ayahTo'] as int?,
        module: j['module'] as String?,
        weekdays: {for (final d in (j['weekdays'] as List? ?? const [])) d as int},
        minutes: j['minutes'] as int? ?? 20 * 60,
        reminder: j['reminder'] as bool? ?? true,
        done: {for (final d in (j['done'] as List? ?? const [])) d as String},
      );
}

/// Les wirds de l'utilisateur, gardés sur l'appareil.
class WirdProvider extends ChangeNotifier {
  static const _key = 'wirds_v1';

  final List<Wird> _items = [];
  List<Wird> get items => List.unmodifiable(_items);

  /// Appelé après chaque changement (reprogrammation des rappels).
  VoidCallback? onChanged;

  Wird? byId(String id) {
    for (final w in _items) {
      if (w.id == id) return w;
    }
    return null;
  }

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      _items
        ..clear()
        ..addAll([for (final j in json.decode(raw) as List) Wird.fromJson(j as Map<String, dynamic>)]);
    } catch (e) {
      debugPrint('Wird : $e');
    }
  }

  Future<void> _save({bool reschedule = true}) async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, json.encode([for (final w in _items) w.toJson()]));
    if (reschedule) onChanged?.call();
  }

  Future<void> upsert(Wird w) async {
    final i = _items.indexWhere((x) => x.id == w.id);
    if (i >= 0) {
      _items[i] = w;
    } else {
      _items.add(w);
    }
    await _save();
  }

  Future<void> remove(String id) async {
    _items.removeWhere((w) => w.id == id);
    await _save();
  }

  Future<void> toggleDone(Wird w, DateTime day) async {
    final k = Wird.dayKey(day);
    if (!w.done.remove(k)) w.done.add(k);
    await _save(reschedule: false);
  }
}
