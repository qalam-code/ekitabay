import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'usul_repository.dart';
import '../../../core/review/review_store.dart';

/// Avancement du module Usul, chapitre par chapitre : lu, et score du
/// meilleur exercice. Un chapitre est validé à partir de 75 %.
/// Les chapitres sont comptés par langue (la traduction peut être découpée
/// autrement que le texte arabe).
class UsulProgress extends ChangeNotifier {
  UsulProgress._();
  static final instance = UsulProgress._();

  static const passScore = 75;
  static const _readKey = 'usul_read_v1';
  static const _scoreKey = 'usul_score_v1';
  static const _countKey = 'usul_count_v1';

  final Set<String> _read = {};
  final Map<String, int> _scores = {};
  final Map<String, int> _counts = {};
  bool _loaded = false;

  static String _k(String textId, UsulLang lang, int section) => '$textId|${lang.name}|$section';
  static String _t(String textId, UsulLang lang) => '$textId|${lang.name}';

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _read.addAll(prefs.getStringList(_readKey) ?? const []);
    for (final e in prefs.getStringList(_scoreKey) ?? const <String>[]) {
      final i = e.lastIndexOf(':');
      if (i > 0) _scores[e.substring(0, i)] = int.tryParse(e.substring(i + 1)) ?? 0;
    }
    for (final e in prefs.getStringList(_countKey) ?? const <String>[]) {
      final i = e.lastIndexOf(':');
      if (i > 0) _counts[e.substring(0, i)] = int.tryParse(e.substring(i + 1)) ?? 0;
    }
    _loaded = true;
    notifyListeners();
  }

  bool isRead(String textId, UsulLang lang, int section) => _read.contains(_k(textId, lang, section));
  int? score(String textId, UsulLang lang, int section) => _scores[_k(textId, lang, section)];
  bool isValidated(String textId, UsulLang lang, int section) =>
      (score(textId, lang, section) ?? 0) >= passScore;

  /// Nombre de chapitres (connu une fois le texte téléchargé).
  int? chapterCount(String textId, UsulLang lang) => _counts[_t(textId, lang)];

  int validatedCount(String textId, UsulLang lang) {
    final n = chapterCount(textId, lang) ?? 0;
    var done = 0;
    for (var i = 0; i < n; i++) {
      if (isValidated(textId, lang, i)) done++;
    }
    return done;
  }

  Future<void> setChapterCount(UsulText text, UsulLang lang, int count) async {
    final key = _t(text.id, lang);
    if (_counts[key] == count) return;
    _counts[key] = count;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_countKey, [for (final e in _counts.entries) '${e.key}:${e.value}']);
    notifyListeners();
  }

  Future<void> markRead(String textId, UsulLang lang, int section) async {
    if (!_read.add(_k(textId, lang, section))) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_readKey, _read.toList());
    notifyListeners();
  }

  /// Garde le meilleur score de l'exercice du chapitre.
  Future<void> saveScore(String textId, UsulLang lang, int section, int percent) async {
    final key = _k(textId, lang, section);
    await ReviewStore.instance.result('usul', key, good: percent >= passScore);
    if ((_scores[key] ?? -1) >= percent) return;
    _scores[key] = percent;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_scoreKey, [for (final e in _scores.entries) '${e.key}:${e.value}']);
    notifyListeners();
  }
}
