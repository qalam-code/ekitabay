import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';
import 'arabic_speaker.dart';

/// Sons enregistrés du module Arabe : un MP3 par lettre, mot, exemple et
/// paragraphe, fabriqués à partir du texte vocalisé (workflow
/// « Sons du module Arabe », tool/arabic_audio/make_audio.py) et réunis dans
/// un seul fichier. Téléchargé en une fois, à la demande, puis gardé sur le
/// téléphone : les sons sont alors précis et instantanés, même hors ligne.
class ArabicAudioPack extends ChangeNotifier {
  static const url = 'https://github.com/qalam-code/ekitabay/releases/download/arabic-audio/arabic-audio.zip';

  bool _installed = false;
  bool _checked = false;
  bool _downloading = false;
  double _progress = 0;
  String? _error;
  Directory? _dir;

  bool get installed => _installed;
  bool get downloading => _downloading;

  /// De 0 à 1 pendant le téléchargement (0 si la taille est inconnue).
  double get progress => _progress;
  String? get error => _error;

  /// Même clé que tool/arabic_audio/make_audio.py (key_of).
  static String keyOf(String text) =>
      sha1.convert(utf8.encode(ArabicSpeaker.pausal(text))).toString().substring(0, 16);

  Future<Directory> _folder() async =>
      _dir ??= Directory('${(await getApplicationSupportDirectory()).path}/arabic_audio');

  Future<bool> check() async {
    if (_checked) return _installed;
    _installed = await File('${(await _folder()).path}/manifest.json').exists();
    _checked = true;
    notifyListeners();
    return _installed;
  }

  /// Fichier du son de [text], ou null s'il n'est pas dans le pack.
  Future<File?> fileFor(String text) async {
    if (!await check()) return null;
    final f = File('${(await _folder()).path}/${keyOf(text)}.mp3');
    return await f.exists() ? f : null;
  }

  /// Télécharge et installe le pack ; renvoie true si tout s'est bien passé.
  Future<bool> download() async {
    if (_downloading) return false;
    _downloading = true;
    _progress = 0;
    _error = null;
    notifyListeners();
    final client = createHttpClient();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(url)));
      if (res.statusCode == 404) {
        _error = 'Les sons ne sont pas encore disponibles sur le serveur. Réessayez plus tard.';
        return false;
      }
      if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
      final total = res.contentLength ?? 0;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in res.stream) {
        bytes.add(chunk);
        if (total > 0) {
          _progress = bytes.length / total;
          notifyListeners();
        }
      }
      final dir = await _folder();
      final tmp = Directory('${dir.path}.tmp');
      if (await tmp.exists()) await tmp.delete(recursive: true);
      await tmp.create(recursive: true);
      final archive = ZipDecoder().decodeBytes(bytes.takeBytes());
      for (final f in archive.files) {
        if (!f.isFile || f.name.contains('/') || f.name.contains('..')) continue;
        final data = f.readBytes();
        if (data != null) await File('${tmp.path}/${f.name}').writeAsBytes(data);
      }
      if (!await File('${tmp.path}/manifest.json').exists()) throw Exception('Pack incomplet.');
      if (await dir.exists()) await dir.delete(recursive: true);
      await tmp.rename(dir.path);
      _installed = true;
      _checked = true;
      return true;
    } catch (e) {
      debugPrint('Sons arabes : $e');
      _error = 'Téléchargement impossible : vérifiez la connexion puis réessayez.';
      return false;
    } finally {
      client.close();
      _downloading = false;
      notifyListeners();
    }
  }

  /// Supprime le pack (place libérée sur le téléphone).
  Future<void> remove() async {
    final dir = await _folder();
    if (await dir.exists()) await dir.delete(recursive: true);
    _installed = false;
    notifyListeners();
  }
}
