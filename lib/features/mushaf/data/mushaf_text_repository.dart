import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, TextDirection;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';
import '../../../injection_container.dart';
import 'mushaf_repository.dart';

/// Un mot de la page : son glyphe dans la police de la page, et son verset.
class QcfWord {
  const QcfWord(this.code, this.serial, {this.end = false});
  final String code;
  final int serial;

  /// Numéro de fin de verset (le rond orné).
  final bool end;
}

class QcfLine {
  const QcfLine(this.number, this.words);
  final int number; // 1 à 15
  final List<QcfWord> words;
}

/// Partie dessinée d'un mot dans sa police, en em : de [left] à [right]
/// (le reste de sa largeur [advance] est blanc).
class QcfInk {
  const QcfInk(this.left, this.right, this.advance);
  final double left, right, advance;
  double get width => right - left;
}

class QcfPage {
  const QcfPage(this.page, this.lines, {this.hizb, this.family = 'QCF2P'});
  final int page;
  final List<QcfLine> lines;

  /// Hizb du début de la page (1 à 60).
  final int? hizb;

  /// Préfixe des polices de l'édition (QCF2P : V2 1441, QCF1P : V1 1405).
  final String family;

  /// Nom de la police chargée pour cette page.
  String get fontFamily => '$family$page';
}

/// Pages du Mushaf en texte : les mots et leurs lignes (API de quran.com),
/// et la police propre à chaque page (polices QPC V2 du complexe du roi
/// Fahd, libres d'utilisation et de diffusion sans modification).
/// Téléchargées page par page, puis gardées sur le téléphone.
class MushafTextRepository extends ChangeNotifier {
  static const _api = 'https://api.quran.com/api/v4/verses/by_page/';

  // --- Édition du Mushaf ------------------------------------------------------
  //
  // 'v2' (par défaut) : impression de Médine 1441, polices QPC V2 (dossier
  // mushaf_text, pack mushaf-text.zip). 'v1' : impression de 1405, polices
  // QPC V1, trait plus épais (dossier mushaf_text_v1, pack mushaf-text-v1.zip,
  // avec son propre découpage des pages).

  static const editionV1 = 'v1';
  static const editionV2 = 'v2';
  String _edition = editionV2;
  String get edition => _edition;
  bool get isV1 => _edition == editionV1;

  static const packUrlV1 = 'https://github.com/qalam-code/ekitabay/releases/download/mushaf-text/mushaf-text-v1.zip';
  static const _fontUrlsV1 = ['https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v1/ttf/p{p}.ttf'];

  String get _family => isV1 ? 'QCF1P' : 'QCF2P';
  static String _dirName(String edition) => edition == editionV1 ? 'mushaf_text_v1' : 'mushaf_text';
  static String _packUrlOf(String edition) => edition == editionV1 ? packUrlV1 : packUrl;

  /// Taille commune des lignes (en em) : V2 mesurée sur les 604 polices
  /// (tool/mushaf_stats), V1 donnée par son pages.json.
  double? _commonEmV1;
  double? get commonEm => isV1 ? _commonEmV1 : 16.01;

  /// Change d'édition : tout ce qui a été préparé pour l'autre est oublié.
  void setEdition(String edition) {
    if (edition == _edition) return;
    _edition = edition;
    _pages.clear();
    _inflight.clear();
    _installed = null;
    _packPages = null;
    _measures = null;
    _measuresFailed = false;
    _outdated = false;
    _upgradeTried = false;
    _commonEmV1 = null;
    notifyListeners();
  }

  /// Découpage des pages de l'édition V1 (premier et dernier verset), lu
  /// dans son pages.json ; null si le pack V1 n'est pas installé.
  Future<List<List<int>>?> rangesV1() async {
    final dir = await _dirOf(editionV1);
    final f = File('${dir.path}/pages.json');
    if (!await File('${dir.path}/.complete').exists() || !await f.exists()) return null;
    try {
      return await compute(_decodeRanges, f.path);
    } catch (e) {
      debugPrint('Découpage V1 : $e');
      return null;
    }
  }

