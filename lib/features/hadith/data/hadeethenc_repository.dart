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

  /// Hadith expliqué du jour : un thème différent chaque jour, puis un hadith
  /// de ce thème. Le même toute la journée.
  Future<HecItem?> ofTheDay() async {
    final roots = (await categories()).where((c) => c.parentId == null && c.count > 0).toList();
    if (roots.isEmpty) return null;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day).difference(DateTime(2024)).inDays;
    final cat = roots[day % roots.length];
    final first = await list(cat.id, 1);
    if (first.items.isEmpty) return null;
    return first.items[(day ~/ roots.length) % first.items.length];
  }
}
