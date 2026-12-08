import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';
import '../../../core/text/honorifics.dart';

/// Langue d'un texte du module Usul.
enum UsulLang { ar, fr }

/// Où trouver un texte dans une langue, et à qui il revient.
class UsulSource {
  const UsulSource({required this.url, required this.credit, required this.format});

  final String url;
  final String credit;
  final UsulFormat format;
}

enum UsulFormat {
  /// Texte arabe au format OpenITI (mARkdown) : « ### » titres, « # » paragraphes.
  openiti,

  /// Page HTML d'IslamHouse.com : <h1..h6 id="pN"> et <p id="pN">.
  islamhouse,

  /// Fichier Word (.docx) d'IslamHouse.com : styles « Heading1 », « Heading2 »…
  docx,
}

/// Une épître (matn) du module Usul.
class UsulText {
  const UsulText({
    required this.id,
    required this.title,
    required this.arabicTitle,
    required this.author,
    required this.note,
    required this.arabic,
    this.french,
    this.frenchNote,
    this.maintenance = false,
  });

  final String id;
  final String title;
  final String arabicTitle;
  final String author;
  final String note;

  /// Texte arabe ; null pour un livre disponible seulement en français
  /// (bibliothèque du module Fiqh).
  final UsulSource? arabic;
  final UsulSource? french;

  /// Affiché quand la traduction française n'est pas (encore) disponible.
  final String? frenchNote;

  /// Texte temporairement fermé (en attente d'une traduction française).
  final bool maintenance;

  UsulSource? source(UsulLang lang) => lang == UsulLang.ar ? arabic : french;
  bool has(UsulLang lang) => source(lang) != null;
}

/// Un chapitre : un titre et ses paragraphes. Un paragraphe qui commence par
/// [UsulSection.subheading] est un intertitre.
class UsulSection {
  const UsulSection({required this.title, required this.paragraphs});

  static const subheading = '␟';

  final String title;
  final List<String> paragraphs;

  static bool isSubheading(String p) => p.startsWith(subheading);
  static String text(String p) => isSubheading(p) ? p.substring(1) : p;
}

const _openiti = 'https://raw.githubusercontent.com/OpenITI/';
const _openitiCredit = 'Texte arabe : projet OpenITI (licence CC BY-NC-SA 4.0).';
const _islamhouseCredit = 'Traduction française : IslamHouse.com, bureau de prêche de Rabwah '
    '(Riyad). Diffusion gratuite autorisée sans modification du texte.';

/// Les conditions de la prière : aussi dans la bibliothèque du module Fiqh.
const shurutSalat = UsulText(
  id: 'shurut',
  title: 'Les conditions de la prière, ses piliers et ses obligations',
  arabicTitle: 'شروط الصلاة وأركانها وواجباتها',
  author: 'Muḥammad ibn ʿAbd al-Wahhāb (m. 1206 H)',
  note: 'Les neuf conditions, les quatorze piliers et les huit obligations de la prière.',
  arabic: UsulSource(
    url: '${_openiti}1225AH/master/data/1206IbnCabdWahhab/1206IbnCabdWahhab.ShurutSalat/'
        '1206IbnCabdWahhab.ShurutSalat.Shamela0011266-ara1',
    credit: _openitiCredit,
    format: UsulFormat.openiti,
  ),
  french: UsulSource(
    url: 'https://d1.islamhouse.com/data/fr/ih_books/single/fr-les-conditions-de-la-priere.docx',
    credit: '$_islamhouseCredit Édition revue par Saʿīd ibn ʿAlī ibn Wahf al-Qaḥṭānī.',
    format: UsulFormat.docx,
  ),
);

