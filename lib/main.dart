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
import 'package:ekitabay/core/theme/palette.dart';
import 'package:ekitabay/features/mushaf_audio/data/audio_download_manager.dart';
import 'package:ekitabay/features/mushaf_audio/presentation/widgets/download_pill.dart';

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
        ChangeNotifierProvider.value(value: sl<AudioDownloadManager>()),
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
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          titleTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 19, fontWeight: FontWeight.w600, color: P.onBar),
        ),
        // --- Design premium commun à toutes les fenêtres -----------------
        // Fenêtres de dialogue : papier, coins arrondis, liseré doré.
        dialogTheme: DialogThemeData(
          backgroundColor: P.card,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: P.gold, width: 1),
          ),
          titleTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 18, fontWeight: FontWeight.w700, color: P.ink),
          contentTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 14, height: 1.45, color: P.muted),
        ),
        // Fenêtres du bas : arrondies, liseré doré, poignée dorée.
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: P.bg,
          surfaceTintColor: Colors.transparent,
          dragHandleColor: P.gold.withValues(alpha: 0.7),
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            side: BorderSide(color: P.gold, width: 1.2),
          ),
        ),
        // Messages en bas de l'écran : bandeau émeraude, liseré doré.
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: dark ? const Color(0xFF15201B) : const Color(0xFF0B3D2A),
          contentTextStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 14, color: Color(0xFFF4EAD2)),
          actionTextColor: const Color(0xFFE8C46A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: P.gold.withValues(alpha: 0.6), width: 0.8),
          ),
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: P.card,
          surfaceTintColor: Colors.transparent,
          textStyle: TextStyle(fontFamily: 'Roboto', fontSize: 14.5, color: P.ink),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: P.goldLine, width: 0.8),
          ),
        ),
        timePickerTheme: TimePickerThemeData(
          backgroundColor: P.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: P.gold, width: 1),
          ),
        ),
        // Boutons : arrondis, texte latin.
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: const StadiumBorder(),
            textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: const StadiumBorder(),
            side: BorderSide(color: P.gold),
            textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(textStyle: const TextStyle(fontFamily: 'Roboto', fontWeight: FontWeight.w600)),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFFD9B36C),
          foregroundColor: Color(0xFF2A1630),
          shape: StadiumBorder(side: BorderSide(color: Color(0xFFFFF1C9), width: 0.8)),
        ),
        // Champs de saisie : papier, coins arrondis, liseré doré au focus.
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: P.card,
          labelStyle: TextStyle(fontFamily: 'Roboto', color: P.muted),
          hintStyle: TextStyle(fontFamily: 'Roboto', color: P.muted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: P.goldLine),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: P.goldLine),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: P.gold, width: 1.5),
          ),
        ),
        listTileTheme: ListTileThemeData(
          titleTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 15.5, fontWeight: FontWeight.w500, color: P.ink),
          subtitleTextStyle: TextStyle(fontFamily: 'Roboto', fontSize: 12.5, color: P.muted),
          iconColor: P.tone(const Color(0xFF006437)),
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(color: P.gold, linearTrackColor: P.line),
        sliderTheme: SliderThemeData(
          activeTrackColor: P.gold,
          thumbColor: P.gold,
          inactiveTrackColor: P.line,
          overlayColor: P.gold.withValues(alpha: 0.15),
        ),
        dividerTheme: DividerThemeData(color: P.line, thickness: 0.8),
        tooltipTheme: TooltipThemeData(
          textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 12.5, color: Color(0xFFF4EAD2)),
          decoration: BoxDecoration(
            color: const Color(0xFF0B3D2A),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      // Android dessine l'application sous la barre de navigation (boutons du
      // bas) : on réserve sa hauteur pour tous les écrans, sinon la fin des
      // listes reste cachée dessous. Le Mushaf plein écran (barres masquées)
      // n'est pas concerné : la marge y vaut alors zéro.
      navigatorKey: appNavigatorKey,
      builder: (context, child) => ColoredBox(
        color: P.bg,
        // Pastille de téléchargement de l'audio, au-dessus de tous les écrans.
        child: Stack(children: [
          Positioned.fill(child: SafeArea(top: false, left: false, right: false, child: child!)),
          const DownloadPill(),
        ]),
      ),
      // Choix de la riwaya, téléchargement des pages, puis index des sourates.
      home: const RiwayaGate(),
    );
  }
}
