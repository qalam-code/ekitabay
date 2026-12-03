import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../hadith/presentation/hadith_provider.dart' show HifzStatus;
import '../../mushaf/data/models/mushaf_models.dart';
import '../../translation/data/translation_repository.dart';

export '../../hadith/presentation/hadith_provider.dart' show HifzStatus;

/// Mémorisation du Coran : texte arabe des versets et progression par verset.
class HifzProvider extends ChangeNotifier {
  HifzProvider({required this.texts});

  /// Le texte arabe (quran-uthmani) est celui du mode « avec traduction ».
  final TranslationRepository texts;

  static const _key = 'hifz_quran_v1';
  static const _levelKey = 'hifz_validation_level_v1';

  /// Niveau de validation d'un verset « mémorisé » par la récitation (IA) :
  /// 0 sans vérification, 1 verset seul, 2 avec les 2 précédents,
  /// 3 avec les 4 précédents.
  int _validationLevel = 1;
  int get validationLevel => _validationLevel;

  /// Nombre de versets précédents à réciter avec le verset à valider.
  int get previousVerses => const [0, 0, 2, 4][_validationLevel];

  Future<void> setValidationLevel(int level) async {
    _validationLevel = level.clamp(0, 3);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_levelKey, _validationLevel);
  }

  List<String>? _arabic;
  bool get isReady => _arabic != null;
  bool _loading = false;
  bool get isLoading => _loading;
  int _received = 0;
  int get receivedBytes => _received;
  String? _error;
  String? get errorMessage => _error;

  /// numéro global du verset (1–6236) → statut.
  final Map<int, HifzStatus> _status = {};

  String arabicOf(int serial) => _arabic![serial - 1];

  // --- Translittération (lettres latines) à la place de l'arabe ---
  static const _latinKey = 'hifz_transliteration_v1';
  bool _wantLatin = false;
  List<String>? _latin;
  bool _latinLoading = false;
  bool get latinLoading => _latinLoading;

  /// La translittération est affichée (et prête).
  bool get showLatin => _wantLatin && _latin != null;
  String latinOf(int serial) => _latin![serial - 1];

  /// Active ou non la translittération ; la télécharge la première fois.
  Future<bool> setLatin(bool on) async {
    if (on && _latin == null) {
      const id = TranslationRepository.transliterationEdition;
      _latinLoading = true;
      notifyListeners();
      try {
        if (!await texts.isDownloaded(id)) await texts.download(id);
        _latin = await texts.load(id);
      } catch (e) {
        debugPrint('Hifz : $e');
        _latinLoading = false;
        notifyListeners();
        return false;
      }
      _latinLoading = false;
    }
    _wantLatin = on;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_latinKey, on);
    return true;
  }
  HifzStatus statusOf(int serial) => _status[serial] ?? HifzStatus.fresh;

  int get memorizedTotal => _status.values.where((s) => s == HifzStatus.memorized).length;

  int memorizedIn(MushafSurah s) => [
        for (var i = 0; i < s.ayahCount; i++) statusOf(s.firstSerial + i)
      ].where((x) => x == HifzStatus.memorized).length;

  bool started(MushafSurah s) {
    for (var i = 0; i < s.ayahCount; i++) {
      if (statusOf(s.firstSerial + i) != HifzStatus.fresh) return true;
    }
    return false;
  }

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _validationLevel = (prefs.getInt(_levelKey) ?? 1).clamp(0, 3);
    if (prefs.getBool(_latinKey) ?? false) {
      try {
        const id = TranslationRepository.transliterationEdition;
        if (await texts.isDownloaded(id)) {
          _latin = await texts.load(id);
          _wantLatin = true;
        }
      } catch (_) {}
    }
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        (json.decode(raw) as Map<String, dynamic>).forEach((k, v) {
          _status[int.parse(k)] = HifzStatus.values[(v as num).toInt()];
        });
      } catch (_) {/* progression illisible */}
    }
  }

  /// Charge le texte arabe ; le télécharge (≈ 2 Mo) la première fois.
  Future<void> ensureText() async {
    if (_arabic != null || _loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      const id = TranslationRepository.arabicEdition;
      if (!await texts.isDownloaded(id)) {
        await texts.download(id, onProgress: (b) {
          _received = b;
          notifyListeners();
        });
      }
      _arabic = await texts.load(id);
    } catch (e) {
      debugPrint('Hifz : $e');
      _error = 'Téléchargement du texte impossible. Vérifiez votre connexion Internet.';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> setStatus(int serial, HifzStatus status) => setStatuses([serial], status);

  Future<void> setStatuses(Iterable<int> serials, HifzStatus status) async {
    for (final s in serials) {
      if (status == HifzStatus.fresh) {
        _status.remove(s);
      } else {
        _status[s] = status;
      }
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, json.encode(_status.map((k, v) => MapEntry('$k', v.index))));
  }
}
