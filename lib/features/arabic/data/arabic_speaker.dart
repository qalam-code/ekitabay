import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Prononciation par la synthèse vocale du téléphone (voix arabe).
class ArabicSpeaker {
  final FlutterTts _tts = FlutterTts();
  static const _system = MethodChannel('ekitabay/system');
  bool _ready = false;
  bool _offline = false;

  /// true quand une voix arabe installée sur le téléphone est utilisée :
  /// les sons sont alors instantanés, même sans connexion. Sinon la voix
  /// passe par internet et tarde quand la connexion est faible.
  bool get offline => _offline;

  /// false si aucune voix arabe n'est installée sur le téléphone. Revérifié
  /// à chaque fois tant qu'elle manque : l'utilisateur peut l'installer
  /// puis revenir dans l'application.
  Future<bool> _init() async {
    if (_ready && _offline) return true;
    try {
      if (!_ready) {
        final ok = await _tts.isLanguageAvailable('ar');
        if (ok == true || ok == 1) {
          await _tts.setLanguage('ar');
          await _tts.setSpeechRate(0.35);
          _ready = true;
        }
      }
      if (_ready) await _pickOfflineVoice();
    } catch (_) {
      // on garde l'état précédent
    }
    return _ready;
  }

  /// Choisit une voix arabe dont les données sont sur le téléphone
  /// (pas besoin d'internet), si elle existe.
  Future<void> _pickOfflineVoice() async {
    if (!Platform.isAndroid) {
      _offline = true; // iOS : les voix sont toujours locales
      return;
    }
    final voices = await _tts.getVoices;
    if (voices is! List) return;
    Map? best;
    for (final v in voices) {
      if (v is! Map) continue;
      final locale = '${v['locale'] ?? ''}'.toLowerCase();
      if (!locale.startsWith('ar')) continue;
      final network = '${v['network_required'] ?? '0'}' == '1';
      final features = '${v['features'] ?? ''}';
      if (network || features.contains('notInstalled')) continue;
      best ??= v;
      // les voix « ar-xa » (arabe standard) d'abord
      if (locale.contains('xa') && !'${best['locale']}'.toLowerCase().contains('xa')) best = v;
    }
    if (best == null) {
      _offline = false;
      return;
    }
    final set = await _tts.setVoice({'name': '${best['name']}', 'locale': '${best['locale']}'});
    _offline = set == 1 || set == true;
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
