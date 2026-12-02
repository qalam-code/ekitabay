import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';

/// Un dhikr : texte arabe et nombre de répétitions.
class Dhikr {
  const Dhikr({required this.id, required this.text, required this.count});
  final int id;
  final String text;
  final int count;
}

/// Un chapitre du Hisn al-Muslim (ex. « Matin et soir »).
class AdhkarCategory {
  const AdhkarCategory({required this.id, required this.arabicTitle, required this.items});
  final int id;
  final String arabicTitle;
  final List<Dhikr> items;

  /// Titre français pour les chapitres les plus utilisés (sinon null).
  String? get frenchTitle => adhkarFrenchTitles[id];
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

  static const _url = 'https://cdn.jsdelivr.net/gh/rn0x/Adhkar-json@main/adhkar.json';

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
    final list = [
      for (final c in json.decode(body) as List)
        AdhkarCategory(
          id: (c['id'] as num).toInt(),
          arabicTitle: ((c['category'] ?? '') as String).trim(),
          items: [
            for (final d in (c['array'] as List? ?? const []))
              Dhikr(
                id: (d['id'] as num).toInt(),
                text: ((d['text'] ?? '') as String).trim(),
                count: ((d['count'] as num?) ?? 1).toInt().clamp(1, 1000),
              ),
          ],
        ),
    ];
    _memory = list;
    return list;
  }
}
