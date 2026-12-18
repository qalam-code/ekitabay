import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/riwaya/riwaya_config.dart';
import 'models/mushaf_models.dart';

/// Données du Mushaf embarquées dans l'application :
///   assets/data/<riwaya>_pages.json       premier et dernier verset de chaque page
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
    final boxes = await rootBundle.loadString(riwaya.pagesAsset);
    final surahs = await rootBundle.loadString(riwaya.surahsAsset);
    // Décodage hors du thread UI.
    final parsed = await compute(_parse, [boxes, surahs]);
    _pages = parsed.pages;
    _surahs = parsed.surahs;
    _firstPageOfSerial = parsed.firstPage;
    _basePages = _pages;
    _baseFirstPage = _firstPageOfSerial;
    _loadedId = riwaya.id;
    if (_override != null) useRanges(_override);
  }

  // --- Découpage d'une autre édition (Mushaf V1, impression de 1405) --------
  List<MushafPageLayout> _basePages = const [];
  Map<int, int> _baseFirstPage = const {};
  List<List<int>>? _override;

  /// Remplace le découpage des pages (premier et dernier verset de chaque
  /// page) par celui d'une autre édition ; null revient au découpage
  /// d'origine (assets/data/<riwaya>_pages.json).
  void useRanges(List<List<int>>? ranges) {
    _override = ranges;
    if (_basePages.isEmpty) return; // appliqué au chargement
    if (ranges == null || ranges.length != pageCount) {
      _pages = _basePages;
      _firstPageOfSerial = _baseFirstPage;
      return;
    }
    final parsed = _fromRanges(ranges);
    _pages = parsed.$1;
    _firstPageOfSerial = parsed.$2;
  }

  /// Première page du verset [serial] (sourate : page de son premier verset).
  int startPageOf(MushafSurah s) => pageOf(s.firstSerial);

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

(List<MushafPageLayout>, Map<int, int>) _fromRanges(List<List<int>> ranges) {
  final pages = <MushafPageLayout>[];
  final firstPage = <int, int>{};
  var page = 0;
  for (final r in ranges) {
    page++;
    pages.add(MushafPageLayout(page, [
      for (var serial = r[0]; serial <= r[1]; serial++) PageAyah(serial, const []),
    ]));
    for (var serial = r[0]; serial <= r[1]; serial++) {
      firstPage.putIfAbsent(serial, () => page);
    }
  }
  return (pages, firstPage);
}

class _Parsed {
  _Parsed(this.pages, this.surahs, this.firstPage);
  final List<MushafPageLayout> pages;
  final List<MushafSurah> surahs;
  final Map<int, int> firstPage;
}

_Parsed _parse(List<String> input) {
  final doc = json.decode(input[0]) as Map<String, dynamic>;
  final pages = <MushafPageLayout>[];
  final firstPage = <int, int>{};
  var page = 0;
  for (final r in doc['pages'] as List) {
    page++;
    final first = (r[0] as num).toInt(), last = (r[1] as num).toInt();
    pages.add(MushafPageLayout(page, [
      for (var serial = first; serial <= last; serial++) PageAyah(serial, const []),
    ]));
    for (var serial = first; serial <= last; serial++) {
      firstPage.putIfAbsent(serial, () => page);
    }
  }
  final surahs = [
    for (final s in json.decode(input[1]) as List)
      MushafSurah.fromJson(s as Map<String, dynamic>)
  ];
  return _Parsed(pages, surahs, firstPage);
}
