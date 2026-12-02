import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../translation/presentation/providers/translation_provider.dart';
import '../data/tafsir_repository.dart';

/// Tafsir utilisé. Par défaut « automatique » : celui de la langue de la
/// traduction choisie (Al-Mukhtasar en français, Ibn Kathir en anglais,
/// Ibn Kathir en arabe…). L'utilisateur peut aussi en fixer un.
class TafsirProvider extends ChangeNotifier {
  TafsirProvider({required this.repository, required this.translation}) {
    translation.addListener(_onTranslation);
  }

  final TafsirRepository repository;
  final TranslationProvider translation;

  static const _key = 'tafsir_edition_v1';
  static const _autoKey = 'tafsir_auto_v1';

  bool _auto = true;
  bool get isAuto => _auto;

  TafsirEdition _chosen = TafsirRepository.defaultEdition;

  /// Code de langue de la traduction choisie (ex. « fr » pour fr.hamidullah).
  String get language => translation.editionId.split('.').first;

  /// Tafsir proposé pour la langue de la traduction.
  TafsirEdition get automatic => TafsirRepository.forLanguage(language);

  /// Tafsir effectivement utilisé.
  TafsirEdition get edition => _auto ? automatic : _chosen;

  String _lastLanguage = '';
  void _onTranslation() {
    if (language != _lastLanguage) {
      _lastLanguage = language;
      if (_auto) notifyListeners();
    }
  }

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _auto = prefs.getBool(_autoKey) ?? true;
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        _chosen = TafsirEdition.fromJson(json.decode(raw) as Map<String, dynamic>);
      } catch (_) {/* valeur illisible : tafsir par défaut */}
    }
    _lastLanguage = language;
    notifyListeners();
  }

  /// Revient au tafsir de la langue de la traduction.
  Future<void> setAuto() async {
    _auto = true;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoKey, true);
  }

  /// Fixe un tafsir précis, quelle que soit la langue de la traduction.
  Future<void> select(TafsirEdition edition) async {
    _auto = false;
    _chosen = edition;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoKey, false);
    await prefs.setString(_key, json.encode(edition.toJson()));
  }

  @override
  void dispose() {
    translation.removeListener(_onTranslation);
    super.dispose();
  }
}