  static List<List<int>> _decodeRanges(String path) {
    final r = (json.decode(File(path).readAsStringSync()) as Map<String, dynamic>)['ranges'] as List;
    final out = [
      for (final x in r) [((x as List)[0] as num).toInt(), (x[1] as num).toInt()],
    ];
    if (out.length != 604) throw const FormatException('découpage incomplet');
    return out;
  }

  /// Efface le pack d'une édition qui n'est plus affichée (place libérée).
  Future<void> deleteEdition(String edition) async {
    if (edition == _edition) return;
    try {
      final d = Directory('${(await getApplicationSupportDirectory()).path}/${_dirName(edition)}');
      if (await d.exists()) await d.delete(recursive: true);
    } catch (e) {
      debugPrint('Effacement du Mushaf ($edition) : $e');
    }
  }

  /// Le pack de l'édition [edition] est-il installé ?
  Future<bool> isInstalled(String edition) async {
    final dir = await _dirOf(edition);
    Future<bool> ok(String name) async {
      final f = File('${dir.path}/$name');
      return await f.exists() && await f.length() > 1000;
    }
    return await File('${dir.path}/.complete').exists() &&
        await ok('pages.json') &&
        await ok('p1.ttf') &&
        await ok('p604.ttf');
  }

  // --- Téléchargement du pack d'une autre édition (sans toucher à celle
  // affichée) ------------------------------------------------------------------
  bool _otherDownloading = false;
  int _otherReceived = 0, _otherTotal = 0;
  bool get otherDownloading => _otherDownloading;
  int get otherReceived => _otherReceived;
  int get otherTotal => _otherTotal;

  /// Télécharge et installe le pack de [edition] ; renvoie un message
  /// d'erreur, ou null si tout s'est bien passé.
  Future<String?> downloadEdition(String edition) async {
    if (_otherDownloading) return 'Un téléchargement est déjà en cours.';
    _otherDownloading = true;
    _otherReceived = 0;
    _otherTotal = 0;
    notifyListeners();
    final dir = await _dirOf(edition);
    final zip = File('${dir.path}/pack.zip');
    final client = createHttpClient();
    try {
      final done = File('${dir.path}/.complete');
      if (await done.exists()) await done.delete();
      final res = await client.send(http.Request('GET', Uri.parse(_packUrlOf(edition))));
      if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
      _otherTotal = res.contentLength ?? int.tryParse(res.headers['content-length'] ?? '') ?? 0;
      final sink = zip.openWrite();
      try {
        await for (final chunk in res.stream.timeout(const Duration(seconds: 45))) {
          sink.add(chunk);
          _otherReceived += chunk.length;
          notifyListeners();
        }
      } finally {
        await sink.close();
      }
      if (_otherTotal > 0 && _otherReceived < _otherTotal) throw Exception('Téléchargement interrompu.');
      await compute(_extract, [zip.path, dir.path]);
      final old = File('${dir.path}/$_measuresFile');
      if (await old.exists()) await old.delete();
      await done.writeAsString('1');
      return null;
    } catch (e) {
      debugPrint('Mushaf ($edition) : $e');
      return e is TimeoutException
          ? 'Plus de réponse du serveur. Vérifiez la connexion puis réessayez.'
          : 'Téléchargement impossible. Vérifiez la connexion puis réessayez.';
    } finally {
      if (await zip.exists()) await zip.delete();
      client.close();
      _otherDownloading = false;
      notifyListeners();
    }
  }

  /// Toutes les pages en un seul fichier (workflow « Mushaf en texte »).
  static const packUrl = 'https://github.com/qalam-code/ekitabay/releases/download/mushaf-text/mushaf-text.zip';
  static const _fontUrls = [
    'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v2/ttf/p{p}.ttf',
    'https://raw.githubusercontent.com/nuqayah/qpc-fonts/master/mushaf-v2/QCF2{ppp}.ttf',
  ];

  final Map<int, QcfPage> _pages = {};
  final Set<String> _fontsLoaded = {}; // « QCF2P12 », « QCF1P12 »…

  /// Pages en cours de préparation : une seule fois chacune.
  final Map<int, Future<QcfPage>> _inflight = {};

  /// Étape en cours pour chaque page (affichée si la page n'aboutit pas).
  final Map<int, String> _steps = {};
  final Map<int, Stopwatch> _clocks = {};
  final Map<int, List<String>> _log = {};
  String? stepOf(int p) => _steps[p];

