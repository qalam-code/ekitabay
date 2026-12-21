import 'dart:async';

import 'package:get_it/get_it.dart';
import 'package:just_audio/just_audio.dart';

import 'core/riwaya/riwaya_provider.dart';
import 'features/hadith/data/hadeethenc_repository.dart';
import 'features/bookmarks/bookmarks_provider.dart';
import 'features/mushaf/data/highlights_repository.dart';
import 'features/mushaf/data/mushaf_text_repository.dart';
import 'features/mushaf/data/mushaf_repository.dart';
import 'features/mushaf/presentation/providers/highlights_provider.dart';
import 'features/mushaf_assets/data/mushaf_assets_repository.dart';
import 'features/mushaf_assets/presentation/providers/mushaf_assets_provider.dart';
import 'features/mushaf_audio/data/audio_cache_repository.dart';
import 'features/mushaf_audio/data/audio_download_manager.dart';
import 'features/mushaf/data/mushaf_edition.dart';
import 'core/review/review_store.dart';
import 'features/hifz/data/review_schedule.dart';
import 'features/mushaf_audio/data/ayah_timing_repository.dart';
import 'features/mushaf_audio/data/reciter_repository.dart';
import 'features/mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import 'features/translation/data/translation_repository.dart';
import 'features/adhkar/data/adhkar_repository.dart';
import 'features/arabic/data/arabic_content_repository.dart';
import 'features/arabic/data/arabic_speaker.dart';
import 'features/adhkar/presentation/adhkar_provider.dart';
import 'features/hadith/data/hadith_repository.dart';
import 'features/hifz/data/recitation_model_repository.dart';
import 'features/hifz/presentation/hifz_provider.dart';
import 'features/tajwid/data/tajwid_audio_repository.dart';
import 'features/tajwid/data/tajwid_repository.dart';
import 'features/tajwid/presentation/tajwid_provider.dart';
import 'features/usul/data/usul_repository.dart';
import 'features/fiqh/data/fiqh_content.dart';
import 'features/wird/data/wird.dart';
import 'core/notifications/notification_service.dart';
import 'features/usul/presentation/usul_provider.dart';
import 'features/hadith/presentation/hadith_provider.dart';
import 'features/tafsir/data/tafsir_repository.dart';
import 'features/tafsir/presentation/tafsir_provider.dart';
import 'features/translation/presentation/providers/translation_provider.dart';
import 'core/theme/palette.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // --- Pages du Mushaf (téléchargées au premier lancement) ---
  sl.registerLazySingleton(() => MushafAssetsRepository());
  sl.registerLazySingleton(() => MushafAssetsProvider(repository: sl()));

  // --- Mushaf de la riwaya choisie : boîtes des versets et index des sourates ---
  sl.registerLazySingleton(() => MushafRepository());

  // --- Surlignages personnels (sauvegardés sur l'appareil) ---
  sl.registerLazySingleton(() => HighlightsRepository());
  sl.registerLazySingleton(() => HighlightsProvider(repository: sl()));

  // --- Audio verset par verset (Alafasy, mp3quran) ---
  sl.registerLazySingleton(() => AudioPlayer());
  sl.registerLazySingleton(() => AyahTimingRepository());
  sl.registerLazySingleton(() => ReciterRepository());
  sl.registerLazySingleton(() => AudioCacheRepository());
  // Téléchargements de l'audio des sourates (continuent hors du lecteur).
  sl.registerLazySingleton(() => AudioDownloadManager(cache: sl(), notifications: sl()));
  sl.registerLazySingleton(
    () => MushafAudioProvider(player: sl(), timings: sl(), mushaf: sl(), audioCache: sl(), downloads: sl()),
  );

  // --- Marque-pages et dernière page lue ---
  sl.registerLazySingleton(() => BookmarksProvider());

  // --- Lecture avec traduction (texte arabe + traduction, téléchargés au premier choix) ---
  sl.registerLazySingleton(() => TranslationRepository());
  sl.registerLazySingleton(() => TranslationProvider(repository: sl()));

  // --- Tafsir (Ibn Kathir par défaut), téléchargé verset par verset ---
  sl.registerLazySingleton(() => TafsirRepository());
  sl.registerLazySingleton(() => TafsirProvider(repository: sl(), translation: sl()));

  // --- Module Hadith (40 hadiths de Nawawi) ---
  sl.registerLazySingleton(() => HadithRepository());
  sl.registerLazySingleton(() => HadithProvider(repository: sl()));

  // --- Module Invocations (Hisn al-Muslim) ---
  sl.registerLazySingleton(() => AdhkarRepository());
  sl.registerLazySingleton(() => AdhkarProvider(repository: sl()));

  // --- Module Mémorisation du Coran ---
  sl.registerLazySingleton(() => HifzProvider(texts: sl()));

  // --- Module Tajwid ---
  // IA de reconnaissance de la récitation (Mémorisation), téléchargée au besoin.
  sl.registerLazySingleton(() => RecitationModelRepository());
  sl.registerLazySingleton(() => TajwidRepository());
  // Audio des exemples : verset par verset, avec le minutage de chaque mot.
  sl.registerLazySingleton(() => TajwidAudioRepository());
  sl.registerLazySingleton(() => TajwidProvider(repository: sl()));

  // --- Module Usul : textes arabes (OpenITI) et traductions (IslamHouse) ---
  sl.registerLazySingleton(() => UsulRepository());
  sl.registerLazySingleton(() => UsulProvider(repository: sl()));

  // --- Module Fiqh : leçons (GitHub, content/fiqh) ; livres lus avec le lecteur Usul ---
  sl.registerLazySingleton(() => FiqhContentRepository());

  // --- Rappels (notifications locales) et wirds de l'utilisateur ---
  sl.registerLazySingleton(() => NotificationService());
  sl.registerLazySingleton(() => WirdProvider());

  // --- Module Arabe : prononciation par la voix du téléphone ---
  sl.registerLazySingleton(() => ArabicSpeaker());
  // Leçons et Ājurrūmiyya, téléchargées depuis GitHub (dossier content/arabic).
  sl.registerLazySingleton(() => ArabicContentRepository());

  // --- Configuration du Mushaf (Hafs) ---
  sl.registerLazySingleton(() => RiwayaProvider(
        mushaf: sl(),
        assets: sl(),
        highlights: sl(),
        audio: sl(),
      ));

  // Charge le Mushaf Hafs (seule riwaya proposée).
  // Apparence (jour / nuit) avant le premier écran.
  await Palette.instance.restore();
  sl.registerLazySingleton(() => MushafTextRepository());
  sl.registerLazySingleton(() => MushafEdition(mushaf: sl(), text: sl()));
  await sl<RiwayaProvider>().restore();
  // Édition du Mushaf choisie (V2 par défaut, ou V1 si son pack est là).
  await sl<MushafEdition>().restore();
  await sl<TranslationProvider>().restore();
  await sl<MushafAudioProvider>().restoreReciter();
  // Audio des anciens récitateurs (quran.com, mp3quran) : ne sert plus.
  unawaited(sl<AudioCacheRepository>().cleanObsolete());
  await sl<BookmarksProvider>().restore();
  await sl<TafsirProvider>().restore();
  await sl<HadithProvider>().restore();
  await sl<AdhkarProvider>().restore();
  await sl<HifzProvider>().restore();
  await sl<TajwidProvider>().restore();
  await sl<UsulProvider>().restore();
  await sl<WirdProvider>().restore();
  // Révisions espacées (cours et mémorisation) : calendrier sur l'appareil.
  await ReviewStore.instance.load();
  await ReviewSchedule.instance.load();
  // Une révision faite change les rappels « Révisions du jour » : on les
  // reprogramme, une fois les révisions terminées (quelques secondes après).
  Timer? reviewTimer;
  void reviewChanged() {
    reviewTimer?.cancel();
    reviewTimer = Timer(const Duration(seconds: 5), () => sl<NotificationService>().reschedule());
  }
  ReviewStore.instance.addListener(reviewChanged);
  ReviewSchedule.instance.addListener(reviewChanged);
  sl<WirdProvider>().onChanged = () => sl<NotificationService>().reschedule();
  // La traduction par défaut se prépare en arrière-plan dès le démarrage.
  unawaited(sl<TranslationProvider>().prefetchDefault());
  // Hadith du jour : le fichier de l'année est reçu une fois, en arrière-plan.
  unawaited(HadeethEncRepository.instance.daily().then((_) {
    // reçu à l'instant : les notifications passent aux hadiths expliqués
    if (HadeethEncRepository.instance.downloadedNow) sl<NotificationService>().reschedule();
  }, onError: (_) {}));
  await sl<NotificationService>().init();
}
