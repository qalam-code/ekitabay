import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/http_client.dart';
import 'package:path_provider/path_provider.dart';


/// Début et fin d'un verset dans le fichier audio de sa sourate (en ms).
class AyahTiming {
  const AyahTiming(this.ayah, this.start, this.end);
  final int ayah;
  final int start;
  final int end;
}

/// Minutage des versets par sourate : téléchargé depuis mp3quran à la première
/// lecture de la sourate, puis conservé sur l'appareil.
class AyahTimingRepository {
  AyahTimingRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  final Map<String, List<AyahTiming>> _memory = {};

  Future<File> _file(int readId, int surah) async {
    final dir = await getApplicationSupportDirectory();
    // « timings4 » : minutage normalisé (numérotation corrigée), voir [_normalize].
    return File('${dir.path}/timings4/$readId/$surah.json');
  }

  /// Minutage de la sourate [surah] (de [ayahCount] versets) pour la lecture
  /// mp3quran [readId].
  Future<List<AyahTiming>> forSurah(int readId, int surah, {required int ayahCount}) async {
    final key = '$readId:$surah';
    final cached = _memory[key];
    if (cached != null) return cached;

    final file = await _file(readId, surah);
    List<AyahTiming>? timings;
    if (await file.exists()) {
      try {
        timings = [
          for (final t in json.decode(await file.readAsString()) as List)
            AyahTiming(t[0] as int, t[1] as int, t[2] as int)
        ];
      } catch (_) {
        timings = null; // Cache illisible : on le retélécharge.
      }
    }

    if (timings == null && readId >= 200000) {
      // EveryAyah : minutage mesuré lors de l'assemblage des versets
      // (voir AudioCacheRepository) ; il faut donc télécharger la sourate avant.
      final support = await getApplicationSupportDirectory();
      final measured = File('${support.path}/audio/$readId/${surah.toString().padLeft(3, '0')}.json');
      if (!await measured.exists()) throw StateError('Sourate non téléchargée');
      timings = [
        for (final t in json.decode(await measured.readAsString()) as List)
          AyahTiming(t[0] as int, t[1] as int, t[2] as int)
      ];
    }

    if (timings == null && readId >= 100000) {
      // quran.com : minutage fait pour ce fichier même (verse timestamps).
      final res = await _client
          .get(Uri.parse('https://api.quran.com/api/v4/chapter_recitations/${readId - 100000}/$surah?segments=true'))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw HttpException('Minutage indisponible (${res.statusCode})');
      }
      final file0 = (json.decode(utf8.decode(res.bodyBytes)) as Map)['audio_file'] as Map;
      timings = [
        for (final t in (file0['timestamps'] as List? ?? const []))
          AyahTiming(
            int.parse('${(t as Map)['verse_key']}'.split(':').last),
            (t['timestamp_from'] as num).toInt(),
            (t['timestamp_to'] as num).toInt(),
          )
      ]..sort((a, b) => a.start.compareTo(b.start));
      if (timings.isEmpty) throw const HttpException('Minutage indisponible');
      await file.parent.create(recursive: true);
      await file.writeAsString(json.encode([for (final t in timings) [t.ayah, t.start, t.end]]));
    }

    if (timings == null) {
      final res = await Mp3Quran.get(_client, '/api/v3/ayat_timing?surah=$surah&read=$readId');
      if (res.statusCode != 200) {
        throw HttpException('Minutage indisponible (${res.statusCode})');
      }
      timings = _normalize([
        for (final m in json.decode(utf8.decode(res.bodyBytes)) as List)
          AyahTiming(
            (m['ayah'] as num).toInt(),
            (m['start_time'] as num).toInt(),
            (m['end_time'] as num).toInt(),
          )
      ]..sort((a, b) => a.start.compareTo(b.start)), surah, ayahCount);
      await file.parent.create(recursive: true);
      await file.writeAsString(
          json.encode([for (final t in timings) [t.ayah, t.start, t.end]]));
    }

    _memory[key] = timings;
    return timings;
  }

  /// mp3quran numérote les versets à partir de 1, l'entrée 0 étant ce qui
  /// précède le premier verset (isti'âdha, basmala). Dans Al-Fâtiḥa, la
  /// basmala EST le verset 1 : chez certains récitateurs (al-Ḥuṣarī), elle est
  /// pourtant notée 0 (avec l'isti'âdha) et toute la sourate est décalée
  /// d'un verset, parfois avec le dernier verset manquant (al-Ḥudhayfī :
  /// 0 à 5 au lieu de 1 à 7). Dans Al-Fâtiḥa, une entrée 0 sans verset 7
  /// signifie donc ce décalage. Ailleurs, une entrée 0 est la basmala
  /// d'introduction, même quand le dernier verset manque (al-Ḥudhayfī, Al-Anfāl).
  static List<AyahTiming> _normalize(List<AyahTiming> raw, int surah, int ayahCount) {
    final hasZero = raw.any((t) => t.ayah == 0);
    final positive = raw.where((t) => t.ayah > 0).toList();
    final maxAyah = positive.isEmpty ? 0 : positive.map((t) => t.ayah).reduce((a, b) => a > b ? a : b);
    if (surah == 1 && hasZero && maxAyah < ayahCount) {
      return [for (final t in raw) AyahTiming(t.ayah + 1, t.start, t.end)];
    }
    return positive;
  }
}