  /// Étapes déjà faites pour la page, avec leur durée (diagnostic).
  String logOf(int p) => (_log[p] ?? const []).join(' · ');

  void _step(int p, String name) {
    final clock = _clocks.putIfAbsent(p, () => Stopwatch()..start());
    final prev = _steps[p];
    if (prev != null) {
      (_log[p] ??= []).add('$prev ${(clock.elapsedMilliseconds / 1000).toStringAsFixed(1)} s');
    }
    clock
      ..reset()
      ..start();
    _steps[p] = name;
  }

  // --- Téléchargement de toutes les pages en une fois -----------------------

  bool? _installed;
  bool _downloading = false;
  int _received = 0, _total = 0;
  String? _error;
  Map<String, dynamic>? _packPages;

  bool get installed => _installed ?? false;
  bool get checked => _installed != null;
  bool get downloading => _downloading;
  int get received => _received;
  int get total => _total;
  String? get error => _error;

  // --- Mise à jour des lignes des pages (pages.json version 3) ---------------
  //
  // Les versions 1 et 2 mélangeaient deux mises en page (page et ligne de
  // certains mots fausses : versets répétés ou manquants en bas de page).
  // La version 3 prend la page et la ligne V2 de chaque mot. Les polices ne
  // changent pas : seul pages.json (quelques Mo) est retéléchargé.

  static const pagesUrl = 'https://github.com/qalam-code/ekitabay/releases/download/mushaf-text/pages.json';
  static const pagesVersion = 3;
  bool _outdated = false;
  bool _upgradeTried = false;
  bool _upgrading = false;

  /// Lignes des pages à mettre à jour (téléchargement de pages.json à faire).
  bool get pagesOutdated => !isV1 && _outdated && !_upgradeTried;
  bool get upgrading => _upgrading;

  /// Taille commune (en em) écrite au début du pages.json V1.
  static Future<double?> _commonEmOf(File f) async {
    try {
      final raf = await f.open();
      final head = utf8.decode(await raf.read(80), allowMalformed: true);
      await raf.close();
      return double.tryParse(RegExp(r'"commonEm"\s*:\s*([0-9.]+)').firstMatch(head)?.group(1) ?? '');
    } catch (_) {
      return null;
    }
  }

  /// Version de pages.json, lue au début du fichier : {"version":2,…
  static Future<int> _versionOf(File f) async {
    try {
      final raf = await f.open();
      final head = utf8.decode(await raf.read(40), allowMalformed: true);
      await raf.close();
      return int.tryParse(RegExp(r'"version"\s*:\s*(\d+)').firstMatch(head)?.group(1) ?? '') ?? 1;
    } catch (_) {
      return 1;
    }
  }

  /// Remplace pages.json par la version corrigée. Hors ligne : on garde
  /// l'ancienne (et on réessaiera au prochain lancement).
  Future<void> upgradePages() async {
    if (_upgrading || _upgradeTried) return;
    _upgrading = true;
    notifyListeners();
    final dir = await _dir();
    final tmp = File('${dir.path}/pages.json.part');
    final client = createHttpClient();
    try {
      final res = await client.get(Uri.parse(pagesUrl)).timeout(const Duration(seconds: 90));
      if (res.statusCode != 200 || res.bodyBytes.length < 100000) {
        throw HttpException('pages.json indisponible (${res.statusCode})');
      }
      await tmp.writeAsBytes(res.bodyBytes, flush: true);
      if (await _versionOf(tmp) < pagesVersion) throw const FormatException('pages.json encore ancien');
      await compute(_decodePages, tmp.path); // lisible ?
      await tmp.rename('${dir.path}/pages.json');
      final m = File('${dir.path}/$_measuresFile');
      if (await m.exists()) await m.delete();
      _packPages = null;
      _pages.clear();
      _measures = null;
      _measuresFailed = false;
      _outdated = false;
    } catch (e) {
      debugPrint('Mise à jour des pages du Mushaf : $e');
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    } finally {
      client.close();
      _upgradeTried = true;
      _upgrading = false;
      notifyListeners();
    }
  }

