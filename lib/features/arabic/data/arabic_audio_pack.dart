import 'dart:async';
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

  /// Version du pack publié (augmentée quand les sons sont refaits).
  static const versionUrl = 'https://raw.githubusercontent.com/qalam-code/ekitabay/main/content/arabic/audio.json';

  bool _installed = false;
  bool _checked = false;
  bool _downloading = false;
  double _progress = 0;
  int _received = 0;
  int _total = 0;
  String? _error;
  Directory? _dir;

  bool get installed => _installed;

  /// Une version plus récente des sons est publiée.
  bool get updateAvailable => _updateAvailable;
  bool _updateAvailable = false;
  bool get downloading => _downloading;

  /// De 0 à 1 pendant le téléchargement (0 si la taille est inconnue).
  double get progress => _progress;
  String? get error => _error;

  /// Mégaoctets reçus, et taille totale (0 si inconnue).
  double get receivedMb => _received / 1048576;
  double get totalMb => _total / 1048576;

  /// Même clé que tool/arabic_audio/make_audio.py (key_of).
  static String keyOf(String text) =>
      sha1.convert(utf8.encode(ArabicSpeaker.pausal(text))).toString().substring(0, 16);

  Future<Directory> _folder() async =>
      _dir ??= Directory('${(await getApplicationSupportDirectory()).path}/arabic_audio');

  Future<bool> check() async {
    if (_checked) return _installed;
    final manifest = File('${(await _folder()).path}/manifest.json');
    _installed = await manifest.exists();
    _checked = true;
    notifyListeners();
    if (_installed) _checkUpdate(manifest); // sans attendre
    return _installed;
  }

  Future<void> _checkUpdate(File manifest) async {
    final client = createHttpClient();
    try {
      final local = json.decode(await manifest.readAsString()) as Map<String, dynamic>;
      final res = await client.get(Uri.parse(versionUrl)).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return;
      final remote = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final newer = ((remote['version'] as num?)?.toInt() ?? 0) > ((local['version'] as num?)?.toInt() ?? 0);
      if (newer != _updateAvailable) {
        _updateAvailable = newer;
        notifyListeners();
      }
    } catch (_) {
      // hors ligne : on garde les sons installés
    } finally {
      client.close();
    }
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
    final dir0 = await _folder();
    final zip = File('${dir0.path}.zip');
    try {
      final res = await client.send(http.Request('GET', Uri.parse(url)));
      if (res.statusCode == 404) {
        _error = 'Les sons ne sont pas encore disponibles sur le serveur. Réessayez plus tard.';
        return false;
      }
      if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
      final total = res.contentLength ?? int.tryParse(res.headers['content-length'] ?? '') ?? 0;
      _total = total;
      _received = 0;
      // Écrit au fur et à mesure (pas tout en mémoire) ; abandon si plus rien
      // n'arrive pendant 45 s.
      final sink = zip.openWrite();
      try {
        await for (final chunk in res.stream.timeout(const Duration(seconds: 45))) {
          sink.add(chunk);
          _received += chunk.length;
          if (total > 0) _progress = _received / total;
          notifyListeners();
        }
      } finally {
        await sink.close();
      }
      if (total > 0 && _received < total) throw Exception('Téléchargement interrompu.');
      final dir = await _folder();
      final tmp = Directory('${dir.path}.tmp');
      if (await tmp.exists()) await tmp.delete(recursive: true);
      await tmp.create(recursive: true);
      final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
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
      _updateAvailable = false;
      return true;
    } catch (e) {
      debugPrint('Sons arabes : $e');
      final detail = e is TimeoutException ? 'plus de réponse du serveur' : '$e';
      _error = 'Téléchargement impossible ($detail). Vérifiez la connexion puis réessayez.';
      return false;
    } finally {
      if (await zip.exists()) await zip.delete();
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
