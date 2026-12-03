import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/translation_repository.dart';

enum ReadingMode { mushaf, translation }

/// Mode de lecture (pages du Mushaf ou texte avec traduction) et traduction choisie.
class TranslationProvider extends ChangeNotifier {
  TranslationProvider({required this.repository});

  final TranslationRepository repository;

  static const _modeKey = 'reading_mode_v1';
  static const _editionKey = 'translation_edition_v1';
  static const _scriptKey = 'reading_transliteration_v1';

  /// Afficher la translittération (lettres latines) à la place de l'arabe.
  bool _translit = false;
  List<String>? _latin;
  bool get transliteration => _translit && _latin != null;

  ReadingMode _mode = ReadingMode.mushaf;
  ReadingMode get mode => _mode;

  String _editionId = TranslationRepository.defaultEdition.id;
  String get editionId => _editionId;

  List<String>? _arabic;
  List<String>? _translation;

  /// Texte arabe et traduction prêts à l'affichage.
  bool get isReady => _arabic != null && _translation != null;

  /// Téléchargement en cours : identifiant de l'édition et octets reçus.
  String? _downloading;
  String? get downloading => _downloading;
  int _receivedBytes = 0;
  int get receivedBytes => _receivedBytes;

  String? _error;
  String? get errorMessage => _error;

  String arabicOf(int serial) => _arabic![serial - 1];
  String translationOf(int serial) => _translation![serial - 1];
  String transliterationOf(int serial) => _latin![serial - 1];

  /// Au démarrage : reprend le mode et la traduction mémorisés.
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _editionId = prefs.getString(_editionKey) ?? _editionId;
    final savedMode = prefs.getString(_modeKey);
    try {
      if (await repository.isDownloaded(TranslationRepository.arabicEdition) &&
          await repository.isDownloaded(_editionId)) {
        _arabic = await repository.load(TranslationRepository.arabicEdition);
        _translation = await repository.load(_editionId);
        if (savedMode == ReadingMode.translation.name) _mode = ReadingMode.translation;
      }
      if ((prefs.getBool(_scriptKey) ?? false) &&
          await repository.isDownloaded(TranslationRepository.transliterationEdition)) {
        _latin = await repository.load(TranslationRepository.transliterationEdition);
        _translit = true;
      }
    } catch (_) {
      _arabic = _translation = null;
    }
    notifyListeners();
  }

  /// Arabe ou translittération pour le texte des versets ; la
  /// translittération est téléchargée la première fois (≈ 1 Mo).
  Future<bool> setTransliteration(bool on) async {
    if (_downloading != null) return false;
    _error = null;
    if (on && _latin == null) {
      const id = TranslationRepository.transliterationEdition;
      try {
        if (!await repository.isDownloaded(id)) {
          _downloading = id;
          _receivedBytes = 0;
          notifyListeners();
          await repository.download(id, onProgress: (b) {
            _receivedBytes = b;
            notifyListeners();
          });
        }
        _latin = await repository.load(id);
      } catch (e) {
        _error = e is SocketException
            ? 'Pas de connexion Internet. Vérifiez votre réseau puis réessayez.'
            : 'Téléchargement de la translittération impossible. Réessayez.';
        _downloading = null;
        notifyListeners();
        return false;
      }
      _downloading = null;
    }
    _translit = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_scriptKey, on);
    return true;
  }

  Future<void> setMode(ReadingMode mode) async {
    if (mode == ReadingMode.translation && !isReady) return;
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_modeKey, mode.name);
  }

  /// Choisit une traduction : la télécharge (avec le texte arabe) si besoin.
  /// Renvoie true si elle est prête.
  Future<bool> selectEdition(String id) async {
    if (_downloading != null) return false;
    _error = null;
    try {
      for (final edition in [TranslationRepository.arabicEdition, id]) {
        if (!await repository.isDownloaded(edition)) {
          _downloading = edition;
          _receivedBytes = 0;
          notifyListeners();
          await repository.download(edition, onProgress: (b) {
            _receivedBytes = b;
            notifyListeners();
          });
        }
      }
      _arabic = await repository.load(TranslationRepository.arabicEdition);
      _translation = await repository.load(id);
      _editionId = id;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_editionKey, id);
      return true;
    } on TranslationException catch (e) {
      _error = e.message;
    } on SocketException {
      _error = 'Pas de connexion Internet. Vérifiez votre réseau puis réessayez.';
    } on TimeoutException {
      _error = 'La connexion est trop lente. Réessayez.';
    } on ClientException {
      _error = 'Erreur réseau. Réessayez.';
    } catch (e) {
      _error = 'Erreur inattendue : $e';
    } finally {
      _downloading = null;
      notifyListeners();
    }
    return false;
  }
}
