import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';
import '../../../core/text/honorifics.dart';

/// Un dhikr : texte arabe et nombre de répétitions, avec (quand elles
/// existent) la phonétique, la traduction française et la source.
class Dhikr {
  const Dhikr({
    required this.id,
    required this.text,
    required this.count,
    this.number,
    this.audio,
    this.translit = '',
    this.french = '',
    this.note = '',
    this.source = '',
  });
  final int id;
  final String text;
  final int count;

  /// Numéro de l'invocation dans le livre (1 à 267).
  final int? number;

  /// Chemin du fichier audio arabe dans le dépôt Adhkar-json (« /audio/75.mp3 »).
  final String? audio;

  final String translit;
  final String french;

  /// Consigne du livre (« Réciter cent fois le matin : »…).
  final String note;
  final String source;

  Dhikr withFrench(Map<String, dynamic>? f) => f == null
      ? this
      : Dhikr(
          id: id,
          text: text,
          count: count,
          number: number,
          audio: audio,
          translit: (f['t'] ?? '') as String,
          french: fixHonorifics((f['f'] ?? '') as String),
          note: fixHonorifics((f['n'] ?? '') as String),
          source: fixHonorifics((f['r'] ?? '') as String),
        );
}

/// Un chapitre du Hisn al-Muslim (ex. « Matin et soir »).
class AdhkarCategory {
  const AdhkarCategory({required this.id, required this.arabicTitle, required this.items, this.bookTitle});
  final int id;
  final String arabicTitle;
  final List<Dhikr> items;

  /// Titre du chapitre dans la traduction française du livre.
  final String? bookTitle;

  /// Titre français : titre court pour les chapitres courants, sinon celui du livre.
  String? get frenchTitle => adhkarFrenchTitles[id] ?? bookTitle;
  String get title => frenchTitle ?? arabicTitle;
}

/// Titres français des chapitres courants (numéros du fichier source).
const adhkarFrenchTitles = <int, String>{
  1: 'Matin et soir',
  2: 'Avant de dormir',
  3: 'Au réveil',
  4: 'En entrant aux toilettes',
  5: 'En sortant des toilettes',
  6: 'Avant les ablutions',
  7: 'Après les ablutions',
  8: 'En sortant de la maison',
  9: 'En entrant à la maison',
  10: 'En allant à la mosquée',
  11: 'En entrant à la mosquée',
  12: 'En sortant de la mosquée',
  13: 'Pendant l\'appel à la prière',
  18: 'Invocation d\'ouverture de la prière',
  27: 'Après la prière',
  28: 'Prière de consultation (istikhâra)',
  32: 'Qunût du witr',
  34: 'Soucis et tristesse',
  35: 'Détresse',
  41: 'Pour rembourser une dette',
  44: 'Après avoir commis un péché',
  49: 'En visitant un malade',
  53: 'Frappé par un malheur',
  55: 'Prière funéraire',
  60: 'Visite des tombes',
  64: 'Quand il pleut',
  67: 'À la vue de la nouvelle lune',
  68: 'Rupture du jeûne',
  69: 'Avant de manger',
  70: 'Après le repas',
  77: 'Éternuement',
  82: 'Colère',
  85: 'Expiation d\'une assemblée',
  95: 'En montant en véhicule',
  96: 'Voyage',
  105: 'Retour de voyage',
  129: 'Demande de pardon et repentir',
  130: 'Tasbîh, tahmîd, tahlîl et takbîr',
};