/// Les textes, dans l'ordre d'étude.
const usulTexts = <UsulText>[
  UsulText(
    id: 'thalatha',
    title: 'Les trois fondements',
    arabicTitle: 'ثلاثة الأصول وأدلتها',
    author: 'Muḥammad ibn ʿAbd al-Wahhāb (m. 1206 H)',
    note: 'Connaître son Seigneur, sa religion et son Prophète ﷺ : '
        'les trois questions de la tombe, avec leurs preuves.',
    arabic: UsulSource(
      url: '${_openiti}1225AH/master/data/1206IbnCabdWahhab/1206IbnCabdWahhab.ThalathatUsul/'
          '1206IbnCabdWahhab.ThalathatUsul.Shamela0011126-ara1',
      credit: _openitiCredit,
      format: UsulFormat.openiti,
    ),
    french: UsulSource(
      url: 'https://d1.islamhouse.com/data/fr/ih_books/single/fr-trois-fondements-et-leurs-preuves.docx',
      credit: _islamhouseCredit,
      format: UsulFormat.docx,
    ),
  ),
  UsulText(
    id: 'sunna',
    title: 'Les fondements de la Sunna',
    arabicTitle: 'أصول السنة',
    author: 'L\'imam Aḥmad ibn Ḥanbal (m. 241 H)',
    note: 'La croyance des gens de la Sunna, rapportée par ʿAbdūs ibn Mālik al-ʿAṭṭār.',
    arabic: UsulSource(
      url: '${_openiti}0250AH/master/data/0241IbnHanbal/0241IbnHanbal.UsulSunna/'
          '0241IbnHanbal.UsulSunna.JK000354-ara1',
      credit: _openitiCredit,
      format: UsulFormat.openiti,
    ),
    frenchNote: 'Aucune traduction française libre de diffusion n\'a encore été trouvée.',
    // En attente d'une traduction française autorisée.
    maintenance: true,
  ),
  UsulText(
    id: 'qawaid',
    title: 'Les quatre règles',
    arabicTitle: 'القواعد الأربع',
    author: 'Muḥammad ibn ʿAbd al-Wahhāb (m. 1206 H)',
    note: 'Quatre règles pour distinguer le monothéisme de l\'association.',
    arabic: UsulSource(
      url: '${_openiti}1225AH/master/data/1206IbnCabdWahhab/1206IbnCabdWahhab.QawacidArbaca/'
          '1206IbnCabdWahhab.QawacidArbaca.Shamela0008524-ara1',
      credit: _openitiCredit,
      format: UsulFormat.openiti,
    ),
    french: UsulSource(
      url: 'https://islamhouse.com/read/fr/2830402',
      credit: _islamhouseCredit,
      format: UsulFormat.islamhouse,
    ),
  ),
  shurutSalat,
  UsulText(
    id: 'tawhid',
    title: 'Le livre du monothéisme',
    arabicTitle: 'كتاب التوحيد',
    author: 'Muḥammad ibn ʿAbd al-Wahhāb (m. 1206 H)',
    note: 'Le droit d\'Allah sur Ses serviteurs, en 66 chapitres de versets et de hadiths.',
    arabic: UsulSource(
      url: '${_openiti}1225AH/master/data/1206IbnCabdWahhab/1206IbnCabdWahhab.Tawhid/'
          '1206IbnCabdWahhab.Tawhid.Shamela0011318-ara1',
      credit: _openitiCredit,
      format: UsulFormat.openiti,
    ),
    french: UsulSource(
      url: 'https://islamhouse.com/fr/books/233039/',
      credit: _islamhouseCredit,
      format: UsulFormat.islamhouse,
    ),
  ),
  UsulText(
    id: 'kashf',
    title: 'Le dévoilement des ambiguïtés',
    arabicTitle: 'كشف الشبهات',
    author: 'Muḥammad ibn ʿAbd al-Wahhāb (m. 1206 H)',
    note: 'Les ambiguïtés avancées pour justifier l\'association, et leur réfutation '
        'par le Coran : le monothéisme d\'adoration et celui de seigneurie.',
    arabic: UsulSource(
      url: '${_openiti}1225AH/master/data/1206IbnCabdWahhab/1206IbnCabdWahhab.KashfShubuhat/'
          '1206IbnCabdWahhab.KashfShubuhat.Shamela0030850-ara1',
      credit: _openitiCredit,
      format: UsulFormat.openiti,
    ),
    frenchNote: 'Aucune traduction française libre de diffusion n\'a encore été trouvée. '
        'En français, lisez « La réalité de l\'unicité et la clarification des ambiguïtés » '
        'd\'al-Fawzān, juste après dans la liste : il traite du même sujet.',
  ),
  UsulText(
    id: 'fawzan-unicite',
    title: 'La réalité de l\'unicité et la clarification des ambiguïtés',
    arabicTitle: 'حقيقة التوحيد وكشف الشبهات',
    author: 'Ṣāliḥ ibn Fawzān al-Fawzān',
    note: 'L\'unicité et ses catégories, les formes d\'association, puis la réponse '
        'aux ambiguïtés des polythéistes. Traduit par Sofian Abu ʿAbdillah.',
    arabic: null,
    french: UsulSource(
      url: 'https://islamhouse.com/read/fr/478766',
      credit: _islamhouseCredit,
      format: UsulFormat.islamhouse,
    ),
  ),
  UsulText(
    id: 'wasitiyya',
    title: 'La croyance médiane',
    arabicTitle: 'العقيدة الواسطية',
    author: 'Ibn Taymiyya (m. 728 H)',
    note: 'La croyance des gens de la Sunna sur les noms et attributs d\'Allah, '
        'la foi et le Jour dernier.',
    arabic: UsulSource(
      url: '${_openiti}0750AH/master/data/0728IbnTaymiyya/0728IbnTaymiyya.CaqidaWasitiyya/'
          '0728IbnTaymiyya.CaqidaWasitiyya.Shamela0022665-ara1',
      credit: _openitiCredit,
      format: UsulFormat.openiti,
    ),
    frenchNote: 'Aucune traduction française libre de diffusion n\'a encore été trouvée.',
    // En attente d'une traduction française autorisée.
    maintenance: true,
  ),
];

