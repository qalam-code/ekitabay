import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Une leçon ou un chapitre validé, à revoir de temps en temps.
class ReviewEntry {
  ReviewEntry(this.module, this.ref, this.last, this.step);

  /// 'fiqh', 'arabic', 'tajwid' ou 'usul'.
  final String module;

  /// Identifiant dans le module (id de leçon, ou « texte|langue|chapitre »).
  final String ref;
  DateTime last;
  int step;

  String get key => '$module|$ref';
}

/// Révision espacée commune aux cours (fiqh, arabe, tajwid, usul), sur le
/// modèle de la mémorisation : une leçon validée revient après 1, 3, 7, 14,
/// 30 puis 60 jours ; un exercice raté ou « À revoir » la ramène au lendemain.
class ReviewStore extends ChangeNotifier {
  ReviewStore._();
  static final instance = ReviewStore._();

  /// Rythmes proposés : jours avant chaque révision, palier par palier.
  static const presets = <String, (String, String, List<int>)>{
    'rapide': ('Rapproché', 'Pour bien ancrer : révisions plus fréquentes', [1, 2, 4, 7, 14, 30]),
    'normal': ('Équilibré', 'Le rythme conseillé', [1, 3, 7, 14, 30, 60]),
    'espace': ('Espacé', 'Moins de révisions, pour ce qui est déjà bien su', [2, 5, 10, 21, 45, 90]),
  };

  /// Modules qu'on peut inclure ou non dans « À réviser aujourd'hui ».
  static const modules = <String, String>{
    'hifz': 'Mémorisation du Coran',
    'usul': 'Usul',
    'tajwid': 'Tajwid',
    'fiqh': 'Fiqh',
    'arabic': 'Arabe',
  };

  static const _presetKey = 'review_preset_v1';
  static const _offKey = 'review_off_v1';
  String _preset = 'normal';
  final Set<String> _off = {};

  String get preset => _preset;
  List<int> get intervals => presets[_preset]!.$3;
  bool isOn(String module) => !_off.contains(module);

  Future<void> setPreset(String p) async {
    if (!presets.containsKey(p) || p == _preset) return;
    _preset = p;
    await (await SharedPreferences.getInstance()).setString(_presetKey, p);
    notifyListeners();
  }

  Future<void> setModule(String module, bool on) async {
    if (on ? !_off.remove(module) : !_off.add(module)) return;
    await (await SharedPreferences.getInstance()).setStringList(_offKey, _off.toList());
    notifyListeners();
  }

  /// Révisions faites aujourd'hui (réussies ou « À revoir »).
  static const _doneKey = 'review_done_v1';
  String _doneDay = '';
  int _doneCount = 0;
  static String _dayId(DateTime d) => '${d.year}-${d.month}-${d.day}';
  int get doneToday => _doneDay == _dayId(DateTime.now()) ? _doneCount : 0;

  Future<void> _countDone() async {
    final today = _dayId(DateTime.now());
    if (_doneDay != today) {
      _doneDay = today;
      _doneCount = 0;
    }
    _doneCount++;
    await (await SharedPreferences.getInstance()).setString(_doneKey, '$_doneDay:$_doneCount');
  }

  static const _key = 'review_store_v1';
  static const _seededKey = 'review_store_seeded_v1';

