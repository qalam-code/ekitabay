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

  /// Récitateurs de quran.com (QuranicAudio) : identifiant décalé de
  /// [qdcBase] pour ne jamais se confondre avec une lecture mp3quran.
  static const qdcBase = 100000;
  bool get isQdc => readId >= qdcBase && readId < everyAyahBase;
  int get qdcId => readId - qdcBase;

  /// Récitateurs d'EveryAyah (un fichier par verset) : identifiant décalé de
  /// [everyAyahBase]. Les versets sont téléchargés puis assemblés en un
  /// fichier de sourate sur l'appareil, avec un minutage exact.
  static const everyAyahBase = 200000;
  bool get isEveryAyah => readId >= everyAyahBase;

  /// mp3quran : 001.mp3 … ; quran.com : 1.mp3 …
  String audioUrl(int surah) =>
      isQdc ? '$folder$surah.mp3' : '$folder${surah.toString().padLeft(3, '0')}.mp3';

  /// EveryAyah : fichier du verset [ayah] de la sourate [surah] (001001.mp3 …).
  String verseUrl(int surah, int ayah) =>
      '$folder${surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3';

  Map<String, dynamic> toJson() =>
      {'readId': readId, 'name': name, 'arabicName': arabicName, 'folder': folder};

  factory Reciter.fromJson(Map<String, dynamic> j) => Reciter(
        readId: j['readId'] as int,
        name: j['name'] as String,
        arabicName: j['arabicName'] as String,
        folder: j['folder'] as String,
      );

  /// Récitateur par défaut : al-ʿAfāsy, fichiers et minutage de quran.com
  /// (minutage fait pour ces fichiers mêmes, donc précis).
  static const alafasy = Reciter(
    readId: qdcBase + 7,
    name: 'Mishary Rashid Alafasy',
    arabicName: 'مشاري العفاسي',
    folder: 'https://download.quranicaudio.com/qdc/mishari_al_afasy/murattal/',
  );

  /// Ancien récitateur par défaut (mp3quran), remplacé par [alafasy].
  static const alafasyMp3quranId = 123;

  /// Récitations de quran.com avec minutage par verset (chapter_reciters),
  /// en murattal (et Abdul Basit mujawwad) : id, nom, nom arabe.
  static const qdc = <(int, String, String)>[
    (7, 'Mishary Rashid Alafasy', 'مشاري العفاسي'),
    (6, 'Mahmoud Khalil Al-Husary', 'محمود خليل الحصري'),
    (9, 'Muhammad Siddiq Al-Minshawi', 'محمد صديق المنشاوي'),
    (2, 'Abdul Basit Abdul Samad', 'عبد الباسط عبد الصمد'),
    (1, 'Abdul Basit Abdul Samad (mujawwad)', 'عبد الباسط عبد الصمد · مجوّد'),
    (3, 'Abdur-Rahman As-Sudais', 'عبد الرحمن السديس'),
    (10, "Sa'ud Ash-Shuraym", 'سعود الشريم'),
    (4, 'Abu Bakr Al-Shatri', 'أبو بكر الشاطري'),
    (5, 'Hani Ar-Rifai', 'هاني الرفاعي'),
    (97, 'Yasser Ad-Dossary', 'ياسر الدوسري'),
    (161, 'Khalifa Al-Tunaiji', 'خليفة الطنيجي'),
  ];
}

/// Liste des récitateurs Hafs avec minutage complet (114 sourates),
/// téléchargée depuis mp3quran.net puis gardée en cache pour le hors ligne.
class ReciterRepository {
  ReciterRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;

  Future<File> _cache() async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/reciters_hafs.json');
  }

  /// Cause du dernier échec de chargement (affichée pour la corriger).
  String? lastError;

  /// Récitateurs quran.com : le dossier de leurs fichiers est lu une fois
  /// dans l'API (adresse du fichier de la sourate 1).
  Future<List<Reciter>> _qdcReciters() async {
    Future<Reciter?> one((int, String, String) r) async {
      try {
        final res = await _client
            .get(Uri.parse('https://api.quran.com/api/v4/chapter_recitations/${r.$1}/1'))
            .timeout(const Duration(seconds: 20));
        if (res.statusCode != 200) return null;
        final url = (json.decode(utf8.decode(res.bodyBytes))['audio_file'] as Map)['audio_url'] as String?;
        if (url == null || !url.endsWith('/1.mp3')) return null;
        return Reciter(
          readId: Reciter.qdcBase + r.$1,
          name: r.$2,
          arabicName: r.$3,
          folder: url.substring(0, url.length - '1.mp3'.length),
        );
      } catch (_) {
        return null;
      }
    }

    final found = await Future.wait(Reciter.qdc.map(one));
    return [for (final r in found) if (r != null) r];
  }

  Future<List<Reciter>> hafsReciters() async {
    final cache = await _cache();
    lastError = null;
    final qdc = await _qdcReciters();
    try {
      final reads = await Mp3Quran.get(_client, '/api/v3/ayat_timing/reads');
      if (reads.statusCode == 200) {
        // Noms en français : facultatifs (en cas d'échec, les noms arabes).
        final frNames = <int, String>{};
        try {
          final names = await Mp3Quran.get(_client, '/api/v3/reciters?language=fr');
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
          // quran.com d'abord (minutage précis), puis mp3quran.
          final all = [...qdc, ...list];
          await cache.writeAsString(json.encode([for (final r in all) r.toJson()]));
          return all;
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
