import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/http_client.dart';

/// Catégorie de l'Encyclopédie des hadiths (thème d'un parcours).
class HecCategory {
  const HecCategory(this.id, this.title, this.count, this.parentId);
  final String id;
  final String title;
  final int count;
  final String? parentId;

  factory HecCategory.fromJson(Map<String, dynamic> j) => HecCategory(
        '${j['id']}',
        '${j['title'] ?? ''}',
        int.tryParse('${j['hadeeths_count']}') ?? 0,
        j['parent_id'] == null ? null : '${j['parent_id']}',
      );
}

/// Hadith d'une liste (titre seulement).
class HecItem {
  const HecItem(this.id, this.title);
  final String id;
  final String title;
}

/// Page d'une liste de hadiths.
class HecPage {
  const HecPage(this.items, this.lastPage, this.total);
  final List<HecItem> items;
  final int lastPage;
  final int total;
}

/// Mot difficile et son sens.
class HecWord {
  const HecWord(this.word, this.meaning);
  final String word;
  final String meaning;
}

/// Un hadith expliqué, tel que publié par HadeethEnc.com (sans modification).
class HecHadith {
  const HecHadith({
    required this.id,
    required this.title,
    required this.text,
    required this.arabic,
    required this.attribution,
    required this.grade,
    required this.explanation,
    required this.hints,
    required this.words,
    required this.intro,
  });

  final String id;
  final String title;
  final String text;
  final String arabic;
  final String attribution;
  final String grade;
  final String explanation;
  final List<String> hints;
  final List<HecWord> words;
  final String intro;

  factory HecHadith.fromJson(Map<String, dynamic> j) {
    List<String> strings(Object? v) => [
          if (v is List)
            for (final x in v)
              if ('$x'.trim().isNotEmpty) '$x'.trim(),
        ];
    List<HecWord> words(Object? v) => [
          if (v is List)
            for (final w in v)
              if (w is Map) HecWord('${w['word'] ?? ''}'.trim(), '${w['meaning'] ?? ''}'.trim()),
        ];
    return HecHadith(
      id: '${j['id']}',
      title: '${j['title'] ?? ''}'.trim(),
      text: '${j['hadeeth'] ?? ''}'.trim(),
      arabic: '${j['hadeeth_ar'] ?? ''}'.trim(),
      attribution: '${j['attribution'] ?? ''}'.trim(),
      grade: '${j['grade'] ?? ''}'.trim(),
      explanation: '${j['explanation'] ?? ''}'.trim(),
      hints: strings(j['hints']),
      words: words(j['words_meanings']),
      intro: '${j['hadeeth_intro'] ?? ''}'.trim(),
    );
  }
}

/// Encyclopédie des hadiths traduits (HadeethEnc.com) : hadiths authentiques
/// avec traduction, explication simple et enseignements. Contenu repris tel
/// quel (conditions de l'éditeur : aucune modification, source citée).
/// Chaque réponse est gardée sur le téléphone : relue hors ligne ensuite.
class HadeethEncRepository extends ChangeNotifier {
  HadeethEncRepository._();
  static final instance = HadeethEncRepository._();

  static const _api = 'https://hadeethenc.com/api/v1';
  static const language = 'fr';
  static const sourceLabel = 'HadeethEnc.com — Encyclopédie des hadiths traduits';
  static const _readKey = 'hec_read_v1';