  /// Le pack complet est-il sur le téléphone ?
  Future<bool> check() async {
    final dir = await _dir();
    // Installé seulement si les fichiers sont vraiment là et non vides.
    Future<bool> ok(String name) async {
      final f = File('${dir.path}/$name');
      return await f.exists() && await f.length() > 1000;
    }
    _installed = await File('${dir.path}/.complete').exists() &&
        await ok('pages.json') &&
        await ok('p1.ttf') &&
        await ok('p604.ttf');
    _outdated = !isV1 && _installed! && await _versionOf(File('${dir.path}/pages.json')) < pagesVersion;
    if (isV1 && _installed!) _commonEmV1 = await _commonEmOf(File('${dir.path}/pages.json'));
    notifyListeners();
    return _installed!;
  }

  /// Télécharge et installe les 604 pages (mots et polices) en une fois.
  Future<bool> downloadAll() async {
    if (_downloading) return false;
    _downloading = true;
    _error = null;
    _received = 0;
    _total = 0;
    notifyListeners();
    final dir = await _dir();
    final zip = File('${dir.path}/pack.zip');
    final client = createHttpClient();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(_packUrlOf(_edition))));
      if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
      _total = res.contentLength ?? int.tryParse(res.headers['content-length'] ?? '') ?? 0;
      final sink = zip.openWrite();
      try {
        await for (final chunk in res.stream.timeout(const Duration(seconds: 45))) {
          sink.add(chunk);
          _received += chunk.length;
          notifyListeners();
        }
      } finally {
        await sink.close();
      }
      if (_total > 0 && _received < _total) throw Exception('Téléchargement interrompu.');
      // Décompression hors de l'interface.
      await compute(_extract, [zip.path, dir.path]);
      await File('${dir.path}/.complete').writeAsString('1');
      final old = File('${dir.path}/$_measuresFile');
      if (await old.exists()) await old.delete();
      _measures = null;
      _installed = true;
      _packPages = null;
      _pages.clear();
      _outdated = await _versionOf(File('${dir.path}/pages.json')) < pagesVersion;
      return true;
    } catch (e) {
      debugPrint('Mushaf en texte : $e');
      _error = e is TimeoutException
          ? 'Plus de réponse du serveur. Vérifiez la connexion puis réessayez.'
          : 'Téléchargement impossible. Vérifiez la connexion puis réessayez.';
      return false;
    } finally {
      if (await zip.exists()) await zip.delete();
      client.close();
      _downloading = false;
      notifyListeners();
    }
  }

  /// Décompresse le pack fichier par fichier, et vérifie chaque police.
  static void _extract(List<String> args) {
    final input = InputFileStream(args[0]);
    try {
      final archive = ZipDecoder().decodeStream(input);
      var fonts = 0;
      for (final f in archive.files) {
        if (!f.isFile || f.name.contains('/') || f.name.contains('..')) continue;
        final data = f.readBytes();
        if (data == null || data.length < 1000) throw Exception('Fichier vide dans le pack : ${f.name}');
        File('${args[1]}/${f.name}').writeAsBytesSync(data, flush: true);
        if (f.name.endsWith('.ttf')) fonts++;
      }
      if (fonts < 604) throw Exception('Pack incomplet : $fonts polices sur 604.');
    } finally {
      input.closeSync();
    }
  }

  static Map<String, dynamic> _decodePages(String path) =>
      (json.decode(File(path).readAsStringSync()) as Map<String, dynamic>)['pages'] as Map<String, dynamic>;

  /// Mots de la page [p] depuis le pack installé, ou null.
  Future<QcfPage?> _fromPack(int p, Directory dir) async {
    if (!installed) return null;
    // Décodage du fichier des 604 pages hors de l'interface (pas de saccade).
    _packPages ??= await compute(_decodePages, '${dir.path}/pages.json');
    final page = _packPages!['$p'] as Map<String, dynamic>?;
    if (page == null) return null;
    final repo = sl<MushafRepository>();
    final lines = <int, List<QcfWord>>{};
    for (final w in page['w'] as List) {
      final key = (w[2] as String).split(':');
      final serial = repo.surahs[int.parse(key[0]) - 1].firstSerial + int.parse(key[1]) - 1;
      lines.putIfAbsent((w[0] as num).toInt(), () => []).add(QcfWord(w[1] as String, serial, end: w[3] == 1));
    }
    final sorted = lines.keys.toList()..sort();
    return QcfPage(p, [for (final n in sorted) QcfLine(n, lines[n]!)],
        hizb: (page['h'] as num?)?.toInt(), family: _family);
  }

  Future<Directory> _dir() => _dirOf(_edition);

  static Future<Directory> _dirOf(String edition) async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/${_dirName(edition)}');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// La page prête à dessiner (mots et police), ou une erreur hors ligne.
  Future<QcfPage> page(int p) {
    final ready = _pages[p];
    if (ready != null && _fontsLoaded.contains('$_family$p')) return Future.value(ready);
    // Attention : le rappel ne doit rien renvoyer. « () => _inflight.remove(p) »
    // renverrait la page elle-même, que whenComplete attendrait sans fin.
    return _inflight[p] ??= _prepare(p).whenComplete(() {
      _inflight.remove(p);
    });
  }

  /// Prépare en avance les pages voisines (sans attendre ni signaler d'erreur).
  void prefetch(Iterable<int> pages) {
    for (final p in pages) {
      if (p >= 1 && p <= 604) page(p).ignore();
    }
  }

  /// Édition 1405 : partie dessinée de chaque mot de la page (lue dans sa
  /// police), pour rapprocher les mots sans leurs côtés blancs.
  final Map<int, Map<String, QcfInk>> _inks = {};
  Map<String, QcfInk>? inkOf(int p) => isV1 ? _inks[p] : null;

  /// Déjà prête : dessinée sans attente.
  QcfPage? readyPage(int p) => _fontsLoaded.contains('$_family$p') ? _pages[p] : null;

  Future<QcfPage> _prepare(int p) async {
    final cached = _pages[p];
    if (cached != null && _fontsLoaded.contains('$_family$p')) return cached;
    _log.remove(p);
    _step(p, 'dossier');
    final dir = await _dir();
    if (_installed == null) await check();
    _step(p, installed ? 'mots (pack)' : 'mots (internet)');
    final edition = _edition;
    final page = cached ?? await _fromPack(p, dir) ?? await _words(p, dir);
    await _font(p, dir);
    if (edition == editionV1 && !_inks.containsKey(p)) {
      try {
        final bytes = await File('${dir.path}/p$p.ttf').readAsBytes();
        final font = _TtfAdvances(bytes, 0);
        _inks[p] = {
          for (final l in page.lines)
            for (final w in l.words) w.code: font.ink(w.code),
        };
      } catch (e) {
        debugPrint('Encre des mots, page $p : $e');
      }
    }
    _steps.remove(p);
    _clocks.remove(p);
    // Édition changée pendant la préparation : on ne range pas cette page.
    if (edition == _edition) _pages[p] = page;
    return page;
  }

  Future<QcfPage> _words(int p, Directory dir) async {
    // V1 : seulement depuis son pack (l'API ne donne pas la ligne V1 de façon
    // fiable dans ce format).
    if (isV1) throw Exception('Mushaf de 1405 non installé.');
    // « _v3 » : page et ligne de la mise en page V2 (les anciennes copies,
    // aux lignes mélangées, ne servent plus).
    final file = File('${dir.path}/p${p}_v3.json');
    Map<String, dynamic> data;
    if (await file.exists()) {
      data = json.decode(await file.readAsString()) as Map<String, dynamic>;
    } else {
      // La liste « par page » de l'API ne suit pas toujours les pages V2 :
      // on lit aussi les pages voisines et on garde les mots de la page V2 [p].
      final client = createHttpClient();
      final verses = <Map<String, dynamic>>[];
      final seen = <String>{};
      try {
        for (final q in [p - 1, p, p + 1]) {
          if (q < 1 || q > 604) continue;
          final res = await client
              .get(Uri.parse('$_api$q?words=true&word_fields=code_v2,v2_page,line_v2&per_page=50'))
              .timeout(const Duration(seconds: 20));
          if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
          final d = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
          for (final v in d['verses'] as List) {
            final words = [
              for (final w in (v as Map)['words'] as List)
                if ((w as Map)['v2_page'] == p) w,
            ];
            if (words.isEmpty || !seen.add('${v['verse_key']}')) continue;
            verses.add({'verse_key': v['verse_key'], 'hizb_number': v['hizb_number'], 'words': words});
          }
        }
      } finally {
        client.close();
      }
      int order(Map v) {
        final k = '${v['verse_key']}'.split(':');
        return int.parse(k[0]) * 1000 + int.parse(k[1]);
      }

      verses.sort((a, b) => order(a).compareTo(order(b)));
      data = {'verses': verses};
      await file.writeAsString(json.encode(data));
    }
    final repo = sl<MushafRepository>();
    final lines = <int, List<QcfWord>>{};
    final verses = data['verses'] as List;
    final hizb = verses.isEmpty ? null : ((verses.first as Map)['hizb_number'] as num?)?.toInt();
    for (final v in verses) {
      final key = (v['verse_key'] as String).split(':');
      final serial = repo.surahs[int.parse(key[0]) - 1].firstSerial + int.parse(key[1]) - 1;
      for (final w in v['words'] as List) {
        final code = (w['code_v2'] as String?) ?? '';
        final line = (w['line_v2'] as num?)?.toInt();
        if (code.isEmpty || line == null) continue;
        lines.putIfAbsent(line, () => []).add(QcfWord(code, serial, end: w['char_type_name'] == 'end'));
      }
    }
    final sorted = lines.keys.toList()..sort();
    return QcfPage(p, [for (final n in sorted) QcfLine(n, lines[n]!)], hizb: hizb);
  }

  Future<void> _font(int p, Directory dir) async {
    final family = '$_family$p';
    if (_fontsLoaded.contains(family)) return;
    final file = File('${dir.path}/p$p.ttf');
    _step(p, 'police : fichier');
    if (!await file.exists() || await file.length() < 1000) {
      _step(p, 'police : téléchargement');
      Object? last;
      for (final template in isV1 ? _fontUrlsV1 : _fontUrls) {
        final url = template
            .replaceAll('{p}', '$p')
            .replaceAll('{ppp}', p.toString().padLeft(3, '0'));
        final client = createHttpClient();
        try {
          final res = await client.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
          if (res.statusCode == 200 && res.bodyBytes.length > 1000) {
            await file.writeAsBytes(res.bodyBytes);
            last = null;
            break;
          }
          last = Exception('Le serveur a répondu ${res.statusCode}.');
        } catch (e) {
          last = e;
        } finally {
          client.close();
        }
      }
      if (last != null) throw last;
    }
    _step(p, 'police : lecture');
    final bytes = await file.readAsBytes();
    _step(p, 'police : chargement (${bytes.length ~/ 1024} Ko)');
    final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    _fontsLoaded.add(family);
  }

  // --- Mesures de toutes les pages, faites une seule fois --------------------
  //
  // Pour chaque page : largeur de sa ligne la plus longue (en em de sa
  // police) et ses lignes pleines. Lues directement dans les fichiers des
  // polices, hors de l'interface, puis gardées dans measures.json : le
  // lecteur n'a plus rien à mesurer en tournant les pages.

  static const _measuresFile = 'measures.json';
  Map<int, ({double widest, Set<int> full})>? _measures;
  bool _measuring = false;
  bool _measuresFailed = false;
  int _measured = 0;

  bool get measuring => _measuring;
  int get measured => _measured;

  /// Prêtes, ou impossibles (le lecteur mesure alors lui-même).
  bool get measuresDone => _measures != null || _measuresFailed;

  ({double widest, Set<int> full})? measureOf(int p) => _measures?[p];

  /// Écart constaté avec le moteur de texte : on n'utilise plus ces mesures.
  Future<void> discardMeasures() async {
    _measures = null;
    _measuresFailed = true;
    try {
      final f = File('${(await _dir()).path}/$_measuresFile');
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Map<int, ({double widest, Set<int> full})> _parseMeasures(Map<String, dynamic> m) => {
        for (final e in m.entries)
          int.parse(e.key): (
            widest: ((e.value as List)[0] as num).toDouble(),
            full: {for (final n in (e.value as List)[1] as List) (n as num).toInt()},
          ),
      };

  static Map<String, dynamic> _readMeasures(String path) {
    final j = json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;
    // v2 : édition 1405 mesurée mots collés (voir [_measureAll]).
    if (j['v'] != 2) throw const FormatException('version');
    return j['p'] as Map<String, dynamic>;
  }

  /// Mesure les 604 pages en une fois (quelques secondes), ou relit le
  /// résultat déjà gardé. [measured] avance pendant le calcul.
  Future<void> prepareMeasures() async {
    if (measuresDone || _measuring || !installed) return;
    _measuring = true;
    _measured = 0;
    notifyListeners();
    final dir = await _dir();
    final file = File('${dir.path}/$_measuresFile');
    final port = ReceivePort();
    try {
      if (await file.exists()) {
        try {
          _measures = _parseMeasures(await compute(_readMeasures, file.path));
          return;
        } catch (_) {/* illisible : on recalcule */}
      }
      // Espace absente d'une police : le moteur prend celle de la police
      // du système ; sa largeur, en em, est passée au calcul.
      final sp = TextPainter(
        text: const TextSpan(text: ' ', style: TextStyle(fontSize: 100)),
        textDirection: TextDirection.rtl,
      )..layout();
      final fallbackSpace = sp.width / 100;
      sp.dispose();

      await Isolate.spawn(_measureAll, [port.sendPort, dir.path, fallbackSpace, isV1]);
      Map<String, dynamic>? result;
      await for (final msg in port) {
        if (msg is int) {
          _measured = msg;
          notifyListeners();
        } else if (msg is Map) {
          result = msg.cast<String, dynamic>();
          break;
        } else {
          throw Exception('$msg');
        }
      }
      await file.writeAsString(json.encode({'v': 2, 'p': result}));
      _measures = _parseMeasures(result!);
    } catch (e) {
      debugPrint('Mesures du Mushaf : $e');
      _measuresFailed = true;
    } finally {
      port.close();
      _measuring = false;
      notifyListeners();
    }
  }

  /// Calcul (dans un isolat) : [port, dossier, espace de secours en em,
  /// mots collés]. Édition 1405 : les mots de ses polices portent déjà
  /// l'espacement du Mushaf imprimé (mots collés, les lignes pleines d'une
  /// page ont la même largeur à 1 % près) : ils sont mesurés sans espace.
  static void _measureAll(List<Object> args) {
    final send = args[0] as SendPort;
    final dir = args[1] as String;
    final fallbackSpace = args[2] as double;
    final glued = args[3] as bool;
    try {
      final pages = _decodePages('$dir/pages.json');
      final out = <String, List<Object>>{};
      for (var p = 1; p <= 604; p++) {
        final page = pages['$p'] as Map<String, dynamic>?;
        if (page == null) continue;
        final font = _TtfAdvances(File('$dir/p$p.ttf').readAsBytesSync(), fallbackSpace);
        final lines = <int, List<String>>{};
        for (final w in page['w'] as List) {
          lines.putIfAbsent((w[0] as num).toInt(), () => []).add(w[1] as String);
        }
        final widths = {for (final e in lines.entries) e.key: font.width(e.value.join(glued ? '' : ' '))};
        final widest = widths.values.fold<double>(0, math.max);
        out['$p'] = [
          widest,
          [for (final e in widths.entries) if (e.value >= widest * 0.82) e.key],
        ];
        if (p % 8 == 0 || p == 604) send.send(p);
      }
      send.send(out);
    } catch (e) {
      send.send('$e');
    }
  }

  /// Place prise sur le téléphone, et suppression (retour aux images).
  Future<void> clear() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/${_dirName(_edition)}');
    if (await d.exists()) await d.delete(recursive: true);
    _pages.clear();
    _measures = null;
    _installed = false;
    _packPages = null;
    notifyListeners();
  }
}

