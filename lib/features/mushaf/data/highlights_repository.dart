import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Sauvegarde locale des surlignages : numéro de verset en série -> couleur ARGB.
/// Une liste par riwaya, car la numérotation des versets diffère.
class HighlightsRepository {
  static String _key(String riwayaId) => 'ayah_highlights_${riwayaId}_v1';

  Future<Map<int, int>> load(String riwayaId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(riwayaId));
    if (raw == null) return {};
    final map = json.decode(raw) as Map<String, dynamic>;
    return map.map((k, v) => MapEntry(int.parse(k), v as int));
  }

  Future<void> save(String riwayaId, Map<int, int> highlights) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(riwayaId),
      json.encode(highlights.map((k, v) => MapEntry(k.toString(), v))),
    );
  }
}
