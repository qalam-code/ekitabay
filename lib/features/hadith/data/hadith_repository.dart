import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';
import '../../../core/text/honorifics.dart';

/// Un hadith : numéro, texte arabe, traduction et jugements (grades).
class Hadith {
  const Hadith({
    required this.number,
    required this.section,
    required this.arabic,
    required this.translation,
    this.grades = const [],
  });

  /// Numéro dans le recueil (parfois décimal dans la source, ex. 2.1).
  final num number;
  final int section;
  final String arabic;
  final String translation;

  /// Jugements des spécialistes, ex. « Al-Albani : Sahih ».
  final List<String> grades;

  String get label => number == number.truncate() ? '${number.toInt()}' : '$number';
}

/// Un livre (chapitre) d'un recueil.
class HadithSection {
  const HadithSection({required this.number, required this.title, required this.count});
  final int number;
  final String title;
  final int count;
}

/// Un recueil chargé : livres et hadiths.
class HadithBook {
  const HadithBook({required this.sections, required this.hadiths});
  final List<HadithSection> sections;
  final List<Hadith> hadiths;
}

/// Un recueil proposé dans l'application.
class HadithCollection {
  const HadithCollection({
    required this.id,
    required this.title,
    required this.arabicTitle,
    required this.author,
    required this.size,
    required this.note,
    this.hasFrench = true,
    this.baseUrl,
    this.maintenance = false,
  });

  final String id; // identifiant de la source, ex. bukhari
  final String title;
  final String arabicTitle;
  final String author;
  final String size; // ordre de grandeur, pour prévenir avant le téléchargement
  final String note;
  final bool hasFrench;

  /// Adresse des éditions quand elles ne viennent pas de hadith-api
  /// (recueils préparés pour eKitabay, dossier content/hadith du dépôt).
  final String? baseUrl;

  /// Recueil affiché mais pas encore ouvrable (traduction en préparation).
  final bool maintenance;

  String get arabicEdition => 'ara-$id';
  String edition(String language) =>
      (language == 'fr' && hasFrench) || baseUrl != null ? 'fra-$id' : 'eng-$id';
}

class HadithException implements Exception {
  const HadithException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Recueils du projet libre « hadith-api » (github.com/fawazahmed0/hadith-api),
/// servis par jsDelivr. Chaque édition est téléchargée une fois puis gardée :
///   <support>/hadith_v2/<édition>.json
class HadithRepository {
  HadithRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  final Map<String, _Edition> _memory = {};

  static const _base = 'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions';

  /// Recueils préparés pour eKitabay (même format que hadith-api).
  static const ownBase = 'https://raw.githubusercontent.com/qalam-code/ekitabay/main/content/hadith';

  /// Les six livres (al-Kutub as-Sitta) dans l'ordre d'authenticité retenu
  /// par la majorité des savants du hadith, puis le Muwatta, puis des
  /// recueils courts pour débuter.
  static const sixBooks = <HadithCollection>[
    HadithCollection(
      id: 'bukhari',
      title: 'Sahih al-Bukhari',
      arabicTitle: 'صحيح البخاري',
      author: 'Muhammad ibn Isma\'il al-Bukhari (m. 256 H)',
      size: '≈ 7 500 hadiths',
      note: 'Le recueil le plus authentique après le Coran, selon l\'avis dominant.',
    ),
    HadithCollection(
      id: 'muslim',
      title: 'Sahih Muslim',
      arabicTitle: 'صحيح مسلم',
      author: 'Muslim ibn al-Hajjaj (m. 261 H)',
      size: '≈ 7 500 hadiths',
      note: 'Second des deux Sahih ; une minorité le place avant al-Bukhari.',
    ),
    HadithCollection(
      id: 'nasai',
      title: 'Sunan an-Nasa\'i',
      arabicTitle: 'سنن النسائي',
      author: 'Ahmad ibn Shu\'ayb an-Nasa\'i (m. 303 H)',
      size: '≈ 5 700 hadiths',
      note: 'Souvent tenu pour le plus rigoureux des quatre Sunan.',
    ),
    HadithCollection(
      id: 'abudawud',
      title: 'Sunan Abi Dawud',
      arabicTitle: 'سنن أبي داود',
      author: 'Abu Dawud as-Sijistani (m. 275 H)',
      size: '≈ 5 300 hadiths',
      note: 'Référence pour les hadiths des règles (ahkam).',
    ),
    HadithCollection(
      id: 'tirmidhi',
      title: 'Jami\' at-Tirmidhi',
      arabicTitle: 'جامع الترمذي',
      author: 'Muhammad ibn \'Isa at-Tirmidhi (m. 279 H)',
      size: '≈ 4 000 hadiths',
      note: 'Juge lui-même chaque hadith. Pas de traduction française : anglais.',
      hasFrench: false,
    ),
    HadithCollection(
      id: 'ibnmajah',
      title: 'Sunan Ibn Majah',
      arabicTitle: 'سنن ابن ماجه',
      author: 'Ibn Majah al-Qazwini (m. 273 H)',
      size: '≈ 4 300 hadiths',
      note: 'Sixième livre ; contient davantage de hadiths faibles.',
    ),
  ];