/// Télécharge un texte la première fois, le découpe en chapitres et le garde :
///   <support>/usul/<id>-<langue>.json
class UsulRepository {
  UsulRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  final Map<String, List<UsulSection>> _memory = {};

  Future<File> _file(UsulText text, UsulLang lang) async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/usul/${text.id}-${lang.name}.json');
  }

  Future<bool> isDownloaded(UsulText text, UsulLang lang) async =>
      _memory.containsKey('${text.id}-${lang.name}') || await (await _file(text, lang)).exists();

  Future<List<UsulSection>> sections(
    UsulText text,
    UsulLang lang, {
    void Function(int bytes)? onProgress,
  }) async {
    final key = '${text.id}-${lang.name}';
    final cached = _memory[key];
    if (cached != null) return cached;
    final source = text.source(lang);
    if (source == null) throw Exception('Ce texte n\'est pas disponible dans cette langue.');

    final file = await _file(text, lang);
    if (!await file.exists()) {
      final res = await _client
          .send(http.Request('GET', Uri.parse(source.url)))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
      final bytes = <int>[];
      await for (final chunk in res.stream.timeout(const Duration(seconds: 90))) {
        bytes.addAll(chunk);
        onProgress?.call(bytes.length);
      }
      final parsed = switch (source.format) {
        UsulFormat.openiti => await compute(parseOpenIti, utf8.decode(bytes, allowMalformed: true)),
        UsulFormat.islamhouse =>
          await compute(parseIslamHouse, utf8.decode(bytes, allowMalformed: true)),
        UsulFormat.docx => await compute(parseDocx, Uint8List.fromList(bytes)),
      };
      if (parsed == '[]') throw Exception('Le texte reçu est vide ou illisible.');
      await file.parent.create(recursive: true);
      await file.writeAsString(parsed);
    }
    final list = await compute(_decode, await file.readAsString());
    _memory[key] = list;
    return list;
  }

  /// Supprime tous les textes gardés sur l'appareil.
  Future<void> clear() async {
    _memory.clear();
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/usul');
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}

// ---------------------------------------------------------------------------
// Découpage
// ---------------------------------------------------------------------------

class _Token {
  _Token(this.text, {this.level = 0});
  String text;

  /// 0 = paragraphe ; sinon niveau du titre (1 = le plus haut).
  final int level;
  bool get isHeading => level > 0;
}

