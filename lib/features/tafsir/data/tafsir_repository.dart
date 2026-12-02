import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/http_client.dart';
import 'package:path_provider/path_provider.dart';

/// Un tafsir (exégèse) proposé par la source.
class TafsirEdition {
  const TafsirEdition(this.slug, this.name, this.author, this.language);

  final String slug; // ex. ar-tafsir-ibn-kathir
  final String name;
  final String author;
  final String language; // en anglais dans la source : Arabic, French…

  bool get isArabic => language.toLowerCase() == 'arabic';

  /// Nom de la langue en français pour l'affichage.
  String get languageFr => switch (language.toLowerCase()) {
        'arabic' => 'Arabe',
        'french' => 'Français',
        'english' => 'Anglais',
        'urdu' => 'Ourdou',
        'bengali' => 'Bengali',
        'russian' => 'Russe',
        'turkish' => 'Turc',
        'indonesian' => 'Indonésien',
        'spanish' => 'Espagnol',
        'italian' => 'Italien',
        'persian' => 'Persan',
        'fulah' => 'Peul',
        'chinese' => 'Chinois',
        'japanese' => 'Japonais',
        'bosnian' => 'Bosnien',
        'albanian' => 'Albanais',
        'vietnamese' => 'Vietnamien',
        'tamil' => 'Tamoul',
        'thai' => 'Thaï',
        'hindi' => 'Hindi',
        'uzbek' => 'Ouzbek',
        'kurdish' => 'Kurde',
        'pashto' => 'Pachto',
        'serbian' => 'Serbe',
        _ => language,
      };

  Map<String, dynamic> toJson() =>
      {'slug': slug, 'name': name, 'author_name': author, 'language_name': language};

  factory TafsirEdition.fromJson(Map<String, dynamic> j) => TafsirEdition(
        j['slug'] as String,
        (j['name'] ?? j['slug']) as String,
        (j['author_name'] ?? '') as String,
        (j['language_name'] ?? '') as String,
      );
}

/// Explication d'un verset. [fromAyah] est le premier verset du passage
/// commenté quand le commentaire couvre plusieurs versets (fréquent chez Ibn Kathir).
class TafsirEntry {
  const TafsirEntry({required this.text, required this.fromAyah, required this.ayah});
  final String text;
  final int fromAyah;
  final int ayah;
  bool get isGrouped => fromAyah != ayah;
}

class TafsirException implements Exception {
  const TafsirException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Tafsirs du projet libre « tafsir_api » (github.com/spa5k/tafsir_api),
/// servis par jsDelivr. Chaque verset consulté est gardé sur l'appareil :
///   <support>/tafsir/<slug>/<sourate>/<verset>.json
class TafsirRepository {
  TafsirRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;

  static const _base = 'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir';

  /// Tafsir par défaut : Ibn Kathir, texte arabe.
  static const defaultEdition =
      TafsirEdition('ar-tafsir-ibn-kathir', 'Tafsir Ibn Kathir', 'Hafiz Ibn Kathir', 'Arabic');

  /// Proposés en tête de liste.
  static const recommended = <String>[
    'ar-tafsir-ibn-kathir',
    'en-tafisr-ibn-kathir',
    'french-mokhtasar',
    'ar-tafsir-as-saadi',
    'ar-tafsir-muyassar',
    'ar-tafsir-al-jalalayn',
    'ar-tafseer-al-qurtubi',
    'ar-tafsir-al-tabari',
    'ar-tafsir-al-baghawi',
    'en-al-jalalayn',
  ];

  /// Tafsir proposé automatiquement pour la langue de la traduction choisie
  /// (code ISO, ex. « fr »). Ibn Kathir quand il existe dans la langue, sinon
  /// Al-Mukhtasar (exégèse abrégée du Centre de tafsir), sinon l'arabe.
  static TafsirEdition forLanguage(String code) => _byLanguage[code] ?? defaultEdition;