  /// Recueils courts pour commencer, proposés en tête de la bibliothèque.
  static const starters = <HadithCollection>[
    HadithCollection(
      id: 'nawawi',
      title: 'Les 40 hadiths de Nawawi',
      arabicTitle: 'الأربعون النووية',
      author: 'Yahya ibn Sharaf an-Nawawi (m. 676 H)',
      size: '42 hadiths',
      note: 'Recueil court des fondements de la religion, idéal pour mémoriser.',
    ),
    HadithCollection(
      id: 'qudsi',
      title: '40 hadiths qudsi',
      arabicTitle: 'الأحاديث القدسية',
      author: 'Compilation',
      size: '40 hadiths',
      note: 'Paroles d\'Allah rapportées par le Prophète ﷺ.',
    ),
    HadithCollection(
      id: 'hifz100',
      title: '100 hadiths à mémoriser',
      arabicTitle: '١٠٠ حديث للحفظ',
      author: 'Shuʿbat Tawʿiyat al-Jāliyāt d\'az-Zulfī (1re partie)',
      size: '100 hadiths',
      note: 'Hadiths courts d\'al-Bukhārī et de Muslim, choisis pour être appris par cœur.',
      baseUrl: ownBase,
      maintenance: true,
    ),
  ];

  static const others = <HadithCollection>[
    HadithCollection(
      id: 'malik',
      title: 'Al-Muwatta de Malik',
      arabicTitle: 'موطأ مالك',
      author: 'Malik ibn Anas (m. 179 H)',
      size: '≈ 1 900 hadiths',
      note: 'Le plus ancien grand recueil ; très estimé, il ne fait pas partie des six livres.',
    ),
  ];

  static const all = [...starters, ...sixBooks, ...others];

  static HadithCollection byId(String id) =>
      all.firstWhere((c) => c.id == id, orElse: () => starters.first);

  Future<File> _file(String edition) async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/hadith_v2/$edition.json');
  }

  Future<bool> isDownloaded(HadithCollection c, String language) async =>
      await (await _file(c.arabicEdition)).exists() &&
      await (await _file(c.edition(language))).exists();

