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
import '/core/theme/palette.dart';
import 'package:ekitabay/core/theme/palette.dart';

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
      child: const _ThemedApp(),
    );
  }
}


/// Application avec le thème premium, en mode jour ou nuit (Paramètres ›
/// Apparence). Au changement de mode, toute l'interface est redessinée.
class _ThemedApp extends StatefulWidget {
  const _ThemedApp();

  @override
  State<_ThemedApp> createState() => _ThemedAppState();
}

class _ThemedAppState extends State<_ThemedApp> {
  @override
  void initState() {
    super.initState();
    Palette.instance.addListener(_changed);
  }

  @override
  void dispose() {
    Palette.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) rebuildAll(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = P.dark;
    return MaterialApp(
      title: 'eKitabay',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: dark ? Brightness.dark : Brightness.light,
        // Vert émeraude et or mat
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0B3D2A),
          brightness: dark ? Brightness.dark : Brightness.light,
          primary: dark ? const Color(0xFF7FC4A0) : const Color(0xFF0B3D2A),
          secondary: P.gold, // Or pour les ornements
          surface: P.bg,
        ),
        scaffoldBackgroundColor: P.bg,
        cardColor: P.card,
        dividerColor: P.line,
        fontFamily: 'UthmanicHafs',
        // Amélioration du rendu des textes par défaut
        textTheme: const TextTheme(
          bodyLarge: TextStyle(fontSize: 18),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: P.bar,
          foregroundColor: P.onBar,
          elevation: 0,
          centerTitle: true,
        ),
      ),
      // Android dessine l'application sous la barre de navigation (boutons du
      // bas) : on réserve sa hauteur pour tous les écrans, sinon la fin des
      // listes reste cachée dessous. Le Mushaf plein écran (barres masquées)
      // n'est pas concerné : la marge y vaut alors zéro.
      builder: (context, child) => ColoredBox(
        color: P.bg,
        child: SafeArea(top: false, left: false, right: false, child: child!),
      ),
      // Choix de la riwaya, téléchargement des pages, puis index des sourates.
      home: const RiwayaGate(),
    );
  }
}
