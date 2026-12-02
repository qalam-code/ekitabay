import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';

/// Un hadith : numéro, texte arabe et traduction.
class Hadith {
  const Hadith({required this.number, required this.arabic, required this.translation});
  final int number;
  final String arabic;
  final String translation;
}

/// Un recueil proposé dans l'application.
class HadithCollection {
  const HadithCollection({
    required this.id,
    required this.title,
    required this.arabicTitle,
    required this.translations,
  });

  final String id; // ex. nawawi
  final String title;
  final String arabicTitle;

  /// Langue → édition de la source (ex. 'fr' → 'fra-nawawi').
  final Map<String, String> translations;

  String get arabicEdition => 'ara-$id';
}

class HadithException implements Exception {
  const HadithException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Recueils du projet libre « hadith-api » (github.com/fawazahmed0/hadith-api),
/// servis par jsDelivr. Chaque édition est téléchargée une fois puis gardée :
///   <support>/hadith/<édition>.json
class HadithRepository {
  HadithRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  final Map<String, List<String>> _memory = {};

  static const _base = 'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions';

  static const nawawi = HadithCollection(
    id: 'nawawi',
    title: 'Les 40 hadiths de Nawawi',
    arabicTitle: 'الأربعون النووية',
    translations: {'fr': 'fra-nawawi', 'en': 'eng-nawawi'},
  );

  static const collections = [nawawi];

  Future<File> _file(String edition) async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/hadith/$edition.json');
  }

  Future<bool> isDownloaded(String edition) async => (await _file(edition)).exists();

  /// Télécharge une édition (liste des textes, dans l'ordre des numéros).
  Future<void> download(String edition) async {
    final res = await _client
        .get(Uri.parse('$_base/$edition.min.json'))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw HadithException('Le serveur a répondu ${res.statusCode}.');
    }
    final data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final list = (data['hadiths'] as List).cast<Map<String, dynamic>>()
      ..sort((a, b) => (a['hadithnumber'] as num).compareTo(b['hadithnumber'] as num));
    final texts = [for (final h in list) ((h['text'] ?? '') as String).trim()];
    final file = await _file(edition);
    await file.parent.create(recursive: true);
    await file.writeAsString(json.encode(texts));
    _memory[edition] = texts;
  }

  Future<List<String>> _load(String edition) async {
    final cached = _memory[edition];
    if (cached != null) return cached;
    final file = await _file(edition);
    if (!await file.exists()) await download(edition);
    final texts = (json.decode(await (await _file(edition)).readAsString()) as List).cast<String>();
    _memory[edition] = texts;
    return texts;
  }

  /// Les hadiths du recueil, texte arabe et traduction dans la [language] choisie.
  Future<List<Hadith>> hadiths(HadithCollection c, String language) async {
    final arabic = await _load(c.arabicEdition);
    final edition = c.translations[language] ?? c.translations.values.first;
    final translation = await _load(edition);
    return [
      for (var i = 0; i < arabic.length; i++)
        Hadith(
          number: i + 1,
          arabic: arabic[i],
          translation: i < translation.length ? translation[i] : '',
        ),
    ];
  }
}
