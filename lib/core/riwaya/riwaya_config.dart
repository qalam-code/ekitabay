/// Configuration du Mushaf : images, coordonnées, index, audio.
///
/// L'application ne propose que Hafs ʿan ʿĀsim (Mushaf de Médine 1441 du
/// complexe du roi Fahd). La structure permet d'ajouter une autre riwaya plus
/// tard : il suffit d'ajouter une configuration à [all].
class RiwayaConfig {
  const RiwayaConfig({
    required this.id,
    required this.name,
    required this.arabicName,
    required this.description,
    required this.assetsVersion,
    required this.archiveUrl,
    required this.archiveSha256,
    required this.archiveSizeBytes,
    required this.boxesAsset,
    required this.surahsAsset,
    required this.totalAyahs,
    required this.reciterName,
    required this.mp3quranReadId,
    required this.audioFolder,
  });

  final String id;
  final String name;
  final String arabicName;
  final String description;

  /// Dossier local des pages ; change à chaque nouvelle version des images.
  final String assetsVersion;
  final String archiveUrl;
  final String archiveSha256;
  final int archiveSizeBytes;

  /// Coordonnées des versets et index des sourates, embarqués dans l'application.
  final String boxesAsset;
  final String surahsAsset;
  final int totalAyahs;

  /// Récitation par sourate (mp3quran.net) avec minutage verset par verset.
  final String reciterName;
  final int mp3quranReadId;
  final String audioFolder;

  String audioUrl(int surah) => '$audioFolder${surah.toString().padLeft(3, '0')}.mp3';

  String timingUrl(int surah) =>
      'https://www.mp3quran.net/api/v3/ayat_timing?surah=$surah&read=$mp3quranReadId';

  static const _release =
      'https://github.com/qalam-code/ayahpainter-douri-assets/releases/download/v1.0.0';

  static const hafs = RiwayaConfig(
    id: 'hafs',
    name: 'Mushaf de Médine · Hafs',
    arabicName: 'حفص عن عاصم',
    description: 'Mushaf de Médine (complexe du roi Fahd, 1441 H), riwaya Hafs ʿan ʿĀsim.',
    // Le préfixe « hafs_ » fait supprimer l'ancienne version des pages après installation.
    assetsVersion: 'hafs_madinah_v1',
    archiveUrl: '$_release/hafs_madinah_v1.zip',
    archiveSha256: 'cdbb5ba288270fde4728633a8ecaae181ca37be004c3040947361d1fd8c02ac6',
    archiveSizeBytes: 112340983,
    boxesAsset: 'assets/data/ayah_boxes_hafs.json',
    surahsAsset: 'assets/data/hafs_surahs.json',
    totalAyahs: 6236,
    reciterName: 'Mishary Rashid Alafasy',
    mp3quranReadId: 123,
    audioFolder: 'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/',
  );

  static const all = [hafs];

  static RiwayaConfig? byId(String? id) {
    for (final r in all) {
      if (r.id == id) return r;
    }
    return null;
  }
}
