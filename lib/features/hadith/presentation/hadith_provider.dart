import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/hadith_repository.dart';

/// Où en est l'apprentissage d'un hadith (ou d'un verset).
enum HifzStatus { fresh, learning, memorized }

/// Recueil choisi, langue de traduction et progression de mémorisation.
class HadithProvider extends ChangeNotifier {
  HadithProvider({required this.repository});

  final HadithRepository repository;

  static const _langKey = 'hadith_language_v1';
  static const _bookKey = 'hadith_book_v1';
  static const _progressKey = 'hadith_progress_v1';

  String _language = 'fr';
  String get language => _language;

  HadithCollection _collection = HadithRepository.byId('nawawi');
  HadithCollection get collection => _collection;

  /// Dernier recueil ouvert (proposé en « Continuer »).
  String? _lastId;
  HadithCollection? get lastCollection => _lastId == null ? null : HadithRepository.byId(_lastId!);

  HadithBook? _book;
  HadithBook? get book => _book;
  List<Hadith>? get hadiths => _book?.hadiths;

  bool _loading = false;
  bool get isLoading => _loading;
  int _received = 0;
  int get receivedBytes => _received;
  String? _error;
  String? get errorMessage => _error;

  /// « recueil:numéro » → statut.
  final Map<String, HifzStatus> _progress = {};

  String _key(HadithCollection c, Hadith h) => '${c.id}:${h.label}';

  HifzStatus statusOf(Hadith h) => _progress[_key(_collection, h)] ?? HifzStatus.fresh;

  /// Hadiths mémorisés dans un recueil (même non chargé).
  int memorizedIn(HadithCollection c) => _progress.entries
      .where((e) => e.key.startsWith('${c.id}:') && e.value == HifzStatus.memorized)
      .length;

  int get memorizedCount =>
      hadiths?.where((h) => statusOf(h) == HifzStatus.memorized).length ?? 0;
  int get learningCount =>
      hadiths?.where((h) => statusOf(h) == HifzStatus.learning).length ?? 0;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _language = prefs.getString(_langKey) ?? 'fr';
    _lastId = prefs.getString(_bookKey);
    final raw = prefs.getString(_progressKey);
    if (raw != null) {
      try {
        (json.decode(raw) as Map<String, dynamic>).forEach((k, v) {
          _progress[k] = HifzStatus.values[(v as num).toInt()];
        });
      } catch (_) {/* progression illisible : on repart de zéro */}
    }
  }

  /// Ouvre un recueil (téléchargé la première fois).
  Future<void> open(HadithCollection c) async {
    if (_loading) return;
    if (_book != null && c.id == _collection.id) return;
    _collection = c;
    _book = null;
    _loading = true;
    _received = 0;
    _error = null;
    notifyListeners();
    try {
      _book = await repository.book(c, _language, onProgress: (b) {
        _received = b;
        notifyListeners();
      });
      _lastId = c.id;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_bookKey, c.id);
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
    final c = _collection;
    _book = null;
    await open(c);
  }

  Future<void> setStatus(Hadith h, HifzStatus status) async {
    final key = _key(_collection, h);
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