  final Map<String, ReviewEntry> _data = {};
  bool _loaded = false;
  Future<void>? _loading;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final p = prefs.getString(_presetKey);
    if (p != null && presets.containsKey(p)) _preset = p;
    _off.addAll(prefs.getStringList(_offKey) ?? const []);
    final done = prefs.getString(_doneKey);
    if (done != null && done.contains(':')) {
      _doneDay = done.substring(0, done.lastIndexOf(':'));
      _doneCount = int.tryParse(done.substring(done.lastIndexOf(':') + 1)) ?? 0;
    }
    try {
      final raw = prefs.getString(_key);
      if (raw != null) {
        for (final e in json.decode(raw) as List) {
          final m = e as Map;
          final entry = ReviewEntry('${m['m']}', '${m['r']}', DateTime.parse('${m['d']}'), (m['s'] as num).toInt());
          _data[entry.key] = entry;
        }
      }
    } catch (_) {}
    if (!(prefs.getBool(_seededKey) ?? false)) {
      _seed(prefs);
      await prefs.setBool(_seededKey, true);
      await _save();
    }
    _loaded = true;
    notifyListeners();
  }

  /// Première fois : les leçons déjà validées avant cette fonction entrent
  /// dans le calendrier, réparties sur la semaine (pas tout le même jour).
  void _seed(SharedPreferences prefs) {
    final refs = <(String, String)>[];
    Map<String, int> scores(String key) => {
          for (final e in prefs.getStringList(key) ?? const <String>[])
            if (e.lastIndexOf(':') > 0)
              e.substring(0, e.lastIndexOf(':')): int.tryParse(e.substring(e.lastIndexOf(':') + 1)) ?? 0,
        };
    scores('fiqh_lessons_score_v1').forEach((k, v) {
      if (v >= 75) refs.add(('fiqh', k));
    });
    scores('arabic_lessons_score_v1').forEach((k, v) {
      if (v >= 75) refs.add(('arabic', k));
    });
    scores('usul_score_v1').forEach((k, v) {
      if (v >= 75) refs.add(('usul', k));
    });
    for (final id in prefs.getStringList('tajwid_done_v1') ?? const <String>[]) {
      refs.add(('tajwid', id));
    }
    final today = _day(DateTime.now());
    for (var i = 0; i < refs.length; i++) {
      // palier 0 (1 jour) : prochaine révision entre demain et dans 7 jours
      final e = ReviewEntry(refs[i].$1, refs[i].$2, today.add(Duration(days: i % 7)), 0);
      _data.putIfAbsent(e.key, () => e);
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key,
        json.encode([
          for (final e in _data.values) {'m': e.module, 'r': e.ref, 'd': e.last.toIso8601String(), 's': e.step},
        ]));
  }

  bool get loaded => _loaded;

  DateTime nextOf(ReviewEntry e) => _day(e.last).add(Duration(days: intervals[e.step.clamp(0, intervals.length - 1)]));

  bool isDueOn(ReviewEntry e, DateTime day) => !nextOf(e).isAfter(_day(day));

  /// À revoir le jour [day] (aujourd'hui par défaut), les plus en retard
  /// d'abord. Seulement les modules inclus dans les réglages.
  List<ReviewEntry> due([DateTime? day]) {
    final d = day ?? DateTime.now();
    return _data.values.where((e) => isOn(e.module) && isDueOn(e, d)).toList()
      ..sort((a, b) => nextOf(a).compareTo(nextOf(b)));
  }

  /// Prévues exactement le jour [day] (pour « Cette semaine »).
  List<ReviewEntry> plannedOn(DateTime day) {
    final d = _day(day);
    return [for (final e in _data.values) if (isOn(e.module) && nextOf(e) == d) e];
  }

  ReviewEntry? entry(String module, String ref) => _data['$module|$ref'];

  /// Résultat d'un exercice ou d'une révision.
  /// - leçon pas encore suivie : entre dans le calendrier si [good] ;
  /// - réussite le jour prévu (ou en retard) : palier suivant ;
  /// - réussite en avance : rien ne change (refaire l'exercice le jour même
  ///   ne repousse pas la révision) ;
  /// - échec : retour au lendemain.
  Future<void> result(String module, String ref, {required bool good}) async {
    await load();
    final key = '$module|$ref';
    final e = _data[key];
    final now = DateTime.now();
    if (e == null) {
      if (!good) return;
      _data[key] = ReviewEntry(module, ref, now, 0);
    } else if (!good) {
      if (isDueOn(e, now)) await _countDone();
      e
        ..last = now
        ..step = 0;
    } else if (isDueOn(e, now)) {
      await _countDone();
      e
        ..last = now
        ..step = (e.step + 1).clamp(0, intervals.length - 1);
    } else {
      return;
    }
    await _save();
    notifyListeners();
  }

  /// Leçon décochée : elle sort du calendrier.
  Future<void> remove(String module, String ref) async {
    await load();
    if (_data.remove('$module|$ref') == null) return;
    await _save();
    notifyListeners();
  }
}
