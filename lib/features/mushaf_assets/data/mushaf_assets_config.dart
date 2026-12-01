/// Constantes des images des pages : version sobre du Mushaf de Médine 1441
/// (zone de texte seule, sans cadre, enluminures ni filet).
///
/// L'adresse, l'empreinte et la taille de l'archive sont dans
/// lib/core/riwaya/riwaya_config.dart.
class MushafAssetsConfig {
  MushafAssetsConfig._();

  static const int pageCount = 604;

  /// Dimensions des images : les coordonnées de ayah_boxes_hafs.json
  /// sont exprimées dans ce repère.
  static const int imageWidth = 960;
  static const int imageHeight = 1500;

  static String pageFileName(int page) =>
      'page_${page.toString().padLeft(3, '0')}.png';
}
