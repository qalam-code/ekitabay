import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/http_client.dart';
import 'package:path_provider/path_provider.dart';

/// Une traduction disponible sur alquran.cloud.
class TranslationEdition {
  const TranslationEdition(this.id, this.language, this.name, this.englishName);

  final String id; // ex. fr.hamidullah
  final String language; // code ISO, ex. fr
  final String name;
  final String englishName;

  Map<String, dynamic> toJson() =>
      {'identifier': id, 'language': language, 'name': name, 'englishName': englishName};

  factory TranslationEdition.fromJson(Map<String, dynamic> j) => TranslationEdition(
        j['identifier'] as String,
        j['language'] as String,
        (j['name'] ?? j['englishName']) as String,
        j['englishName'] as String,
      );
}

class TranslationException implements Exception {
  TranslationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Texte arabe et traductions, verset par verset (6 236 versets, numérotation Hafs).
///
/// Chaque édition est téléchargée une seule fois depuis alquran.cloud, au moment
/// où elle est choisie, puis conservée sur l'appareil :
///   <support>/texts/<identifiant>.json   (liste de 6 236 chaînes)
class TranslationRepository {
  TranslationRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  final Map<String, List<String>> _memory = {};

  static const arabicEdition = 'quran-uthmani';

  /// Translittération en lettres latines (Tanzil, via alquran.cloud).
  static const transliterationEdition = 'en.transliteration';
  static const defaultEdition = TranslationEdition(
      'fr.hamidullah', 'fr', 'Hamidullah', 'Muhammad Hamidullah');
  static const _api = 'https://api.alquran.cloud/v1';

  /// Traductions absentes d'alquran.cloud, hébergées avec l'application
  /// (dossier content/translations du dépôt) : liste JSON de 6 236 versets.
  static const extraEditions = [
    TranslationEdition('wo.lo', 'wo', 'Sëriñ Seexunaa Lóo Ngaabu', 'Wolof · Sëriñ Seexunaa Lóo Ngaabu'),
  ];
  static const _extraBase =
      'https://raw.githubusercontent.com/qalam-code/ekitabay/main/content/translations/';
  static bool _isExtra(String id) => extraEditions.any((e) => e.id == id);
  static const _totalAyahs = 6236;

  Future<Directory> _dir() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/texts');
  }

  Future<File> _file(String id) async => File('${(await _dir()).path}/$id.json');

  Future<bool> isDownloaded(String id) async => (await _file(id)).exists();

  /// Liste des traductions proposées (mise en cache pour le hors ligne).
  Future<List<TranslationEdition>> availableEditions() async =>
      [...extraEditions, ...await _remoteEditions()];

  Future<List<TranslationEdition>> _remoteEditions() async {
    final cache = File('${(await _dir()).path}/editions.json');
    try {
      final res = await _client
          .get(Uri.parse('$_api/edition?format=text&type=translation'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final list = [
          for (final e in json.decode(res.body)['data'] as List)
            TranslationEdition.fromJson(e as Map<String, dynamic>)
        ];
        await cache.parent.create(recursive: true);
        await cache.writeAsString(json.encode([for (final e in list) e.toJson()]));
        return list;
      }
    } catch (_) {/* hors ligne : on utilise le cache */}
    if (await cache.exists()) {
      return [
        for (final e in json.decode(await cache.readAsString()) as List)
          TranslationEdition.fromJson(e as Map<String, dynamic>)
      ];
    }
    return const [defaultEdition];
  }

  /// Télécharge une édition complète (texte arabe ou traduction).
  /// [onProgress] reçoit le nombre d'octets reçus.
  Future<void> download(String id, {void Function(int bytes)? onProgress}) async {
    if (_isExtra(id)) return _downloadExtra(id, onProgress: onProgress);
    final request = http.Request('GET', Uri.parse('$_api/quran/$id'));
    final response = await _client.send(request).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw TranslationException('Le serveur a répondu ${response.statusCode}.');
    }
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
      bytes.addAll(chunk);
      onProgress?.call(bytes.length);
    }

    final surahs = json.decode(utf8.decode(bytes))['data']['surahs'] as List;
    final texts = <String>[];
    for (final s in surahs) {
      final surahNumber = s['number'] as int;
      for (final a in s['ayahs'] as List) {
        var text = (a['text'] as String).replaceAll('﻿', '').trim();
        // Par prudence : pas de balises HTML dans la translittération.
        if (id == transliterationEdition) text = text.replaceAll(RegExp(r'<[^>]+>'), '');
        // Le texte arabe d'alquran.cloud fait précéder le 1er verset de chaque
        // sourate de la basmala (sauf Al-Fatiha, où elle est le verset 1, et
        // At-Tawba) : elle est affichée à part, on la retire ici.
        if (id == arabicEdition && surahNumber > 1 && a['numberInSurah'] == 1 &&
            text.startsWith('بِسْمِ')) {
          final words = text.split(RegExp(r'\s+'));
          text = words.length > 4 ? words.sublist(4).join(' ') : text;
        }
        texts.add(text);
      }
    }
    if (texts.length != _totalAyahs) {
      throw TranslationException('Données incomplètes (${texts.length} versets).');
    }

    final file = await _file(id);
    await file.parent.create(recursive: true);
    await file.writeAsString(json.encode(texts));
    _memory[id] = texts;
  }

  Future<void> _downloadExtra(String id, {void Function(int bytes)? onProgress}) async {
    final response = await _client
        .send(http.Request('GET', Uri.parse('$_extraBase$id.json')))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw TranslationException('Le serveur a répondu ${response.statusCode}.');
    }
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
      bytes.addAll(chunk);
      onProgress?.call(bytes.length);
    }
    final texts = (json.decode(utf8.decode(bytes)) as List).cast<String>();
    if (texts.length != _totalAyahs) {
      throw TranslationException('Données incomplètes (${texts.length} versets).');
    }
    final file = await _file(id);
    await file.parent.create(recursive: true);
    await file.writeAsString(json.encode(texts));
    _memory[id] = texts;
  }

  /// Textes d'une édition déjà téléchargée (index 0 = verset 1).
  Future<List<String>> load(String id) async {
    final cached = _memory[id];
    if (cached != null) return cached;
    final file = await _file(id);
    if (!await file.exists()) {
      throw TranslationException('Édition $id non téléchargée.');
    }
    final texts = (json.decode(await file.readAsString()) as List).cast<String>();
    _memory[id] = texts;
    return texts;
  }
}