/// Texte OpenITI : « ### | titre », « # paragraphe », « ~~ suite ».
/// Les repères de page (PageV01P002), de jalon (ms3) et les numéros de note
/// sont retirés ; les accolades des versets deviennent ﴿ ﴾.
@visibleForTesting
String parseOpenIti(String text) {
  final start = text.indexOf('#META#Header#End#');
  final body = start >= 0 ? text.substring(start + 17) : text;
  final noise = RegExp(r'PageV\d+P\d+|ms\d+|@Q[BE]@|#META#Header#End#');
  final tokens = <_Token>[];
  StringBuffer? para;

  void closePara() {
    if (para != null) {
      final t = _cleanArabic(para.toString());
      if (t.isNotEmpty && !_editorialLine(t)) tokens.add(_Token(t));
    }
    para = null;
  }

  for (var line in const LineSplitter().convert(body)) {
    line = line.replaceAll(noise, ' ');
    if (line.startsWith('###')) {
      closePara();
      final t = _cleanArabic(line.replaceFirst(RegExp(r'^#+\s*[|$]*'), '').replaceAll('|', ' '))
          .replaceAll(RegExp(r'[\[\]]'), '')
          .trim();
      if (t.isEmpty) continue;
      // Titre coupé sur deux lignes (« [8 » puis « - في إثبات … »).
      if (tokens.isNotEmpty && tokens.last.isHeading && tokens.last.text.length < 4) {
        tokens.last.text = '${tokens.last.text}$t';
      } else {
        tokens.add(_Token(t, level: 1));
      }
    } else if (line.startsWith('# ')) {
      closePara();
      para = StringBuffer(line.substring(2).replaceAll('|', ' '));
    } else if (line.startsWith('#')) {
      closePara();
    } else if (line.startsWith('~~')) {
      para?.write(' ${line.substring(2).replaceAll('|', ' ')}');
    }
  }
  closePara();

  // Un titre qui finit par « : » se poursuit dans le paragraphe court qui suit
  // (« الباب الأول: » + « الإيمان بالله تعالى »).
  // Un numéro seul (« 1- ») est rattaché au paragraphe qui suit.
  for (var i = 0; i < tokens.length - 1; i++) {
    final t = tokens[i];
    final next = tokens[i + 1];
    if (t.isHeading &&
        t.text.endsWith(':') &&
        RegExp('الباب|الفصل').hasMatch(t.text) &&
        !next.isHeading &&
        next.text.length < 80) {
      t.text = '${t.text} ${next.text}';
      tokens.removeAt(i + 1);
    } else if (t.isHeading && RegExp(r'^\d+\s*-$').hasMatch(t.text) && !next.isHeading) {
      tokens[i] = _Token('${t.text} ${next.text}');
      tokens.removeAt(i + 1);
    }
  }
  // Chapitres « باب … » écrits comme de simples paragraphes (Kitāb at-Tawḥīd).
  for (var i = 0; i < tokens.length; i++) {
    final t = tokens[i];
    if (!t.isHeading && t.text.startsWith('باب ') && t.text.length < 140) {
      tokens[i] = _Token(t.text, level: 1);
    }
  }
  // Beaucoup de titres (éditions annotées) : seuls « الباب », l'introduction et
  // la conclusion ouvrent un chapitre ; les autres deviennent des intertitres.
  final headings = tokens.where((t) => t.isHeading).length;
  if (headings > 30) {
    final major = RegExp(r'الباب|مقدمة|خاتمة|^باب ');
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (t.isHeading && !major.hasMatch(t.text)) tokens[i] = _Token(t.text, level: 2);
    }
  }
  return _encode(_build(tokens, majorLevel: 1));
}

/// Page IslamHouse : titres <h1>…<h6> et paragraphes <p> numérotés (id="pN").
@visibleForTesting
String parseIslamHouse(String html) {
  final re = RegExp(r'<(h[1-6]|p)\b[^>]*\bid="p\d+"[^>]*>([\s\S]*?)</\1>');
  final tokens = <_Token>[];
  for (final m in re.allMatches(html)) {
    final tag = m.group(1)!;
    final t = _decodeHtml(m.group(2)!);
    if (t.isEmpty) continue;
    tokens.add(_Token(t, level: tag == 'p' ? 0 : int.parse(tag.substring(1))));
  }
  return _encode(_build(tokens, majorLevel: _majorLevel(tokens)));
}

/// Fichier Word : chaque <w:p> est un paragraphe ; les styles « Heading1 »,
/// « Heading2 »… (ou un niveau de plan) en font des titres. La table des
/// matières (renvois de page) et les lignes sans lettres latines (couverture
/// arabe, points isolés) sont ignorées. Les appels de notes ne sont pas du
/// texte : ils disparaissent d'eux-mêmes.
@visibleForTesting
String parseDocx(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final entry = archive.findFile('word/document.xml');
  final data = entry?.readBytes();
  if (data == null) return '[]';
  final xml = utf8.decode(data, allowMalformed: true);

  final paragraph = RegExp(r'<w:p[ >][\s\S]*?</w:p>');
  final style = RegExp(r'<w:pStyle w:val="([^"]+)"');
  final outline = RegExp(r'<w:outlineLvl w:val="(\d)"');
  final run = RegExp(r'<w:t(?: [^>]*)?>([^<]*)</w:t>|<w:tab/>');
  final latin = RegExp(r'[A-Za-zÀ-ÿ]');
  final tokens = <_Token>[];

  for (final m in paragraph.allMatches(xml)) {
    final p = m.group(0)!;
    if (p.contains('PAGEREF') || p.contains('w:anchor="_Toc')) continue; // table des matières
    final text = _decodeHtml(run.allMatches(p).map((r) => r.group(1) ?? ' ').join());
    if (text.isEmpty || !latin.hasMatch(text)) continue;
    final s = style.firstMatch(p)?.group(1) ?? '';
    if (s.startsWith('TOC')) continue;
    var level = 0;
    final heading = RegExp(r'^(?:Heading|Titre|heading)\s?(\d)$').firstMatch(s);
    if (heading != null) {
      level = int.parse(heading.group(1)!);
    } else if (outline.firstMatch(p) case final o?) {
      level = int.parse(o.group(1)!) + 1;
    }
    tokens.add(_Token(text, level: level));
  }
  return _encode(_build(tokens, majorLevel: _majorLevel(tokens)));
}

