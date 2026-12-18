import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mushaf_repository.dart';
import 'mushaf_text_repository.dart';

/// Édition du Mushaf affichée : Médine 1441 (V2, par défaut) ou Médine 1405
/// (V1, trait plus épais). Change à la fois les polices et les mots
/// (MushafTextRepository) et le découpage des pages (MushafRepository), pour
/// que marque-pages, reprise, audio et surlignages tombent sur la bonne page.
class MushafEdition extends ChangeNotifier {
  MushafEdition({required this.mushaf, required this.text});

  final MushafRepository mushaf;
  final MushafTextRepository text;

  static const _key = 'mushaf_edition_v1';

  String get current => text.edition;
  bool get isV1 => text.isV1;

  /// Au démarrage (après le chargement du Mushaf) : reprend l'édition choisie
  /// si son pack est bien là ; sinon reste en V2.
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_key) == MushafTextRepository.editionV1) {
      if (await apply(MushafTextRepository.editionV1, save: false) != null) {
        await prefs.setString(_key, MushafTextRepository.editionV2);
      }
    }
  }

  /// Passe à l'édition [edition] (déjà téléchargée). Renvoie un message
  /// d'erreur, ou null.
  Future<String?> apply(String edition, {bool save = true}) async {
    if (edition == MushafTextRepository.editionV1) {
      final ranges = await text.rangesV1();
      if (ranges == null) return 'Le Mushaf de 1405 n\'est pas encore téléchargé.';
      mushaf.useRanges(ranges);
      text.setEdition(MushafTextRepository.editionV1);
    } else {
      mushaf.useRanges(null);
      text.setEdition(MushafTextRepository.editionV2);
    }
    if (save) {
      await (await SharedPreferences.getInstance()).setString(_key, edition);
    }
    notifyListeners();
    return null;
  }
}
