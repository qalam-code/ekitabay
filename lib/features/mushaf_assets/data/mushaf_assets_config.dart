import 'dart:ui';

/// Constantes des images des pages (Mushaf de Médine 1441).
///
/// L'adresse, l'empreinte et la taille de l'archive sont dans
/// lib/core/riwaya/riwaya_config.dart.
class MushafAssetsConfig {
  MushafAssetsConfig._();

  static const int pageCount = 604;

  /// Dimensions des images : les coordonnées de ayah_boxes_hafs.json
  /// sont exprimées dans ce repère.
  static const int imageWidth = 1304;
  static const int imageHeight = 1816;

  static String pageFileName(int page) =>
      'page_${page.toString().padLeft(3, '0')}.png';

  /// Partie utile de l'image : le cadre décoratif, sans les marges blanches.
  /// Mesurée sur les 604 pages : le cadre est décalé entre pages paires et
  /// impaires (marge de reliure), et les pages 1-2 ont leur propre enluminure.
  static Rect cropFor(int page) {
    if (page <= 2) return const Rect.fromLTRB(88, 145, 1216, 1670);
    return page.isOdd
        ? const Rect.fromLTRB(84, 94, 1174, 1721)
        : const Rect.fromLTRB(128, 94, 1219, 1721);
  }
}