/// Largeurs des caractères d'une police TrueType (tables cmap, hmtx), en em.
class _TtfAdvances {
  _TtfAdvances(Uint8List bytes, this._fallbackSpace) : _d = ByteData.sublistView(bytes) {
    final tables = <String, int>{};
    final n = _d.getUint16(4);
    for (var i = 0; i < n; i++) {
      final o = 12 + i * 16;
      tables[String.fromCharCodes(bytes.sublist(o, o + 4))] = _d.getUint32(o + 8);
    }
    _upem = _d.getUint16(tables['head']! + 18);
    _longLoca = _d.getInt16(tables['head']! + 50) == 1;
    _loca = tables['loca'];
    _glyf = tables['glyf'];
    _nMetrics = _d.getUint16(tables['hhea']! + 34);
    _hmtx = tables['hmtx']!;
    final cmap = tables['cmap']!;
    int? f4, f12;
    for (var i = 0; i < _d.getUint16(cmap + 2); i++) {
      final r = cmap + 4 + i * 8;
      final sub = cmap + _d.getUint32(r + 4);
      final format = _d.getUint16(sub);
      if (format == 12) f12 ??= sub;
      if (format == 4) f4 ??= sub;
    }
    _f4 = f4;
    _f12 = f12;
  }

  final ByteData _d;
  final double _fallbackSpace;
  late final int _upem, _nMetrics, _hmtx;
  late final bool _longLoca;
  int? _loca, _glyf;