  static const _byLanguage = <String, TafsirEdition>{
    'ar': defaultEdition,
    'fr': TafsirEdition('french-mokhtasar', 'Al-Mukhtasar (exégèse abrégée)',
        'Centre de tafsir pour les études coraniques', 'French'),
    'en': TafsirEdition('en-tafisr-ibn-kathir', 'Tafsir Ibn Kathir', 'Hafiz Ibn Kathir', 'English'),
    'ur': TafsirEdition('ur-tafseer-ibn-e-kaseer', 'Tafsir Ibn Kathir', 'Hafiz Ibn Kathir', 'Urdu'),
    'bn': TafsirEdition('bn-tafseer-ibn-e-kaseer', 'Tafsir Ibn Kathir', 'Tawheed Publication', 'Bengali'),
    'ru': TafsirEdition('ru-tafsir-ibne-kahtir', 'Tafsir Ibn Kathir', 'Hafiz Ibn Kathir', 'Russian'),
    'tr': TafsirEdition('tr-tafsir-ibne-kathir', 'Tafsir Ibn Kathir', 'Hafiz Ibn Kathir', 'Turkish'),
    'id': TafsirEdition('id-tafsir-as-saadi', 'Tafsir As-Saadi', 'As-Saadi', 'Indonesian'),
    'es': TafsirEdition('spanish-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Spanish'),
    'it': TafsirEdition('italian-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Italian'),
    'fa': TafsirEdition('persian-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Persian'),
    'zh': TafsirEdition('chinese-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Chinese'),
    'ja': TafsirEdition('japanese-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Japanese'),
    'bs': TafsirEdition('bosnian-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Bosnian'),
    'sq': TafsirEdition('sq-saadi', 'Tafsir As-Saadi', 'As-Saadi', 'Albanian'),
    'ml': TafsirEdition('malayalam-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Malayalam'),
    'vi': TafsirEdition('vietnamese-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Vietnamese'),
    'ta': TafsirEdition('tamil-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Tamil'),
    'th': TafsirEdition('thai-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Thai'),
    'hi': TafsirEdition('hindi-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Hindi'),
    'uz': TafsirEdition('uzbek-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Uzbek'),
    'az': TafsirEdition('azeri-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Azeri'),
    'ku': TafsirEdition('kurdish-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Kurdish'),
    'ps': TafsirEdition('pashto-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Pashto'),
    'sr': TafsirEdition('serbian-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Serbian'),
    'ky': TafsirEdition('kyrgyz-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Kyrgyz'),
    'si': TafsirEdition('sinhalese-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Sinhala'),
    'tl': TafsirEdition('tagalog-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Tagalog'),
    'km': TafsirEdition('khmer-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Central Khmer'),
    'as': TafsirEdition('assamese-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Assamese'),
    'te': TafsirEdition('telugu-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Telugu'),
    'ug': TafsirEdition('uyghur-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Uighur'),
    'ff': TafsirEdition('fulani-mokhtasar', 'Al-Mukhtasar', 'Centre de tafsir', 'Fulah'),
  };

  Future<Directory> _dir() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/tafsir');
  }

  /// Tous les tafsirs disponibles (liste mise en cache pour le hors ligne).
  Future<List<TafsirEdition>> editions() async {
    final cache = File('${(await _dir()).path}/editions.json');
    try {
      final res = await _client
          .get(Uri.parse('$_base/editions.json'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final list = [
          for (final e in json.decode(utf8.decode(res.bodyBytes)) as List)
            TafsirEdition.fromJson(e as Map<String, dynamic>)
        ];
        await cache.parent.create(recursive: true);
        await cache.writeAsString(json.encode([for (final e in list) e.toJson()]));
        return list;
      }
    } catch (_) {/* hors ligne : cache */}
    if (await cache.exists()) {
      return [
        for (final e in json.decode(await cache.readAsString()) as List)
          TafsirEdition.fromJson(e as Map<String, dynamic>)
      ];
    }
    return const [defaultEdition];
  }

  Future<String> _raw(String slug, int surah, int ayah) async {
    final file = File('${(await _dir()).path}/$slug/$surah/$ayah.json');
    if (await file.exists()) {
      return (json.decode(await file.readAsString()) as Map)['text'] as String? ?? '';
    }
    final res = await _client
        .get(Uri.parse('$_base/$slug/$surah/$ayah.json'))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 404) return '';
    if (res.statusCode != 200) {
      throw TafsirException('Le serveur a répondu ${res.statusCode}.');
    }
    final body = utf8.decode(res.bodyBytes);
    final text = (json.decode(body) as Map)['text'] as String? ?? '';
    await file.parent.create(recursive: true);
    await file.writeAsString(json.encode({'text': text}));
    return text;
  }

  /// Explication du verset [surah]:[ayah]. Si ce verset n'a pas de texte propre
  /// (commentaire commun à plusieurs versets), on remonte au début du passage.
  Future<TafsirEntry> ayah(String slug, int surah, int ayah) async {
    for (var a = ayah; a >= 1 && a > ayah - 15; a--) {
      final text = _clean(await _raw(slug, surah, a));
      if (text.isNotEmpty) return TafsirEntry(text: text, fromAyah: a, ayah: ayah);
    }
    return TafsirEntry(text: '', fromAyah: ayah, ayah: ayah);
  }

  /// Retire les notes de variantes de manuscrits [[…]] et les espaces superflus.
  static String _clean(String s) => s
      .replaceAll(RegExp(r'\[\[[^\]]*\]\]'), '')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();

  /// Espace occupé par les explications gardées sur l'appareil.
  Future<int> usedBytes() async {
    final dir = await _dir();
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final f in dir.list(recursive: true)) {
      if (f is File) total += await f.length();
    }
    return total;
  }
}
