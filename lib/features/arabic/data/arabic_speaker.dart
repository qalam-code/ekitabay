import 'package:flutter_tts/flutter_tts.dart';

/// Prononciation par la synthèse vocale du téléphone (voix arabe).
class ArabicSpeaker {
  final FlutterTts _tts = FlutterTts();
  bool? _ready;

  /// false si aucune voix arabe n'est installée sur le téléphone.
  Future<bool> _init() async {
    if (_ready != null) return _ready!;
    try {
      final ok = await _tts.isLanguageAvailable('ar');
      if (ok == true || ok == 1) {
        await _tts.setLanguage('ar');
        await _tts.setSpeechRate(0.35);
        _ready = true;
      } else {
        _ready = false;
      }
    } catch (_) {
      _ready = false;
    }
    return _ready!;
  }

  /// Prononce [text] ; renvoie false si la voix arabe manque.
  Future<bool> speak(String text) async {
    if (!await _init()) return false;
    await _tts.stop();
    await _tts.speak(text);
    return true;
  }

  Future<void> stop() => _tts.stop();
}
