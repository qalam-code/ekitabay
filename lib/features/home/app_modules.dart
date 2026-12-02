import 'package:flutter/material.dart';

import '../adhkar/presentation/pages/adhkar_home_page.dart';
import '../arabic/presentation/pages/arabic_home_page.dart';
import '../hadith/presentation/pages/hadith_library_page.dart';
import '../hifz/presentation/pages/hifz_home_page.dart';
import '../salaf/presentation/pages/salaf_home_page.dart';
import '../tajwid/presentation/pages/tajwid_home_page.dart';
import '../mushaf/presentation/pages/surah_list_page.dart';

/// Un module d'eKitabay (Coran, Hadith, Invocations, Mémorisation…).
/// Ajouter un module = ajouter une entrée ici et son icône dans
/// assets/branding/modules/ (même cadre : lumière + livre, symbole et couleur propres).
class AppModule {
  const AppModule({
    required this.id,
    required this.title,
    required this.arabic,
    required this.subtitle,
    required this.color,
    this.builder,
    this.maintenance = false,
  });

  final String id;
  final String title;
  final String arabic;
  final String subtitle;
  final Color color;

  /// Page d'entrée du module ; null tant qu'il n'est pas encore disponible.
  final WidgetBuilder? builder;

  /// Module temporairement fermé (affiché « En maintenance »).
  final bool maintenance;

  String get icon => 'assets/branding/modules/$id.png';
  bool get available => builder != null && !maintenance;
}

final appModules = <AppModule>[
  AppModule(
    id: 'quran',
    title: 'Coran',
    arabic: 'القرآن',
    subtitle: 'Mushaf, récitation, traduction, tafsir',
    color: const Color(0xFF006437),
    builder: (_) => const SurahListPage(),
  ),
  AppModule(
    id: 'hadith',
    title: 'Hadith',
    arabic: 'الحديث',
    subtitle: 'Les six livres, le Muwatta, les 40 de Nawawi : lire et mémoriser',
    color: const Color(0xFF1F4E79),
    builder: (_) => const HadithLibraryPage(),
  ),
  AppModule(
    id: 'adhkar',
    title: 'Invocations',
    arabic: 'الأذكار',
    subtitle: 'Hisn al-Muslim : douas et adhkâr avec compteur',
    color: const Color(0xFF7A4E12),
    builder: (_) => const AdhkarHomePage(),
  ),
  AppModule(
    id: 'hifz',
    title: 'Mémorisation',
    arabic: 'الحفظ',
    subtitle: 'Apprendre le Coran par cœur, verset par verset',
    color: const Color(0xFF4B3B8F),
    builder: (_) => const HifzHomePage(),
  ),
  AppModule(
    id: 'tajwid',
    title: 'Tajwid',
    arabic: 'التجويد',
    subtitle: 'Apprendre les règles de récitation',
    color: const Color(0xFF8E2F3C),
    builder: (_) => const TajwidHomePage(),
  ),
  AppModule(
    id: 'salaf',
    title: 'Paroles des Salaf',
    arabic: 'أقوال السلف',
    subtitle: 'Ḥilyat al-Awliyāʾ d\'Abû Nuʿaym (arabe)',
    color: const Color(0xFF0F6E6E),
    builder: (_) => const SalafHomePage(),
    // En attente d'une source française autorisée (ex. éditions Tawbah).
    maintenance: true,
  ),
  AppModule(
    id: 'arabic',
    title: 'Arabe',
    arabic: 'العربية',
    subtitle: 'Alphabet, voyelles, premiers mots',
    color: const Color(0xFF5B6B2E),
    builder: (_) => const ArabicHomePage(),
  ),
];
