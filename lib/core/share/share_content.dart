/// Lien de téléchargement affiché dans chaque partage (signature eKitabay).
/// À remplacer par le lien du Play Store quand l'application y sera publiée.
/// Téléchargement direct de l'APK de la dernière version publiée sur GitHub.
/// Chaque release doit joindre le fichier sous le nom exact « ekitabay.apk ».
const kAppLink = 'https://github.com/qalam-code/ekitabay/releases/latest/download/ekitabay.apk';
const kAppLinkLabel = 'github.com/qalam-code/ekitabay';
const kAppTagline = 'Coran · Hadith · Mémorisation';

/// Version affichée dans « À propos » (à changer avec pubspec.yaml).
const kAppVersion = '1.0.2';

enum ShareKind { verse, hadith, dhikr }

/// Ce qui est partagé : un verset, un hadith ou une invocation, avec ses références.
class ShareContent {
  const ShareContent({
    required this.kind,
    required this.label,
    required this.arabic,
    required this.translation,
    required this.refShort,
    required this.refLong,
    this.serial,
    this.surahNumber,
    this.ayah,
    this.surahName,
    this.surahArabic,
  });

  final ShareKind kind;

  /// Bandeau du haut : « Verset du jour », « Verset », « Hadith du jour »…
  final String label;
  final String arabic;
  final String translation;

  /// Référence courte (« Ar-Raʿd · 13:28 », « an-Nawawī · n° 1 »).
  final String refShort;

  /// Référence complète (« Sourate Ar-Raʿd, verset 28 », source d'un hadith).
  final String refLong;

  /// Numéro du verset dans le Coran (1 à 6236) : son audio pour la vidéo.
  final int? serial;
  final int? surahNumber;
  final int? ayah;
  final String? surahName;
  final String? surahArabic;

  bool get isVerse => kind == ShareKind.verse;

  /// Partage en texte, toujours signé.
  String asText({bool withTranslation = true, bool withArabic = true}) {
    final b = StringBuffer()..writeln(label);
    final showArabic = withArabic || !withTranslation || translation.isEmpty;
    if (showArabic && arabic.isNotEmpty) b..writeln()..writeln(arabic);
    if (withTranslation && translation.isNotEmpty) b..writeln()..writeln('« $translation »');
    b
      ..writeln()
      ..writeln('— $refLong')
      ..writeln()
      ..writeln('Partagé avec eKitabay · $kAppTagline')
      ..write(kAppLink);
    return b.toString();
  }
}

/// Ajoute la signature eKitabay à un texte copié ou partagé.
String withSignature(String text) => '$text\n\nPartagé avec eKitabay · $kAppTagline\n$kAppLink';