  /// Abscisses (en unités) du dessin du glyphe [g], ou null s'il est vide.
  (int, int)? _bounds(int g) {
    final loca = _loca, glyf = _glyf;
    if (loca == null || glyf == null) return null;
    final int start, end;
    if (_longLoca) {
      start = _d.getUint32(loca + 4 * g);
      end = _d.getUint32(loca + 4 * g + 4);
    } else {
      start = _d.getUint16(loca + 2 * g) * 2;
      end = _d.getUint16(loca + 2 * g + 2) * 2;
    }
    if (end <= start) return null;
    final o = glyf + start;
    return (_d.getInt16(o + 2), _d.getInt16(o + 6));
  }

  /// Partie dessinée de [text] (un mot), en em.
  QcfInk ink(String text) {
    var x = 0;
    int? lo, hi;
    for (final c in text.runes) {
      final g = _glyph(c);
      if (g == 0) continue;
      final b = _bounds(g);
      if (b != null) {
        lo = lo == null ? x + b.$1 : math.min(lo, x + b.$1);
        hi = hi == null ? x + b.$2 : math.max(hi, x + b.$2);
      }
      x += _d.getUint16(_hmtx + 4 * (g < _nMetrics ? g : _nMetrics - 1));
    }
    if (lo == null || hi == null) return QcfInk(0, x / _upem, x / _upem);
    return QcfInk(lo / _upem, hi / _upem, x / _upem);
  }
  int? _f4, _f12;
  final Map<int, double> _cache = {};

