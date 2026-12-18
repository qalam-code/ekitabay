import 'dart:async';

import 'package:flutter/foundation.dart';

import 'mushaf_repository.dart';
import 'mushaf_text_repository.dart';

/// Édition du Mushaf : seule l'impression de Médine 1405 (V1, trait épais)
/// est gardée. Elle change à la fois les polices et les mots
/// (MushafTextRepository) et le découpage des pages (MushafRepository), pour
/// que marque-pages, reprise, audio et surlignages tombent sur la bonne page.
///
/// Passage sans coupure pour ceux qui ont l'édition 1441 (V2) : ils la
/// gardent tant que le pack 1405 n'est pas téléchargé (en arrière-plan) ;
/// ensuite l'application passe en 1405 et efface l'ancien pack.
class MushafEdition extends ChangeNotifier {
  MushafEdition({required this.mushaf, required this.text});

  final MushafRepository mushaf;
  final MushafTextRepository text;

  bool _rangesApplied = false;
  bool _migrating = false;

  String get current => text.edition;
  bool get isV1 => text.isV1;

  /// Au démarrage, après le chargement du Mushaf.
  Future<void> restore() async {
    if (await text.isInstalled(MushafTextRepository.editionV1)) {
      await _useV1();
      unawaited(text.deleteEdition(MushafTextRepository.editionV2));
    } else if (await text.isInstalled(MushafTextRepository.editionV2)) {
      // Ancienne installation : on lit en 1441 le temps de télécharger 1405.
      unawaited(_migrate());
    } else {
      // Nouvelle installation : l'écran de téléchargement prend le pack 1405 ;
      // son découpage est appliqué dès qu'il est installé.
      text.setEdition(MushafTextRepository.editionV1);
      text.addListener(_onInstalled);
    }
  }

  Future<void> _onInstalled() async {
    if (_rangesApplied || !text.isV1 || !text.installed) return;
    text.removeListener(_onInstalled);
    await _useV1();
  }

  Future<bool> _useV1() async {
    final ranges = await text.rangesV1();
    if (ranges == null) return false;
    mushaf.useRanges(ranges);
    text.setEdition(MushafTextRepository.editionV1);
    // L'écran d'accueil attend de savoir si le pack est là : on le vérifie
    // tout de suite (sinon il resterait vide après le changement).
    await text.check();
    _rangesApplied = true;
    notifyListeners();
    return true;
  }

  /// Télécharge le pack 1405 en arrière-plan, puis passe dessus et efface
  /// l'ancien. En cas d'échec (hors ligne…), on réessaiera au prochain
  /// lancement : la lecture continue en 1441 en attendant.
  Future<void> _migrate() async {
    if (_migrating) return;
    _migrating = true;
    try {
      final error = await text.downloadEdition(MushafTextRepository.editionV1);
      if (error != null) return;
      if (await _useV1()) {
        await text.deleteEdition(MushafTextRepository.editionV2);
      }
    } finally {
      _migrating = false;
    }
  }
}
