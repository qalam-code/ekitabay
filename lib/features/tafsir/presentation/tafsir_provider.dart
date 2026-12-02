import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/tafsir_repository.dart';

/// Tafsir choisi dans les paramètres (Ibn Kathir par défaut).
class TafsirProvider extends ChangeNotifier {
  TafsirProvider({required this.repository});

  final TafsirRepository repository;

  static const _key = 'tafsir_edition_v1';

  TafsirEdition _edition = TafsirRepository.defaultEdition;
  TafsirEdition get edition => _edition;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        _edition = TafsirEdition.fromJson(json.decode(raw) as Map<String, dynamic>);
      } catch (_) {/* valeur illisible : tafsir par défaut */}
    }
    notifyListeners();
  }

  Future<void> select(TafsirEdition edition) async {
    _edition = edition;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, json.encode(edition.toJson()));
  }
}
