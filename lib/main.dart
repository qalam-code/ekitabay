import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';
import 'package:ekitabay/core/riwaya/riwaya_choice_page.dart';
import 'package:ekitabay/core/riwaya/riwaya_provider.dart';
import 'package:ekitabay/features/mushaf/presentation/providers/highlights_provider.dart';
import 'package:ekitabay/features/mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import 'package:ekitabay/injection_container.dart';
import 'package:ekitabay/features/tafsir/presentation/tafsir_provider.dart';
import 'package:ekitabay/features/hadith/presentation/hadith_provider.dart';
import 'package:ekitabay/features/adhkar/presentation/adhkar_provider.dart';
import 'package:ekitabay/features/hifz/presentation/hifz_provider.dart';
import 'package:ekitabay/features/tajwid/presentation/tajwid_provider.dart';
import 'package:ekitabay/features/usul/presentation/usul_provider.dart';
import 'package:ekitabay/features/wird/data/wird.dart';
import 'package:ekitabay/features/bookmarks/bookmarks_provider.dart';
import 'package:ekitabay/features/translation/presentation/providers/translation_provider.dart';
import 'package:ekitabay/features/mushaf_assets/presentation/providers/mushaf_assets_provider.dart';
import 'core/theme/fonts.dart';

void main() async {
  // Indispensable pour l'accès aux assets et aux plugins (Audio/PathProvider)
  WidgetsFlutterBinding.ensureInitialized();
  // Récitation en arrière-plan (écran éteint, autre application) : service de
  // lecture avec notification. Doit précéder la création de l'AudioPlayer.
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.qalamcode.ekitabay.recitation',
    androidNotificationChannelName: 'Récitation',
    androidNotificationOngoing: true,
  );
  // Initialisation du Service Locator (GetIt)
  await init();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // On récupère l'instance du Provider déjà injectée par GetIt
        ChangeNotifierProvider.value(value: sl<MushafAssetsProvider>()),
        ChangeNotifierProvider.value(value: sl<HighlightsProvider>()),
        ChangeNotifierProvider.value(value: sl<MushafAudioProvider>()),
        ChangeNotifierProvider.value(value: sl<RiwayaProvider>()),
        ChangeNotifierProvider.value(value: sl<TranslationProvider>()),
        ChangeNotifierProvider.value(value: sl<BookmarksProvider>()),
        ChangeNotifierProvider.value(value: sl<TafsirProvider>()),
        ChangeNotifierProvider.value(value: sl<HadithProvider>()),
        ChangeNotifierProvider.value(value: sl<AdhkarProvider>()),
        ChangeNotifierProvider.value(value: sl<HifzProvider>()),
        ChangeNotifierProvider.value(value: sl<TajwidProvider>()),
        ChangeNotifierProvider.value(value: sl<UsulProvider>()),
        ChangeNotifierProvider.value(value: sl<WirdProvider>()),
      ],
      child: MaterialApp(
        title: 'eKitabay',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          // Couleur principale : Vert de Médine
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF006437),
            primary: const Color(0xFF006437),
            secondary: const Color(0xFFB8965B), // Or pour les ornements
          ),
          // Textes arabes (hadiths, adhkâr, livres) ; le Coran garde
          // explicitement la police du Mushaf.
          fontFamily: kFontArabic,
          // Amélioration du rendu des textes par défaut
          textTheme: const TextTheme(
            bodyLarge: TextStyle(fontSize: 18),
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF006437),
            foregroundColor: Colors.white,
            elevation: 0,
            centerTitle: true,
          ),
        ),
        // Android dessine l'application sous la barre de navigation (boutons du
        // bas) : on réserve sa hauteur pour tous les écrans, sinon la fin des
        // listes reste cachée dessous. Le Mushaf plein écran (barres masquées)
        // n'est pas concerné : la marge y vaut alors zéro.
        builder: (context, child) => ColoredBox(
          color: const Color(0xFFF7F6F2),
          child: SafeArea(top: false, left: false, right: false, child: child!),
        ),
        // Choix de la riwaya, téléchargement des pages, puis index des sourates.
        home: const RiwayaGate(),
      ),
    );
  }
}
