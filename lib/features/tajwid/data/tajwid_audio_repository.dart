import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';

/// Audio d'un verset pour les exemples du Tajwid, avec le minutage de chaque mot.
class TajwidVerseAudio {
  const TajwidVerseAudio({required this.path, required this.words});

  /// Fichier mp3 du verset, sur l'appareil.
  final String path;

  /// Position du mot (1 = premier mot du verset) → début et fin (ms) dans le fichier.
  final Map<int, (int, int)> words;

  /// Extrait des mots [from] à [to] (inclus), ou null si le minutage manque.
  (Duration, Duration)? clip(int from, int to) {
    final a = words[from];
    final b = words[to];
    if (a == null || b == null) return null;
    final start = a.$1 > 60 ? a.$1 - 60 : 0;
    // Petite marge après le dernier mot, sans empiéter sur le mot suivant.
    final next = words[to + 1];
    var end = b.$2 + 180;
    if (next != null && end > next.$1 + 40) end = next.$1 + 40;
    return (Duration(milliseconds: start), Duration(milliseconds: end));
  }
}

/// Récitation de Mishary al-ʿAfāsy, verset par verset (Quran.com) : chaque
/// exemple ne télécharge que son verset (quelques centaines de Ko), une seule
/// fois. Indépendant de l'audio des sourates du module Coran.
class TajwidAudioRepository {
  TajwidAudioRepository({http.Client? client}) : _client = client ?? createHttpClient();

  static const _recitation = 7; // Mishary Rashid al-ʿAfāsy (Quran.com)
  static const reciterName = 'Mishary al-ʿAfāsy';

  final http.Client _client;
  final Map<String, TajwidVerseAudio> _memory = {};

  Future<Directory> _dir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/tajwid_audio');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<TajwidVerseAudio> verse(int surah, int ayah) async {
    final key = '${surah}_$ayah';
    final cached = _memory[key];
    if (cached != null) return cached;

    final dir = await _dir();
    final meta = File('${dir.path}/$key.json');
    final mp3 = File('${dir.path}/$key.mp3');

    if (!await meta.exists() || !await mp3.exists()) {
      final res = await _client
          .get(Uri.parse('https://api.quran.com/api/v4/recitations/$_recitation/by_ayah/'
              '$surah:$ayah?fields=segments'))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
      final files = (json.decode(utf8.decode(res.bodyBytes))['audio_files'] as List?) ?? const [];
      if (files.isEmpty) throw Exception('Audio introuvable pour $surah:$ayah.');
      final file = files.first as Map<String, dynamic>;
      final url = file['url'] as String;

      final audio = await _client
          .get(Uri.parse(url.startsWith('http') ? url : 'https://verses.quran.com/$url'))
          .timeout(const Duration(seconds: 40));
      if (audio.statusCode != 200) throw Exception('Le serveur a répondu ${audio.statusCode}.');
      await mp3.writeAsBytes(audio.bodyBytes, flush: true);
      await meta.writeAsString(json.encode({'segments': file['segments'] ?? const []}));
    }

    // Segments Quran.com : [indice, position du mot, début ms, fin ms].
    final words = <int, (int, int)>{};
    final data = json.decode(await meta.readAsString()) as Map<String, dynamic>;
    for (final s in (data['segments'] as List? ?? const [])) {
      final l = s as List;
      if (l.length >= 4) {
        words[(l[1] as num).toInt()] = ((l[2] as num).toInt(), (l[3] as num).toInt());
      }
    }
    final result = TajwidVerseAudio(path: mp3.path, words: words);
    _memory[key] = result;
    return result;
  }
}