class AdhkarException implements Exception {
  const AdhkarException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Invocations du Hisn al-Muslim (Sa'îd al-Qahtânî), fichier libre
/// « Adhkar-json » (github.com/rn0x/Adhkar-json) servi par jsDelivr.
/// Téléchargé une fois puis gardé : <support>/adhkar/adhkar.json
class AdhkarRepository {
  AdhkarRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  List<AdhkarCategory>? _memory;

  static const _base = 'https://cdn.jsdelivr.net/gh/rn0x/Adhkar-json@main';
  static const _url = '$_base/adhkar.json';

  /// Traduction française et phonétique (édition Osoul, IslamHouse.com),
  /// extraites telles quelles du livre : content/adhkar du dépôt de l'appli.
  static const _frUrl = 'https://raw.githubusercontent.com/qalam-code/ekitabay/main/content/adhkar/fr-hisn.json';
  static const frenchCredit = 'Traduction et phonétique : La citadelle du musulman, '
      'édition française Osoul (2025), diffusée gratuitement par IslamHouse.com.';

  Future<File> _file() async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/adhkar/adhkar.json');
  }

  Future<List<AdhkarCategory>> categories() async {
    if (_memory != null) return _memory!;
    final file = await _file();
    String body;
    if (await file.exists()) {
      body = await file.readAsString();
    } else {
      final res = await _client.get(Uri.parse(_url)).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw AdhkarException('Le serveur a répondu ${res.statusCode}.');
      }
      body = utf8.decode(res.bodyBytes);
      await file.parent.create(recursive: true);
      await file.writeAsString(body);
    }
    final fr = await _french();
    final frItems = (fr?['d'] as Map<String, dynamic>?) ?? const {};
    final frChapters = (fr?['chapters'] as List?)?.cast<String>() ?? const <String>[];
    final list = <AdhkarCategory>[];
    for (final c in json.decode(body) as List) {
      final items = <Dhikr>[
        for (final d in (c['array'] as List? ?? const []))
          Dhikr(
            id: (d['id'] as num).toInt(),
            text: ((d['text'] ?? '') as String).trim(),
            count: ((d['count'] as num?) ?? 1).toInt().clamp(1, 1000),
            number: int.tryParse('${d['filename'] ?? ''}'),
            audio: d['audio'] as String?,
          ).let((x) => x.withFrench(frItems['${x.number}'] as Map<String, dynamic>?)),
      ];
      String? bookTitle;
      for (final d in items) {
        final ch = (frItems['${d.number}'] as Map<String, dynamic>?)?['c'];
        if (ch is num && ch < frChapters.length) {
          bookTitle = frChapters[ch.toInt()];
          break;
        }
      }
      list.add(AdhkarCategory(
        id: (c['id'] as num).toInt(),
        arabicTitle: ((c['category'] ?? '') as String).trim(),
        items: items,
        bookTitle: bookTitle,
      ));
    }
    _memory = list;
    return list;
  }

  Future<File> _frFile() async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/adhkar/fr-hisn.json');
  }

  /// Traduction française : téléchargée avec les invocations, sans bloquer
  /// l'arabe si elle n'est pas disponible (hors ligne…).
  Future<Map<String, dynamic>?> _french() async {
    try {
      final file = await _frFile();
      if (await file.exists()) return json.decode(await file.readAsString()) as Map<String, dynamic>;
      final res = await _client.get(Uri.parse(_frUrl)).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return null;
      final body = utf8.decode(res.bodyBytes);
      final data = json.decode(body) as Map<String, dynamic>;
      await file.parent.create(recursive: true);
      await file.writeAsString(body);
      return data;
    } catch (e) {
      return null;
    }
  }

  /// Audio arabe d'une invocation : téléchargé à la première écoute, puis gardé
  /// (<support>/adhkar/audio/75.mp3).
  Future<File> audioFile(Dhikr d) async {
    final path = d.audio;
    if (path == null || path.isEmpty) throw const AdhkarException('Pas d\'audio pour cette invocation.');
    final support = await getApplicationSupportDirectory();
    final file = File('${support.path}/adhkar/audio/${path.split('/').last}');
    if (await file.exists() && await file.length() > 0) return file;
    final res = await _client.get(Uri.parse('$_base${path.startsWith('/') ? '' : '/'}$path'))
        .timeout(const Duration(seconds: 60));
    if (res.statusCode != 200) throw AdhkarException('Le serveur a répondu ${res.statusCode}.');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(res.bodyBytes);
    return file;
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
