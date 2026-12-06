import '../../features/hadith/data/hadith_repository.dart';
import '../../features/mushaf/data/models/mushaf_models.dart';
import 'share_content.dart';

/// Contenu de partage d'un verset.
ShareContent verseShareContent(
  AyahRef ref, {
  required String arabic,
  required String translation,
  String label = 'Verset',
}) =>
    ShareContent(
      kind: ShareKind.verse,
      label: label,
      arabic: arabic,
      translation: translation,
      refShort: '${ref.surah.englishName} · ${ref.surah.number}:${ref.ayah}',
      refLong: 'Sourate ${ref.surah.englishName}, verset ${ref.ayah}',
      serial: ref.serial,
      surahNumber: ref.surah.number,
      ayah: ref.ayah,
      surahName: ref.surah.englishName,
      surahArabic: ref.surah.name,
    );

/// Contenu de partage d'un hadith.
ShareContent hadithShareContent(HadithCollection c, Hadith h, {String label = 'Hadith'}) => ShareContent(
      kind: ShareKind.hadith,
      label: label,
      arabic: h.arabic.trim(),
      translation: h.translation.trim(),
      refShort: '${c.title} · n° ${h.label}',
      refLong: '${c.title}, n° ${h.label}${h.grades.isNotEmpty ? ' (${h.grades.first})' : ''}',
    );

/// Contenu de partage d'une invocation de Ḥiṣn al-Muslim.
ShareContent dhikrShareContent(String text, String chapter,
        {String label = 'Invocation', String translation = ''}) =>
    ShareContent(
      kind: ShareKind.dhikr,
      label: label,
      arabic: text.trim(),
      translation: translation.trim(),
      refShort: 'Ḥiṣn al-Muslim',
      refLong: 'Ḥiṣn al-Muslim, $chapter',
    );
