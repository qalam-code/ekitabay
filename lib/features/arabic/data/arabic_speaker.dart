import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Prononciation par la synthèse vocale du téléphone (voix arabe).
class ArabicSpeaker {
  final FlutterTts _tts = FlutterTts();
  static const _system = MethodChannel('ekitabay/system');
  bool _ready = false;

  /// false si aucune voix arabe n'est installée sur le téléphone. Revérifié
  /// à chaque fois tant qu'elle manque : l'utilisateur peut l'installer
  /// puis revenir dans l'application.
  Future<bool> _init() async {
    if (_ready) return true;
    try {
      final ok = await _tts.isLanguageAvailable('ar');
      if (ok == true || ok == 1) {
        await _tts.setLanguage('ar');
        await _tts.setSpeechRate(0.35);
        _ready = true;
      }
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  /// Prononce [text] ; renvoie false si la voix arabe manque.
  Future<bool> speak(String text) async {
    if (!await _init()) return false;
    await _tts.stop();
    await _tts.speak(pausal(text));
    return true;
  }

  /// Arrêt (waqf) : on s'arrête sur une consonne muette. Sans voyelle écrite
  /// sur la dernière lettre, la synthèse vocale ajoute une voyelle finale au
  /// hasard (« bâʾi », « jîma »…) : on y met un sukûn.
  static String pausal(String text) {
    final t = text.trimRight();
    if (t.isEmpty) return text;
    final last = t.codeUnitAt(t.length - 1);
    // Lettre arabe nue (ء à ي), ou lettre avec shadda seule.
    final bareLetter = last >= 0x0621 && last <= 0x064A;
    if (bareLetter || last == 0x0651) return '$t\u0652';
    return t;
  }

  Future<void> stop() => _tts.stop();

  /// Le bouton « Installer la voix » n'existe que sur Android.
  bool get canOpenVoiceSettings => Platform.isAndroid;

  /// Ouvre l'écran d'installation des voix (ou, à défaut, les réglages de
  /// synthèse vocale). Renvoie false si aucun écran n'a pu être ouvert.
  Future<bool> openVoiceSettings() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _system.invokeMethod<bool>('installTtsVoice') ?? false;
    } catch (_) {
      return false;
    }
  }
}
