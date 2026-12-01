import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/mushaf/data/mushaf_repository.dart';
import '../../features/mushaf/presentation/providers/highlights_provider.dart';
import '../../features/mushaf_assets/data/mushaf_assets_repository.dart';
import '../../features/mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import 'riwaya_config.dart';

/// Riwaya choisie par l'utilisateur (mémorisée sur l'appareil).
class RiwayaProvider extends ChangeNotifier {
  RiwayaProvider({
    required this.mushaf,
    required this.assets,
    required this.highlights,
    required this.audio,
  });

  final MushafRepository mushaf;
  final MushafAssetsRepository assets;
  final HighlightsProvider highlights;
  final MushafAudioProvider audio;

  static const _key = 'riwaya_v1';

  RiwayaConfig? _current;

  /// Null tant que l'utilisateur n'a pas choisi (premier lancement).
  RiwayaConfig? get current => _current;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = RiwayaConfig.byId(prefs.getString(_key));
    if (saved != null) {
      await _apply(saved);
    } else if (RiwayaConfig.all.length == 1) {
      // Une seule riwaya disponible (Hafs) : pas d'écran de choix.
      await select(RiwayaConfig.all.single);
    }
  }

  Future<void> select(RiwayaConfig riwaya) async {
    if (riwaya.id == _current?.id) return;
    await _apply(riwaya);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, riwaya.id);
  }

  Future<void> _apply(RiwayaConfig riwaya) async {
    if (audio.hasSession) await audio.stop();
    audio.config = riwaya;
    assets.config = riwaya;
    await mushaf.load(riwaya);
    await highlights.load(riwaya);
    _current = riwaya;
    notifyListeners();
  }
}
