import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';

/// Texte coranique annoté pour le tajwid (édition « quran-tajweed »
/// d'alquran.cloud). Chaque verset ou sourate consulté est gardé :
///   <support>/tajwid/<sourate>_<verset>.txt et <support>/tajwid/s<sourate>.json
class TajwidRepository {
  TajwidRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  static const _api = 'https://api.alquran.cloud/v1';

  Future<Directory> _dir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/tajwid');
    await dir.create(recursive: true);
    return dir;
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final res = await _client.get(Uri.parse('$_api/$path')).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
    return json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// Texte balisé d'un verset.
  Future<String> ayah(int surah, int ayah) async {
    final file = File('${(await _dir()).path}/${surah}_$ayah.txt');
    if (await file.exists()) return file.readAsString();
    final data = await _get('ayah/$surah:$ayah/quran-tajweed');
    final text = (data['data']['text'] as String).replaceAll('﻿', '').trim();
    await file.writeAsString(text);
    return text;
  }

  /// Textes balisés de tous les versets d'une sourate.
  Future<List<String>> surah(int surah) async {
    final file = File('${(await _dir()).path}/s$surah.json');
    if (await file.exists()) {
      return (json.decode(await file.readAsString()) as List).cast<String>();
    }
    final data = await _get('surah/$surah/quran-tajweed');
    final texts = [
      for (final a in data['data']['ayahs'] as List)
        ((a['text'] ?? '') as String).replaceAll('﻿', '').trim()
    ];
    await file.writeAsString(json.encode(texts));
    return texts;
  }
}
