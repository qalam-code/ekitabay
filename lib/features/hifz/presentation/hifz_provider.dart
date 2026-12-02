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