/// Niveau des chapitres : le plus haut niveau employé au moins deux fois
/// (un titre unique de plus haut niveau est le titre du livre).
int _majorLevel(List<_Token> tokens) {
  final counts = <int, int>{};
  for (final t in tokens.where((t) => t.isHeading)) {
    counts[t.level] = (counts[t.level] ?? 0) + 1;
  }
  final levels = counts.keys.toList()..sort();
  if (levels.isEmpty) return 1;
  return levels.firstWhere((l) => counts[l]! >= 2, orElse: () => levels.first);
}

/// Assemble les chapitres : un titre de niveau ≤ [majorLevel] ouvre un chapitre,
/// un titre plus bas devient un intertitre.
List<UsulSection> _build(List<_Token> tokens, {required int majorLevel}) {
  final sections = <UsulSection>[];
  var title = '';
  var paragraphs = <String>[];

  void close() {
    if (paragraphs.isNotEmpty) {
      sections.add(UsulSection(title: title, paragraphs: paragraphs));
    } else if (title.isNotEmpty && sections.isEmpty) {
      return; // titre du livre sans texte : gardé pour le chapitre suivant
    }
    paragraphs = [];
  }

  for (final t in tokens) {
    if (t.isHeading && t.level <= majorLevel) {
      if (paragraphs.isEmpty && sections.isEmpty && title.isNotEmpty) {
        // Titre du livre suivi directement d'un chapitre : le livre devient intertitre.
        paragraphs.add('${UsulSection.subheading}$title');
        title = t.text;
        continue;
      }
      close();
      title = t.text;
    } else if (t.isHeading) {
      paragraphs.add('${UsulSection.subheading}${t.text}');
    } else {
      paragraphs.add(t.text);
    }
  }
  close();

  // Un premier chapitre très court (titre, auteur) rejoint le suivant.
  if (sections.length > 1) {
    final first = sections.first;
    final size = first.paragraphs.fold<int>(0, (a, p) => a + p.length);
    if (size < 200) {
      final second = sections[1];
      sections
        ..removeRange(0, 2)
        ..insert(
          0,
          UsulSection(
            title: first.title.isNotEmpty ? first.title : second.title,
            paragraphs: [
              ...first.paragraphs,
              if (second.title.isNotEmpty && first.title.isNotEmpty)
                '${UsulSection.subheading}${second.title}',
              ...second.paragraphs,
            ],
          ),
        );
    }
  }
  return sections;
}

final _footnote = RegExp(r'(^|\s)\d{1,2}(?=[\s.,،:؛]|$)');

String _cleanArabic(String s) => s
    .replaceAll('{', '﴿')
    .replaceAll('}', '﴾')
    .replaceAll(RegExp(r'﴾\s*\d{1,3}\s*\.?'), '﴾ ')
    .replaceAllMapped(_footnote, (m) => m.group(1)!)
    .replaceAllMapped(RegExp(r'\s+([.,،:؛])'), (m) => m.group(1)!)
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Lignes de l'éditeur (fiche du livre) et lignes sans lettres.
bool _editorialLine(String t) =>
    RegExp(r'^(الكتاب|المؤلف|المحقق|الناشر|الطبعة|عدد الصفحات|\[الكتاب)').hasMatch(t) ||
    !RegExp(r'[ء-ي]').hasMatch(t);

String _decodeHtml(String s) {
  const named = {
    'nbsp': ' ',
    'amp': '&',
    'quot': '"',
    'apos': "'",
    'lt': '<',
    'gt': '>',
    'laquo': '«',
    'raquo': '»',
    'rsquo': '’',
    'lsquo': '‘',
    'rdquo': '”',
    'ldquo': '“',
    'hellip': '…',
    'ndash': '–',
    'mdash': '—',
    'shy': '',
  };
  return s
      .replaceAll(RegExp(r'<br\s*/?>'), ' ')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'),
          (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)))
      .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m.group(1)!)))
      .replaceAllMapped(RegExp(r'&([a-zA-Z]+);'), (m) => named[m.group(1)] ?? ' ')
      .replaceAll('­', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _encode(List<UsulSection> sections) => json.encode([
      for (final s in sections) {'t': s.title, 'p': s.paragraphs},
    ]);

List<UsulSection> _decode(String body) => [
      for (final s in json.decode(body) as List)
        UsulSection(
          title: fixHonorifics((s as Map)['t'] as String),
          paragraphs: [for (final p in s['p'] as List) fixHonorifics(p as String)],
        ),
    ];
