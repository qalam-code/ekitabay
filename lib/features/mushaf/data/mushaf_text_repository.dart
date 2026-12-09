import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/http_client.dart';
import '../../../injection_container.dart';
import 'mushaf_repository.dart';

/// Affichage du Mushaf : texte net dessiné avec les polices officielles du
/// complexe du roi Fahd (par défaut), ou images des pages (téléchargées
/// seulement si l'utilisateur les choisit). Le choix est gardé.
class MushafDisplay extends ChangeNotifier {
  MushafDisplay._();
  static final instance = MushafDisplay._();
  static const _key = 'mushaf_display_text';

  bool _text = true;
  bool get text => _text;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _text = prefs.getBool(_key) ?? true;
  }

  Future<void> setText(bool value) async {
    _text = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}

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

class QcfPage {
  const QcfPage(this.page, this.lines, {this.hizb});
  final int page;
  final List<QcfLine> lines;

  /// Hizb du début de la page (1 à 60).
  final int? hizb;

  /// Nom de la police chargée pour cette page.
  String get fontFamily => 'QCF2P$page';
}

/// Pages du Mushaf en texte : les mots et leurs lignes (API de quran.com),
/// et la police propre à chaque page (polices QPC V2 du complexe du roi
/// Fahd, libres d'utilisation et de diffusion sans modification).
/// Téléchargées page par page, puis gardées sur le téléphone.
class MushafTextRepository extends ChangeNotifier {
  static const _api = 'https://api.quran.com/api/v4/verses/by_page/';

  /// Toutes les pages en un seul fichier (workflow « Mushaf en texte »).
  static const packUrl = 'https://github.com/qalam-code/ekitabay/releases/download/mushaf-text/mushaf-text.zip';
  static const _fontUrls = [
    'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v2/ttf/p{p}.ttf',
    'https://raw.githubusercontent.com/nuqayah/qpc-fonts/master/mushaf-v2/QCF2{ppp}.ttf',
  ];

  final Map<int, QcfPage> _pages = {};
  final Set<int> _fontsLoaded = {};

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
      final res = await client.send(http.Request('GET', Uri.parse(packUrl)));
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
      _installed = true;
      _packPages = null;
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

  /// Mots de la page [p] depuis le pack installé, ou null.
  Future<QcfPage?> _fromPack(int p, Directory dir) async {
    if (!installed) return null;
    _packPages ??= (json.decode(await File('${dir.path}/pages.json').readAsString())
        as Map<String, dynamic>)['pages'] as Map<String, dynamic>;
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
    return QcfPage(p, [for (final n in sorted) QcfLine(n, lines[n]!)], hizb: (page['h'] as num?)?.toInt());
  }

  Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/mushaf_text');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// La page prête à dessiner (mots et police), ou une erreur hors ligne.
  Future<QcfPage> page(int p) {
    final ready = _pages[p];
    if (ready != null && _fontsLoaded.contains(p)) return Future.value(ready);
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

  /// Déjà prête : dessinée sans attente.
  QcfPage? readyPage(int p) => _fontsLoaded.contains(p) ? _pages[p] : null;

  Future<QcfPage> _prepare(int p) async {
    final cached = _pages[p];
    if (cached != null && _fontsLoaded.contains(p)) return cached;
    _log.remove(p);
    _step(p, 'dossier');
    final dir = await _dir();
    if (_installed == null) await check();
    _step(p, installed ? 'mots (pack)' : 'mots (internet)');
    final page = cached ?? await _fromPack(p, dir) ?? await _words(p, dir);
    await _font(p, dir);
    _steps.remove(p);
    _clocks.remove(p);
    _pages[p] = page;
    return page;
  }

  Future<QcfPage> _words(int p, Directory dir) async {
    final file = File('${dir.path}/p$p.json');
    Map<String, dynamic> data;
    if (await file.exists()) {
      data = json.decode(await file.readAsString()) as Map<String, dynamic>;
    } else {
      final client = createHttpClient();
      try {
        final res = await client
            .get(Uri.parse('$_api$p?words=true&word_fields=code_v2,line_number&per_page=50'))
            .timeout(const Duration(seconds: 20));
        if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
        data = json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        await file.writeAsString(json.encode(data));
      } finally {
        client.close();
      }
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
        final line = (w['line_number'] as num?)?.toInt();
        if (code.isEmpty || line == null) continue;
        lines.putIfAbsent(line, () => []).add(QcfWord(code, serial, end: w['char_type_name'] == 'end'));
      }
    }
    final sorted = lines.keys.toList()..sort();
    return QcfPage(p, [for (final n in sorted) QcfLine(n, lines[n]!)], hizb: hizb);
  }

  Future<void> _font(int p, Directory dir) async {
    if (_fontsLoaded.contains(p)) return;
    final file = File('${dir.path}/p$p.ttf');
    _step(p, 'police : fichier');
    if (!await file.exists() || await file.length() < 1000) {
      _step(p, 'police : téléchargement');
      Object? last;
      for (final template in _fontUrls) {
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
    final loader = FontLoader('QCF2P$p')..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    _fontsLoaded.add(p);
  }

  /// Place prise sur le téléphone, et suppression (retour aux images).
  Future<void> clear() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/mushaf_text');
    if (await d.exists()) await d.delete(recursive: true);
    _pages.clear();
    _installed = false;
    _packPages = null;
    notifyListeners();
  }
}
