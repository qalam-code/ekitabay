import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';

/// Explication abrégée d'un verset (Abrégé de l'explication du Noble Coran).
class MukhtasarVerse {
  const MukhtasarVerse(this.ayah, this.arabic, this.explanation, this.footnotes);
  final int ayah;
  final String arabic;
  final String explanation;
  final String footnotes;
}

/// QuranEnc.com : « Abrégé de l'explication du Noble Coran » en français
/// (verset par verset) et objectifs de chaque sourate. Contenu repris sans
/// modification, source citée ; gardé sur le téléphone après la 1re lecture.
class QuranEncRepository {
  QuranEncRepository._();
  static final instance = QuranEncRepository._();

  static const key = 'french_mokhtasar';
  static const sourceLabel = 'QuranEnc.com — Abrégé de l\'explication du Noble Coran (français)';

  Future<File> _file(String name) async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/quranenc');
    if (!await d.exists()) await d.create(recursive: true);
    return File('${d.path}/$name');
  }

  Future<String> _get(String url, String cacheName) async {
    final file = await _file(cacheName);
    if (await file.exists()) {
      try {
        return await file.readAsString();
      } catch (_) {}
    }
    final client = createHttpClient();
    try {
      final res = await client.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw HttpException('QuranEnc indisponible (${res.statusCode})');
      final body = utf8.decode(res.bodyBytes);
      await file.writeAsString(body);
      return body;
    } finally {
      client.close();
    }
  }

  /// Explication abrégée de chaque verset de la sourate [surah].
  Future<List<MukhtasarVerse>> surah(int surah) async {
    final body = await _get('https://quranenc.com/api/v1/translation/sura/$key/$surah', '${key}_$surah.json');
    final data = json.decode(body);
    final list = data is Map ? data['result'] : null;
    if (list is! List || list.isEmpty) throw const FormatException('réponse vide');
    return [
      for (final v in list)
        if (v is Map)
          MukhtasarVerse(
            int.tryParse('${v['aya']}') ?? 0,
            '${v['arabic_text'] ?? ''}'.trim(),
            '${v['translation'] ?? ''}'.trim(),
            v['footnotes'] == null ? '' : '${v['footnotes']}'.trim(),
          ),
    ];
  }

  /// « Parmi les objectifs de la sourate » (texte français), lu sur la page
  /// de la sourate. Null si la page ne le donne pas.
  Future<String?> objectives(int surah) async {
    final cache = await _file('objectifs_$surah.txt');
    if (await cache.exists()) {
      final t = (await cache.readAsString()).trim();
      return t.isEmpty ? null : t;
    }
    final html = await _get('https://quranenc.com/fr/browse/$key/$surah', 'page_$surah.html');
    final text = _objectivesFrom(html);
    await cache.writeAsString(text ?? '');
    return text;
  }

  static String? _objectivesFrom(String html) {
    var s = html
        .replaceAll(RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<br\s*/?>|</(p|div|h\d|li|span)>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ');
    s = s
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', '\'')
        .replaceAll('&#39;', '\'')
        .replaceAll('&rsquo;', '’')
        .replaceAll('&laquo;', '«')
        .replaceAll('&raquo;', '»')
        .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m[1]!)));
    final i = s.toLowerCase().indexOf('objectifs de la sourate');
    if (i < 0) return null;
    final lines = s
        .substring(i)
        .split('\n')
        .skip(1)
        .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
        .where((l) => l.isNotEmpty)
        .take(6);
    bool arabic(String l) {
      final letters = l.runes.where((r) => r > 64).length;
      final ar = l.runes.where((r) => r >= 0x0600 && r <= 0x06FF).length;
      return letters > 0 && ar > letters / 2;
    }

    for (final l in lines) {
      if (arabic(l) || l == ':' || l.length < 12) continue;
      // première ligne française : l'objectif
      return l.length > 600 ? '${l.substring(0, 600)}…' : l;
    }
    return null;
  }
}
