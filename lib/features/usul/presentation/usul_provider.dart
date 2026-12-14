import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/usul_progress.dart';
import '../data/usul_repository.dart';
import '../../../core/errors/user_message.dart';

/// Module Usul : textes chargés, langue de lecture et dernière lecture.
class UsulProvider extends ChangeNotifier {
  UsulProvider({required this.repository});

  final UsulRepository repository;
  static const _langKey = 'usul_lang_v1';
  static const _lastKey = 'usul_last_v1';
  static const _sizeKey = 'usul_font_v1';

  /// Langue préférée (le français quand le texte existe en français).
  UsulLang _lang = UsulLang.fr;
  UsulLang get preferredLang => _lang;

  /// Taille du texte (multiplicateur).
  /// Taille du texte des livres ; 0,9 par défaut (choisie à l'usage).
  static const defaultScale = 0.9;
  double _scale = defaultScale;
  double get scale => _scale;

  final Map<String, List<UsulSection>> _loaded = {};
  final Set<String> _loading = {};
  final Map<String, int> _received = {};
  final Map<String, String> _errors = {};

  /// Dernière lecture : texte, langue, chapitre.
  ({String id, UsulLang lang, int section})? _last;
  ({String id, UsulLang lang, int section})? get last => _last;

  static String _key(UsulText t, UsulLang l) => '${t.id}-${l.name}';

  /// Langue à afficher pour [text] : la préférée si elle existe, sinon l'arabe.
  UsulLang langFor(UsulText text) =>
      text.has(_lang) ? _lang : (text.has(UsulLang.ar) ? UsulLang.ar : UsulLang.fr);

  List<UsulSection>? sections(UsulText t, UsulLang l) => _loaded[_key(t, l)];
  bool isLoading(UsulText t, UsulLang l) => _loading.contains(_key(t, l));
  int received(UsulText t, UsulLang l) => _received[_key(t, l)] ?? 0;
  String? error(UsulText t, UsulLang l) => _errors[_key(t, l)];

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _lang = prefs.getString(_langKey) == 'ar' ? UsulLang.ar : UsulLang.fr;
    _scale = prefs.getDouble(_sizeKey) ?? defaultScale;
    final last = prefs.getString(_lastKey)?.split('|');
    if (last != null && last.length == 3 && usulTexts.any((t) => t.id == last[0])) {
      _last = (
        id: last[0],
        lang: last[1] == 'ar' ? UsulLang.ar : UsulLang.fr,
        section: int.tryParse(last[2]) ?? 0,
      );
    }
  }

  Future<void> setLang(UsulLang lang) async {
    if (_lang == lang) return;
    _lang = lang;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, lang.name);
  }

  Future<void> setScale(double value) async {
    _scale = value.clamp(0.8, 1.8);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_sizeKey, _scale);
  }

  Future<void> markRead(UsulText text, UsulLang lang, int section) async {
    // chapitre ouvert : compté comme lu (parcours d'apprentissage)
    await UsulProgress.instance.markRead(text.id, lang, section);
    // « Reprendre la lecture » ne concerne que les textes du module Usul.
    if (!usulTexts.any((t) => t.id == text.id)) return;
    _last = (id: text.id, lang: lang, section: section);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastKey, '${text.id}|${lang.name}|$section');
  }

  /// Charge le texte (téléchargé la première fois, puis lu sur l'appareil).
  Future<void> load(UsulText text, UsulLang lang) async {
    final key = _key(text, lang);
    if (_loading.contains(key) || _loaded.containsKey(key) || !text.has(lang)) return;
    _loading.add(key);
    _errors.remove(key);
    _received[key] = 0;
    notifyListeners();
    try {
      _loaded[key] = await repository.sections(text, lang, onProgress: (b) {
        _received[key] = b;
        notifyListeners();
      });
      await UsulProgress.instance.setChapterCount(text, lang, _loaded[key]!.length);
    } catch (e) {
      _errors[key] = _message(e);
    } finally {
      _loading.remove(key);
      notifyListeners();
    }
  }

  static String _message(Object e) {
    final s = e.toString();
    if (s.contains('pas disponible dans cette langue')) {
      return 'Ce texte n\'est pas disponible dans cette langue.';
    }
    return userMessage(e, fallback: 'Téléchargement du texte impossible. Réessayez.');
  }

}