  Set<String>? _read;

  Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/hadeethenc/$language');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Réponse JSON du chemin [path], depuis le téléphone si déjà reçue.
  Future<Object?> _get(String path, String cacheName, {bool refresh = false}) async {
    final file = File('${(await _dir()).path}/$cacheName.json');
    if (!refresh && await file.exists()) {
      try {
        return json.decode(await file.readAsString());
      } catch (_) {/* fichier abîmé : on retélécharge */}
    }
    final client = createHttpClient();
    try {
      final sep = path.contains('?') ? '&' : '?';
      final res = await client
          .get(Uri.parse('$_api$path${sep}language=$language'))
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) throw HttpException('HadeethEnc indisponible (${res.statusCode})');
      final body = utf8.decode(res.bodyBytes);
      final data = json.decode(body);
      await file.writeAsString(body);
      return data;
    } catch (e) {
      // Hors ligne : l'ancienne copie vaut mieux que rien.
      if (await file.exists()) {
        try {
          return json.decode(await file.readAsString());
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  /// Toutes les catégories (thèmes et sous-thèmes).
  Future<List<HecCategory>> categories() async {
    final data = await _get('/categories/list/', 'categories');
    return [
      if (data is List)
        for (final c in data)
          if (c is Map) HecCategory.fromJson(c.cast<String, dynamic>()),
    ];
  }

  /// Hadiths d'une catégorie, page par page.
  Future<HecPage> list(String categoryId, int page, {int perPage = 30}) async {
    final data = await _get('/hadeeths/list/?category_id=$categoryId&page=$page&per_page=$perPage',
        'list_${categoryId}_${page}_$perPage');
    final map = data is Map ? data.cast<String, dynamic>() : const <String, dynamic>{};
    final items = [
      if (map['data'] is List)
        for (final h in map['data'] as List)
          if (h is Map) HecItem('${h['id']}', '${h['title'] ?? ''}'.trim()),
    ];
    final meta = map['meta'] is Map ? (map['meta'] as Map) : const {};
    return HecPage(
      items,
      int.tryParse('${meta['last_page']}') ?? page,
      int.tryParse('${meta['total_items']}') ?? items.length,
    );
  }

  /// Un hadith expliqué.
  Future<HecHadith> hadith(String id) async {
    final data = await _get('/hadeeths/one/?id=$id', 'h_$id');
    if (data is! Map) throw const FormatException('réponse vide');
    return HecHadith.fromJson(data.cast<String, dynamic>());
  }

  // --- Suivi des parcours : hadiths étudiés, par thème -----------------------

  /// Thème -> hadiths étudiés (un hadith compte dans son thème et son sous-thème).
  Map<String, Set<String>>? _byCat;

  Future<Set<String>> _readSet() async {
    if (_read != null) return _read!;
    final prefs = await SharedPreferences.getInstance();
    _byCat = {};
    try {
      final raw = prefs.getString('${_readKey}_cat');
      if (raw != null) {
        (json.decode(raw) as Map).forEach((k, v) => _byCat!['$k'] = {for (final x in v as List) '$x'});
      }
    } catch (_) {}
    return _read = (prefs.getStringList(_readKey) ?? const []).toSet();
  }

  /// Hadiths étudiés (déjà chargés) : null avant le premier chargement.
  Set<String>? get readIds => _read;

  Future<void> load() async {
    await _readSet();
    notifyListeners();
  }

  /// Nombre de hadiths étudiés dans le thème [categoryId].
  int readIn(String categoryId) => _byCat?[categoryId]?.length ?? 0;

  int get totalRead => _read?.length ?? 0;

  Future<void> setRead(String id, bool read, {List<String> categoryIds = const []}) async {
    final s = await _readSet();
    if (read) {
      s.add(id);
      for (final c in categoryIds) {
        (_byCat![c] ??= {}).add(id);
      }
    } else {
      s.remove(id);
      for (final set in _byCat!.values) {
        set.remove(id);
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_readKey, s.toList());
    await prefs.setString(
        '${_readKey}_cat', json.encode({for (final e in _byCat!.entries) e.key: e.value.toList()}));
    notifyListeners();
  }

  // --- Hadith expliqué du jour ---------------------------------------------
  //
  // Un fichier préparé une fois pour toutes (workflow « Hadith du jour ») :
  // un hadith par jour, un thème différent chaque jour. Le jour est choisi
  // par la date : tous les téléphones affichent le même hadith le même jour,
  // hors ligne aussi une fois le fichier reçu.

  static const dailyUrl =
      'https://github.com/qalam-code/ekitabay/releases/download/hadith-daily/hadith-daily.json';
  List<HecDaily>? _daily;

  /// Fichier reçu pendant cette session (les notifications sont à refaire).
  bool downloadedNow = false;

  /// Numéro du jour (le même calcul que les notifications).
  static int dayIndex(DateTime d) => DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2024)).inDays;

  /// Les hadiths du jour, depuis le téléphone ; téléchargés une fois si besoin.
  Future<List<HecDaily>?> daily({bool download = true}) async {
    if (_daily != null) return _daily;
    final file = File('${(await getApplicationSupportDirectory()).path}/hadeethenc/hadith-daily.json');
    if (!await file.exists() || await file.length() < 1000) {
      if (!download) return null;
      final client = createHttpClient();
      try {
        final res = await client.get(Uri.parse(dailyUrl)).timeout(const Duration(seconds: 60));
        if (res.statusCode != 200) throw HttpException('Hadith du jour indisponible (${res.statusCode})');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(res.bodyBytes, flush: true);
        downloadedNow = true;
      } finally {
        client.close();
      }
    }
    final list = await compute(_decodeDaily, await file.readAsString());
    if (list.isEmpty) return null;
    return _daily = list;
  }

  static List<HecDaily> _decodeDaily(String body) {
    final doc = json.decode(body) as Map<String, dynamic>;
    return [
      for (final d in doc['days'] as List)
        if (d is Map && d['h'] is Map)
          HecDaily(
            '${d['theme_id']}',
            '${d['theme'] ?? ''}',
            (d['h'] as Map).cast<String, dynamic>(),
          ),
    ];
  }

  /// Le hadith du jour [day] : le même pour tous les utilisateurs.
  /// Il est aussi gardé comme hadith ordinaire, pour s'ouvrir hors ligne.
  Future<HecDaily?> dailyFor(DateTime day, {bool download = true}) async {
    final list = await daily(download: download);
    if (list == null || list.isEmpty) return null;
    final d = list[dayIndex(day) % list.length];
    try {
      final f = File('${(await _dir()).path}/h_${d.hadith.id}.json');
      if (!await f.exists()) await f.writeAsString(json.encode(d.raw));
    } catch (_) {}
    return d;
  }

  /// Hadith expliqué du jour, pour la page des parcours.
  Future<HecItem?> ofTheDay() async {
    final d = await dailyFor(DateTime.now());
    return d == null ? null : HecItem(d.hadith.id, d.hadith.title);
  }
}

/// Un jour du calendrier des hadiths : son thème et le hadith expliqué.
class HecDaily {
  HecDaily(this.themeId, this.theme, this.raw) : hadith = HecHadith.fromJson(raw);
  final String themeId;
  final String theme;
  final Map<String, dynamic> raw;
  final HecHadith hadith;
}
