import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/riwaya/riwaya_config.dart';
import 'models/mushaf_models.dart';

/// Données du Mushaf embarquées dans l'application :
///   assets/data/ayah_boxes_<riwaya>.json  boîtes des versets par page
///   assets/data/<riwaya>_surahs.json      index des 114 sourates
class MushafRepository {
  static const int pageCount = 604;

  List<MushafPageLayout> _pages = const [];
  List<MushafSurah> _surahs = const [];
  Map<int, int> _firstPageOfSerial = const {};
  String? _loadedId;

  List<MushafSurah> get surahs => _surahs;

  Future<void> load(RiwayaConfig riwaya) async {
    if (_loadedId == riwaya.id) return;
    final boxes = await rootBundle.loadString(riwaya.boxesAsset);
    final surahs = await rootBundle.loadString(riwaya.surahsAsset);
    // Décodage (environ 870 Ko) hors du thread UI.
    final parsed = await compute(_parse, [boxes, surahs]);
    _pages = parsed.pages;
    _surahs = parsed.surahs;
    _firstPageOfSerial = parsed.firstPage;
    _loadedId = riwaya.id;
  }

  MushafPageLayout layout(int page) => _pages[page - 1];

  /// Première page sur laquelle apparaît le verset [serial].
  int pageOf(int serial) => _firstPageOfSerial[serial] ?? 1;

  /// Sourate et numéro de verset correspondant au numéro en série.
  AyahRef refOf(int serial) {
    var lo = 0, hi = _surahs.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (_surahs[mid].firstSerial <= serial) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    final s = _surahs[lo];
    return AyahRef(s, serial - s.firstSerial + 1, serial);
  }

  /// Sourate affichée en titre pour une page : celle du premier verset de la page.
  MushafSurah surahForPage(int page) {
    final ayahs = layout(page).ayahs;
    if (ayahs.isEmpty) return _surahs.first;
    return refOf(ayahs.first.serial).surah;
  }
}

class _Parsed {
  _Parsed(this.pages, this.surahs, this.firstPage);
  final List<MushafPageLayout> pages;
  final List<MushafSurah> surahs;
  final Map<int, int> firstPage;
}

_Parsed _parse(List<String> input) {
  final boxesDoc = json.decode(input[0]) as Map<String, dynamic>;
  final pages = <MushafPageLayout>[];
  final firstPage = <int, int>{};
  for (final p in boxesDoc['pages'] as List) {
    final page = p['page'] as int;
    final ayahs = <PageAyah>[];
    for (final a in p['ayahs'] as List) {
      final boxes = [
        for (final b in a['bounding_boxes'] as List)
          AyahBox.fromJson(b as Map<String, dynamic>)
      ];
      if (boxes.isEmpty) continue;
      final serial = a['ayah_serial'] as int;
      ayahs.add(PageAyah(serial, boxes));
      firstPage.putIfAbsent(serial, () => page);
    }
    pages.add(MushafPageLayout(page, ayahs));
  }
  final surahs = [
    for (final s in json.decode(input[1]) as List)
      MushafSurah.fromJson(s as Map<String, dynamic>)
  ];
  return _Parsed(pages, surahs, firstPage);
}