  double width(String text) {
    var w = 0.0;
    for (final c in text.runes) {
      w += _cache.putIfAbsent(c, () {
        final g = _glyph(c);
        if (g == 0) return c == 32 ? _fallbackSpace : 0;
        return _d.getUint16(_hmtx + 4 * (g < _nMetrics ? g : _nMetrics - 1)) / _upem;
      });
    }
    return w;
  }

  int _glyph(int c) {
    final t12 = _f12;
    if (t12 != null) {
      final groups = _d.getUint32(t12 + 12);
      for (var i = 0; i < groups; i++) {
        final o = t12 + 16 + i * 12;
        final start = _d.getUint32(o), end = _d.getUint32(o + 4);
        if (c >= start && c <= end) return _d.getUint32(o + 8) + c - start;
      }
      return 0;
    }
    final t4 = _f4;
    if (t4 == null || c > 0xFFFF) return 0;
    final segX2 = _d.getUint16(t4 + 6);
    final ends = t4 + 14, starts = ends + segX2 + 2, deltas = starts + segX2, ranges = deltas + segX2;
    for (var i = 0; i < segX2; i += 2) {
      if (_d.getUint16(ends + i) < c) continue;
      final start = _d.getUint16(starts + i);
      if (start > c) return 0;
      final delta = _d.getInt16(deltas + i);
      final ro = _d.getUint16(ranges + i);
      if (ro == 0) return (c + delta) & 0xFFFF;
      final g = _d.getUint16(ranges + i + ro + 2 * (c - start));
      return g == 0 ? 0 : (g + delta) & 0xFFFF;
    }
    return 0;
  }
}
