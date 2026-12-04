import 'dart:convert';
import 'dart:math' as math;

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
    this.startSerial,
    this.endSerial,
    this.readSerial,
    this.goal,
    this.count = 0,
    this.perSession,
    this.collection,
    this.chapter,
    this.subject,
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

  /// Lecture du Coran : du verset [startSerial] au verset [endSerial]
  /// (numéros 1 à 6236), et dernier verset lu ([readSerial], avancement).
  int? startSerial;
  int? endSerial;
  int? readSerial;

  /// Autres wirds : objectif facultatif (ex. 10 leçons) et nombre accompli.
  /// Hadith : [count] = hadiths déjà lus, [goal] = hadiths du recueil.
  int? goal;
  int count;

  /// Mémorisation : versets par séance ; hadith : hadiths par séance.
  int? perSession;

  /// Hadith : recueil (bukhari, nawawi…).
  String? collection;

  /// Invocations : chapitre de Ḥiṣn al-Muslim.
  int? chapter;

  /// Titre du recueil, du chapitre ou du module, pour l'affichage.
  String? subject;

  /// Libellé d'un verset (« Al-Baqara 2:255 ») : fourni par l'application
  /// une fois le Mushaf chargé.
  static String Function(int serial)? describeSerial;

  static String _ref(int serial) => describeSerial?.call(serial) ?? 'verset $serial';

  /// Avancement de la lecture (0 à 1), ou null si rien n'est encore lu.
  double? get readProgress {
    final s = startSerial, e = endSerial, r = readSerial;
    if (s == null || e == null || r == null || e < s) return null;
    return ((r - s + 1) / (e - s + 1)).clamp(0.0, 1.0);
  }

  bool get readFinished => readSerial != null && endSerial != null && readSerial! >= endSerial!;

  /// Verset où reprendre la lecture.
  int? get resumeSerial {
    final s = startSerial;
    if (s == null) return null;
    final r = readSerial;
    if (r == null || readFinished) return s;
    return r + 1;
  }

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
        if (startSerial != null && endSerial != null) {
          parts.add(startSerial == endSerial
              ? _ref(startSerial!)
              : 'De ${_ref(startSerial!)} à ${_ref(endSerial!)}');
          if (readSerial != null && !readFinished) parts.add('reprendre à ${_ref(resumeSerial!)}');
        } else if (pageFrom != null) {
          parts.add(pageTo != null && pageTo != pageFrom ? 'Pages $pageFrom à $pageTo' : 'Page $pageFrom');
        }
      case WirdKind.quranMemorize when startSerial != null:
        final per = perSession ?? 3;
        if (readFinished) {
          parts.add('Objectif atteint, jusqu\'à ${_ref(endSerial!)}');
        } else {
          final from = resumeSerial!;
          var to = from + per - 1;
          if (endSerial != null && to > endSerial!) to = endSerial!;
          parts.add(from == to
              ? 'Mémoriser ${_ref(from)}'
              : 'Mémoriser ${to - from + 1} versets : ${_ref(from)} → ${_ref(to)}');
        }
      case WirdKind.quranMemorize:
        if (surah != null) {
          parts.add(ayahFrom != null
              ? 'Sourate $surah, versets $ayahFrom${ayahTo != null && ayahTo != ayahFrom ? ' à $ayahTo' : ''}'
              : 'Sourate $surah');
        }
      case WirdKind.hadith when collection != null:
        final per = perSession ?? 1;
        final from = count + 1;
        if (goal != null && count >= goal!) {
          parts.add('${subject ?? 'Recueil'} terminé');
        } else {
          final to = goal != null ? math.min(count + per, goal!) : count + per;
          parts.add('${subject ?? 'Hadith'} · ${from == to ? 'n° $from' : 'n° $from à $to'}');
        }
      case WirdKind.lesson when subject != null:
        parts.add(subject!);
      case WirdKind.adhkar when subject != null:
        parts.add(subject!);
      default:
        if (goal != null) parts.add('$count / $goal');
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
        'startSerial': startSerial,
        'endSerial': endSerial,
        'readSerial': readSerial,
        'goal': goal,
        'count': count,
        'perSession': perSession,
        'collection': collection,
        'chapter': chapter,
        'subject': subject,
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
        startSerial: j['startSerial'] as int?,
        endSerial: j['endSerial'] as int?,
        readSerial: j['readSerial'] as int?,
        goal: j['goal'] as int?,
        count: j['count'] as int? ?? 0,
        perSession: j['perSession'] as int?,
        collection: j['collection'] as String?,
        chapter: j['chapter'] as int?,
        subject: j['subject'] as String?,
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

  /// Avancement de la lecture : dernier verset lu (null = recommencer).
  Future<void> setRead(Wird w, int? serial) async {
    w.readSerial = serial;
    await _save();
  }

  /// Anciens wirds de mémorisation (sourate + versets) : convertis en point
  /// de départ / fin ([serialOf] donne le numéro d'un verset).
  Future<void> migrate(int Function(int surah, int ayah) serialOf) async {
    var changed = false;
    for (final w in _items) {
      if (w.kind == WirdKind.quranMemorize && w.startSerial == null && w.surah != null) {
        w.startSerial = serialOf(w.surah!, w.ayahFrom ?? 1);
        if (w.ayahTo != null) w.endSerial = serialOf(w.surah!, w.ayahTo!);
        w.perSession ??= 3;
        changed = true;
      }
    }
    if (changed) await _save(reschedule: false);
  }

  /// Avancement compté (leçons, hadiths…), entre 0 et l'objectif.
  Future<void> setCount(Wird w, int count, {bool reschedule = false}) async {
    w.count = w.goal != null ? count.clamp(0, w.goal!) : math.max(0, count);
    await _save(reschedule: reschedule);
  }

  Future<void> toggleDone(Wird w, DateTime day) async {
    final k = Wird.dayKey(day);
    if (!w.done.remove(k)) w.done.add(k);
    await _save(reschedule: false);
  }
}
