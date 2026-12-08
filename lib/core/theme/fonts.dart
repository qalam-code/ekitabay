import 'package:flutter/painting.dart';

/// Polices de l'application, une par rôle (comme un livre islamique édité) :
///   titres français      Marcellus        (capitales classiques, gravées)
///   titres arabes        Reem Kufi        (coufique sobre)
///   textes arabes        Scheherazade New (naskh pour textes vocalisés)
///   lecture en français  Crimson Pro      (police d'édition)
///   boutons, réglages    Roboto           (inchangé)
///   Coran                UthmanicHafs     (police du Mushaf, inchangée)
const kFontTitle = 'Marcellus';
const kFontArabicTitle = 'ReemKufi';
const kFontArabic = 'Scheherazade';
const kFontReading = 'CrimsonPro';
const kFontQuran = 'UthmanicHafs';

const kTitleStyle = TextStyle(fontFamily: kFontTitle);
const kArabicTitleStyle = TextStyle(fontFamily: kFontArabicTitle);
const kReadingStyle = TextStyle(fontFamily: kFontReading);
