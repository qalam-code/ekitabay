import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/http_client.dart';
import 'package:path_provider/path_provider.dart';

/// Récitateur Hafs de mp3quran.net disposant du minutage verset par verset.
class Reciter {
  const Reciter({
    required this.readId,
    required this.name,
    required this.arabicName,
    required this.folder,
  });

  /// Identifiant de la lecture sur mp3quran (minutage : ayat_timing?read=…).
  final int readId;
  final String name;
  final String arabicName;

  /// Dossier des fichiers audio, un par sourate (001.mp3 … 114.mp3).
  final String folder;

  String audioUrl(int surah) => '$folder${surah.toString().padLeft(3, '0')}.mp3';

  Map<String, dynamic> toJson() =>
      {'readId': readId, 'name': name, 'arabicName': arabicName, 'folder': folder};

  factory Reciter.fromJson(Map<String, dynamic> j) => Reciter(
        readId: j['readId'] as int,
        name: j['name'] as String,
        arabicName: j['arabicName'] as String,
        folder: j['folder'] as String,
      );

  /// Récitateur par défaut.
  static const alafasy = Reciter(
    readId: 123,
    name: 'Mishary Rashid Alafasy',
    arabicName: 'مشاري العفاسي',
    folder: 'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/',
  );
}

/// Liste des récitateurs Hafs avec minutage complet (114 sourates),
/// téléchargée depuis mp3quran.net puis gardée en cache pour le hors ligne.
class ReciterRepository {
  ReciterRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  static const _api = 'https://www.mp3quran.net/api/v3';

  Future<File> _cache() async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/reciters_hafs.json');
  }

  Future<List<Reciter>> hafsReciters() async {
    final cache = await _cache();
    try {
      final reads = await _client
          .get(Uri.parse('$_api/ayat_timing/reads'))
          .timeout(const Duration(seconds: 15));
      final names = await _client
          .get(Uri.parse('$_api/reciters?language=fr'))
          .timeout(const Duration(seconds: 15));
      if (reads.statusCode == 200) {
        // Nom en français : la lecture (read) correspond à un « moshaf » du récitateur.
        final frNames = <int, String>{};
        if (names.statusCode == 200) {
          for (final r in json.decode(names.body)['reciters'] as List) {
            for (final m in r['moshaf'] as List) {
              frNames[m['id'] as int] = (r['name'] as String).trim();
            }
          }
        }
        final list = <Reciter>[
          for (final r in json.decode(reads.body) as List)
            if (r['rewaya'] == 'حفص عن عاصم' && r['soar_count'] == 114)
              Reciter(
                readId: r['id'] as int,
                name: frNames[r['id']] ?? (r['name'] as String),
                arabicName: (r['name'] as String).trim(),
                folder: r['folder_url'] as String,
              )
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        await cache.writeAsString(json.encode([for (final r in list) r.toJson()]));
        return list;
      }
    } catch (_) {/* hors ligne : on utilise le cache */}
    if (await cache.exists()) {
      return [
        for (final r in json.decode(await cache.readAsString()) as List)
          Reciter.fromJson(r as Map<String, dynamic>)
      ];
    }
    return const [Reciter.alafasy];
  }
}