  /// Télécharge une édition et n'en garde que l'utile (textes, livres, jugements).
  Future<void> _download(String edition, String base, void Function(int bytes)? onProgress) async {
    final req = http.Request('GET', Uri.parse('$base/$edition.min.json'));
    final res = await _client.send(req).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw HadithException('Le serveur a répondu ${res.statusCode}.');
    }
    final bytes = <int>[];
    await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
      bytes.addAll(chunk);
      onProgress?.call(bytes.length);
    }
    final compact = await compute(_compact, utf8.decode(bytes));
    final file = await _file(edition);
    await file.parent.create(recursive: true);
    await file.writeAsString(compact);
  }

  Future<_Edition> _load(String edition, String base, void Function(int bytes)? onProgress) async {
    final cached = _memory[edition];
    if (cached != null) return cached;
    final file = await _file(edition);
    if (!await file.exists()) await _download(edition, base, onProgress);
    final parsed = await compute(_parse, await (await _file(edition)).readAsString());
    _memory[edition] = parsed;
    return parsed;
  }

  /// Le recueil, texte arabe et traduction réunis par numéro de hadith.
  Future<HadithBook> book(HadithCollection c, String language,
      {void Function(int bytes)? onProgress}) async {
    final base = c.baseUrl ?? _base;
    final arabic = await _load(c.arabicEdition, base, onProgress);
    final tr = await _load(c.edition(language), base, onProgress);
    final hadiths = <Hadith>[
      for (final h in arabic.hadiths)
        Hadith(
          number: h.number,
          section: h.section,
          arabic: _clean(h.text),
          translation: _clean(tr.byNumber[h.number]?.text ?? ''),
          grades: h.grades.isNotEmpty ? h.grades : (tr.byNumber[h.number]?.grades ?? const []),
        ),
    ];
    final counts = <int, int>{};
    for (final h in hadiths) {
      counts[h.section] = (counts[h.section] ?? 0) + 1;
    }
    final sections = <HadithSection>[
      for (final s in counts.keys.toList()..sort())
        HadithSection(
          number: s,
          title: (tr.sections[s]?.isNotEmpty ?? false)
              ? tr.sections[s]!
              : (arabic.sections[s]?.isNotEmpty ?? false)
                  ? arabic.sections[s]!
                  : 'Livre $s',
          count: counts[s]!,
        ),
    ];
    return HadithBook(sections: sections, hadiths: hadiths);
  }
}

// --- format compact gardé sur l'appareil ---

class _Entry {
  const _Entry(this.number, this.section, this.text, this.grades);
  final num number;
  final int section;
  final String text;
  final List<String> grades;
}

class _Edition {
  _Edition(this.hadiths, this.sections)
      : byNumber = {for (final h in hadiths) h.number: h};
  final List<_Entry> hadiths;
  final Map<int, String> sections;
  final Map<num, _Entry> byNumber;
}

/// Réduit le JSON de la source : {s: {n: titre}, h: [[num, livre, texte, [jugements]]]}.
/// Certains recueils contiennent des balises HTML (« <br/> »…) : retours à la
/// ligne pour <br>, le reste est retiré (texte, notifications, images partagées).
String _clean(String t) {
  if (!t.contains('<')) return fixHonorifics(t);
  return fixHonorifics(t
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim());
}

String _compact(String body) {
  final data = json.decode(body) as Map<String, dynamic>;
  final meta = (data['metadata'] ?? const {}) as Map<String, dynamic>;
  final sections = <String, String>{};
  (meta['sections'] as Map<String, dynamic>? ?? const {}).forEach((k, v) {
    if (v is String && v.trim().isNotEmpty) sections[k] = v.trim();
  });
  final out = <List<Object>>[];
  for (final h in (data['hadiths'] as List)) {
    final m = h as Map<String, dynamic>;
    final text = ((m['text'] ?? '') as String).trim();
    if (text.isEmpty) continue;
    final ref = (m['reference'] as Map<String, dynamic>?) ?? const {};
    final grades = [
      for (final g in (m['grades'] as List? ?? const []))
        if (g is Map && g['grade'] != null) '${g['name'] ?? ''} : ${g['grade']}'.trim()
    ];
    out.add([m['hadithnumber'] as num, (ref['book'] as num?)?.toInt() ?? 0, text, grades]);
  }
  return json.encode({'s': sections, 'h': out});
}

_Edition _parse(String body) {
  final data = json.decode(body) as Map<String, dynamic>;
  final sections = <int, String>{};
  (data['s'] as Map<String, dynamic>).forEach((k, v) {
    final n = int.tryParse(k);
    if (n != null) sections[n] = v as String;
  });
  final list = <_Entry>[
    for (final e in data['h'] as List)
      _Entry(e[0] as num, (e[1] as num).toInt(), e[2] as String, (e[3] as List).cast<String>()),
  ]..sort((a, b) => a.number.compareTo(b.number));
  return _Edition(list, sections);
}
