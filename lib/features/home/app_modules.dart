import 'package:flutter/material.dart';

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
  });

  final String id;
  final String title;
  final String arabic;
  final String subtitle;
  final Color color;

  /// Page d'entrée du module ; null tant qu'il n'est pas encore disponible.
  final WidgetBuilder? builder;

  String get icon => 'assets/branding/modules/$id.png';
  bool get available => builder != null;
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
  const AppModule(
    id: 'hadith',
    title: 'Hadith',
    arabic: 'الحديث',
    subtitle: 'Lire et mémoriser les hadiths',
    color: Color(0xFF1F4E79),
  ),
  const AppModule(
    id: 'adhkar',
    title: 'Invocations',
    arabic: 'الأذكار',
    subtitle: 'Douas et adhkâr du quotidien',
    color: Color(0xFF7A4E12),
  ),
  const AppModule(
    id: 'hifz',
    title: 'Mémorisation',
    arabic: 'الحفظ',
    subtitle: 'Apprendre le Coran par cœur',
    color: Color(0xFF4B3B8F),
  ),
];
