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

  /// Cause du dernier échec de chargement (affichée pour la corriger).
  String? lastError;

  Future<List<Reciter>> hafsReciters() async {
    final cache = await _cache();
    lastError = null;
    try {
      final reads = await _client
          .get(Uri.parse('$_api/ayat_timing/reads'))
          .timeout(const Duration(seconds: 20));
      if (reads.statusCode == 200) {
        // Noms en français : facultatifs (en cas d'échec, les noms arabes).
        final frNames = <int, String>{};
        try {
          final names = await _client
              .get(Uri.parse('$_api/reciters?language=fr'))
              .timeout(const Duration(seconds: 20));
          if (names.statusCode == 200) {
            // Toujours décoder en UTF-8 : le serveur n'indique pas toujours
            // l'encodage, et l'arabe serait alors illisible.
            for (final r in json.decode(utf8.decode(names.bodyBytes))['reciters'] as List) {
              for (final m in r['moshaf'] as List) {
                frNames[(m['id'] as num).toInt()] = (r['name'] as String).trim();
              }
            }
          }
        } catch (_) {/* noms arabes */}
        final list = <Reciter>[
          for (final r in json.decode(utf8.decode(reads.bodyBytes)) as List)
            if ((r['rewaya'] as String?)?.trim() == 'حفص عن عاصم' && (r['soar_count'] as num?) == 114)
              Reciter(
                readId: (r['id'] as num).toInt(),
                name: frNames[(r['id'] as num).toInt()] ?? (r['name'] as String).trim(),
                arabicName: (r['name'] as String).trim(),
                folder: r['folder_url'] as String,
              )
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        // Liste vide (réponse inattendue) : on garde le cache précédent.
        if (list.isNotEmpty) {
          await cache.writeAsString(json.encode([for (final r in list) r.toJson()]));
          return list;
        }
        lastError = 'réponse reçue mais aucun récitateur Hafs reconnu';
      } else {
        lastError = 'le serveur a répondu ${reads.statusCode}';
      }
    } catch (e) {
      // hors ligne : on utilise le cache
      lastError = '$e'.split('\n').first;
    }
    if (await cache.exists()) {
      final cached = [
        for (final r in json.decode(await cache.readAsString()) as List)
          Reciter.fromJson(r as Map<String, dynamic>)
      ];
      if (cached.isNotEmpty) return cached;
    }
    return const [Reciter.alafasy];
  }
}
