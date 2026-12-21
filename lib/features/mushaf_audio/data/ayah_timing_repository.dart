import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Début et fin d'un verset dans le fichier audio de sa sourate (en ms).
class AyahTiming {
  const AyahTiming(this.ayah, this.start, this.end);
  final int ayah;
  final int start;
  final int end;
}

/// Minutage des versets par sourate : mesuré sur l'appareil quand la sourate
/// est assemblée verset par verset (voir AudioCacheRepository), puis relu ici.
class AyahTimingRepository {
  final Map<String, List<AyahTiming>> _memory = {};

  /// Minutage de la sourate [surah] pour le récitateur [readId] (la sourate
  /// doit être téléchargée).
  Future<List<AyahTiming>> forSurah(int readId, int surah, {required int ayahCount}) async {
    final key = '$readId:$surah';
    final cached = _memory[key];
    if (cached != null) return cached;
    final support = await getApplicationSupportDirectory();
    final measured = File('${support.path}/audio/$readId/${surah.toString().padLeft(3, '0')}.json');
    if (!await measured.exists()) throw StateError('Sourate non téléchargée');
    final timings = [
      for (final t in json.decode(await measured.readAsString()) as List)
        AyahTiming(t[0] as int, t[1] as int, t[2] as int)
    ];
    _memory[key] = timings;
    return timings;
  }
}
