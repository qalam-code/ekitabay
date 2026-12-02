import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/hadith_repository.dart';

/// Où en est l'apprentissage d'un hadith.
enum HifzStatus { fresh, learning, memorized }

/// Hadiths du recueil, langue de traduction et progression de mémorisation.
class HadithProvider extends ChangeNotifier {
  HadithProvider({required this.repository});

  final HadithRepository repository;

  static const _langKey = 'hadith_language_v1';
  static const _progressKey = 'hadith_progress_v1';

  final HadithCollection collection = HadithRepository.nawawi;
  String _language = 'fr';
  String get language => _language;

  List<Hadith>? _hadiths;
  List<Hadith>? get hadiths => _hadiths;
  bool _loading = false;
  bool get isLoading => _loading;
  String? _error;
  String? get errorMessage => _error;

  /// numéro → statut (clé « nawawi:12 »).
  final Map<String, HifzStatus> _progress = {};

  HifzStatus statusOf(int number) => _progress['${collection.id}:$number'] ?? HifzStatus.fresh;

  int get memorizedCount =>
      _hadiths?.where((h) => statusOf(h.number) == HifzStatus.memorized).length ?? 0;
  int get learningCount =>
      _hadiths?.where((h) => statusOf(h.number) == HifzStatus.learning).length ?? 0;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _language = prefs.getString(_langKey) ?? 'fr';
    final raw = prefs.getString(_progressKey);
    if (raw != null) {
      try {
        (json.decode(raw) as Map<String, dynamic>).forEach((k, v) {
          _progress[k] = HifzStatus.values[(v as num).toInt()];
        });
      } catch (_) {/* progression illisible : on repart de zéro */}
    }
  }

  /// Charge le recueil (téléchargé la première fois).
  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _hadiths = await repository.hadiths(collection, _language);
    } catch (e) {
      debugPrint('Hadith : $e');
      _error = 'Téléchargement impossible. Vérifiez votre connexion Internet.';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> setLanguage(String language) async {
    if (language == _language) return;
    _language = language;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, language);
    await load();
  }

  Future<void> setStatus(int number, HifzStatus status) async {
    final key = '${collection.id}:$number';
    if (status == HifzStatus.fresh) {
      _progress.remove(key);
    } else {
      _progress[key] = status;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _progressKey, json.encode(_progress.map((k, v) => MapEntry(k, v.index))));
  }
}
