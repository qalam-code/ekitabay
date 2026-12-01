import 'package:get_it/get_it.dart';
import 'package:just_audio/just_audio.dart';

import 'core/riwaya/riwaya_provider.dart';
import 'features/mushaf/data/highlights_repository.dart';
import 'features/mushaf/data/mushaf_repository.dart';
import 'features/mushaf/presentation/providers/highlights_provider.dart';
import 'features/mushaf_assets/data/mushaf_assets_repository.dart';
import 'features/mushaf_assets/presentation/providers/mushaf_assets_provider.dart';
import 'features/mushaf_audio/data/ayah_timing_repository.dart';
import 'features/mushaf_audio/presentation/providers/mushaf_audio_provider.dart';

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
  sl.registerLazySingleton(
    () => MushafAudioProvider(player: sl(), timings: sl(), mushaf: sl()),
  );

  // --- Configuration du Mushaf (Hafs) ---
  sl.registerLazySingleton(() => RiwayaProvider(
        mushaf: sl(),
        assets: sl(),
        highlights: sl(),
        audio: sl(),
      ));

  // Charge le Mushaf Hafs (seule riwaya proposée).
  await sl<RiwayaProvider>().restore();
}
