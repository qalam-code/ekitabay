/// Un exemple coranique : verset (sourate:verset) et ce qu'il faut y remarquer.
/// Avec [from] et [to], seuls ces mots du verset (1 = premier mot) sont
/// affichés et récités ; le verset entier reste écoutable.
class TajwidExample {
  const TajwidExample(this.surah, this.ayah, this.note, {this.from, this.to});
  final int surah;
  final int ayah;
  final String note;
  final int? from;
  final int? to;

  bool get isExcerpt => from != null && to != null;
}

/// Une leçon du module Tajwid.
class TajwidLesson {
  const TajwidLesson({
    required this.id,
    required this.title,
    required this.arabic,
    required this.intro,
    this.points = const [],
    this.rules = const [],
    this.examples = const [],
  });

  final String id;
  final String title;
  final String arabic;
  final String intro;

  /// Points clés (lettres concernées, durée, etc.).
  final List<String> points;

  /// Codes des règles mises en couleur dans les exemples (voir tajwid_rules.dart).
  final List<String> rules;
  final List<TajwidExample> examples;
}

/// Programme : du général au particulier, comme dans les cours de tajwid
/// (riwaya Hafs ʿan ʿĀsim, voie de ash-Shâtibiyya).
const tajwidLessons = <TajwidLesson>[
  TajwidLesson(
    id: 'intro',
    title: 'Qu\'est-ce que le tajwid ?',
    arabic: 'تعريف التجويد',
    intro:
        'Le tajwid (« embellir, parfaire ») est l\'art de réciter le Coran en donnant à chaque lettre '
        'son point d\'articulation (makhraj), ses caractéristiques (sifât) et ses règles '
        '(prolongations, nasalisations, assimilations). On le récite ainsi comme il a été transmis '
        'depuis le Prophète ﷺ.',
    points: [
      'Allah dit : « et récite le Coran lentement et clairement » (73:4).',
      'Erreur manifeste (lahn jalî) : changer une lettre ou une voyelle ; elle peut altérer le sens et doit être évitée.',
      'Erreur discrète (lahn khafî) : négliger une règle comme la ghunna ou le madd ; on s\'efforce de la corriger.',
      'Le tajwid s\'apprend surtout à l\'oreille, auprès d\'un maître : écoutez chaque exemple et répétez-le.',
    ],
    examples: [TajwidExample(73, 4, 'Le verset qui ordonne le tartîl, la récitation posée.')],
  ),
  TajwidLesson(
    id: 'isti3adha',
    title: 'Isti\'âdha et basmala',
    arabic: 'الاستعاذة والبسملة',
    intro:
        'Avant de réciter, on demande la protection d\'Allah contre Satan (أعوذ بالله من الشيطان الرجيم), '
        'puis on dit la basmala au début de chaque sourate, sauf at-Tawba (sourate 9).',
    points: [
      'L\'isti\'âdha est prescrite au début de la lecture (16:98).',
      'La basmala se dit au début de chaque sourate sauf la sourate 9.',
      'Au milieu d\'une sourate, la basmala est permise mais non requise.',
    ],
    examples: [TajwidExample(16, 98, 'L\'ordre de demander la protection avant de réciter.')],
  ),
  TajwidLesson(
    id: 'izhar',
    title: 'Nûn sâkin et tanwîn : l\'izhâr',
    arabic: 'الإظهار الحلقي',
    intro:
        'Le nûn sans voyelle (نْ) et le tanwîn (ً ٍ ٌ) suivent 4 règles selon la lettre qui vient après. '
        'La première, l\'izhâr (« rendre clair ») : devant les 6 lettres de la gorge, '
        'le nûn se prononce nettement, sans nasalisation prolongée.',
    points: [
      'Les 6 lettres de la gorge : ء ه ع ح غ خ.',
      'Le nûn est prononcé clairement, puis on passe directement à la lettre suivante.',
      'Exemples : أَنْعَمْتَ (1:7), مَنْ آمَنَ, عَذَابٌ أَلِيمٌ.',
    ],
    examples: [TajwidExample(1, 7, 'أَنْعَمْتَ : nûn sâkin devant ع, prononcé clairement.', from: 2, to: 4)],
  ),
  TajwidLesson(
    id: 'idgham',
    title: 'Nûn sâkin et tanwîn : l\'idghâm',
    arabic: 'الإدغام',
    intro:
        'L\'idghâm (« fusion ») : le nûn sâkin ou le tanwîn se fond dans la lettre suivante, qui est alors '
        'doublée. Il se fait entre deux mots. Ses lettres sont réunies dans le mot يَرْمَلُونَ.',
    points: [
      'Avec ghunna (nasalisation de 2 temps) : ي ن م و (يَنْمُو).',
      'Sans ghunna : ل et ر.',
      'Exception : dans un même mot (ex. دُنْيَا, صِنْوَانٌ) on ne fait pas d\'idghâm mais l\'izhâr.',
    ],
    rules: ['a', 'u'],
    examples: [
      TajwidExample(99, 7, 'فَمَن يَعْمَلْ : nûn fusionné dans le ي, avec ghunna.', from: 1, to: 3),
      TajwidExample(2, 2, 'هُدًى لِّلْمُتَّقِينَ : tanwîn fusionné dans le ل, sans ghunna.', from: 6, to: 7),
    ],
  ),
  TajwidLesson(
    id: 'iqlab',
    title: 'Nûn sâkin et tanwîn : l\'iqlâb',
    arabic: 'الإقلاب',
    intro:
        'L\'iqlâb (« conversion ») : devant la lettre ب, le nûn sâkin ou le tanwîn se transforme en '
        'mîm caché, prononcé avec une ghunna de 2 temps, les lèvres se touchant légèrement.',
    points: [
      'Une seule lettre : ب.',
      'Dans le Mushaf, un petit mîm (ۢ) est écrit au-dessus du nûn ou du tanwîn.',
      'Dans un mot ou entre deux mots : لَيُنۢبَذَنَّ, مِنۢ بَعْدِ.',
    ],
    rules: ['i'],
    examples: [
      TajwidExample(104, 4, 'لَيُنۢبَذَنَّ : nûn changé en mîm devant ب.'),
      TajwidExample(2, 27, 'مِنۢ بَعْدِ : même règle entre deux mots.', from: 3, to: 7),
    ],
  ),
  TajwidLesson(
    id: 'ikhfa',
    title: 'Nûn sâkin et tanwîn : l\'ikhfâʾ',
    arabic: 'الإخفاء الحقيقي',
    intro:
        'L\'ikhfâʾ (« dissimulation ») : devant les 15 lettres restantes, le nûn n\'est ni clair ni '
        'fusionné. On prépare la bouche pour la lettre suivante en gardant une ghunna de 2 temps.',
    points: [
      'Les 15 lettres : ت ث ج د ذ ز س ش ص ض ط ظ ف ق ك.',
      'La langue ne touche pas le point du nûn : le son passe par le nez.',
      'La ghunna est plus « pleine » devant les lettres emphatiques (ص ض ط ظ ق).',
    ],
    rules: ['f'],
    examples: [
      TajwidExample(2, 27, 'يَنقُضُونَ : nûn caché devant ق.', from: 1, to: 4),
      TajwidExample(106, 4, 'مِّن جُوعٍ : nûn caché devant ج.', from: 2, to: 4),
    ],
  ),
  TajwidLesson(
    id: 'mim',
    title: 'Le mîm sâkin',
    arabic: 'أحكام الميم الساكنة',
    intro: 'Le mîm sans voyelle (مْ) suit 3 règles selon la lettre qui vient après.',
    points: [
      'Ikhfâʾ shafawî : devant ب, le mîm est caché, avec ghunna (تَرْمِيهِم بِحِجَارَةٍ).',
      'Idghâm shafawî : devant un autre م, fusion avec ghunna (أَطْعَمَهُم مِّن).',
      'Izhâr shafawî : devant toutes les autres lettres, le mîm est clair (عَلَيْهِمْ غَيْرِ) ; '
          'attention à bien le prononcer devant و et ف.',
    ],
    rules: ['c', 'w'],
    examples: [
      TajwidExample(105, 4, 'تَرْمِيهِم بِحِجَارَةٍ : ikhfâʾ shafawî.', from: 1, to: 2),
      TajwidExample(106, 4, 'أَطْعَمَهُم مِّن : idghâm shafawî.', from: 1, to: 4),
      TajwidExample(1, 7, 'عَلَيْهِمْ غَيْرِ : izhâr shafawî, le mîm reste clair.', from: 3, to: 6),
    ],
  ),
  TajwidLesson(
    id: 'ghunna',
    title: 'La ghunna du nûn et du mîm doublés',
    arabic: 'غنة النون والميم المشددتين',
    intro:
        'Le nûn et le mîm portant une shadda (نّ مّ) se prononcent toujours avec une ghunna complète '
        'de 2 temps : le son résonne dans le nez.',
    points: [
      'Exemples : ٱلنَّاسِ, إِنَّ, ثُمَّ, عَمَّ.',
      'Ne pas raccourcir ni exagérer : 2 temps réguliers.',
    ],
    rules: ['g'],
    examples: [
      TajwidExample(114, 1, 'ٱلنَّاسِ : ghunna sur le nûn doublé.'),
      TajwidExample(78, 1, 'عَمَّ : ghunna sur le mîm doublé.'),
    ],
  ),
  TajwidLesson(
    id: 'qalqala',
    title: 'La qalqala',
    arabic: 'القلقلة',
    intro:
        'La qalqala est un léger rebond sonore produit sur 5 lettres lorsqu\'elles sont sâkin, '
        'réunies dans l\'expression قُطْبُ جَدٍّ.',
    points: [
      'Les 5 lettres : ق ط ب ج د.',
      'Petite qalqala : au milieu d\'un mot ou d\'une phrase (يَلِدْ).',
      'Grande qalqala : à l\'arrêt en fin de verset (ٱلْفَلَقِ, أَحَدٌ).',
      'Le rebond ne doit pas devenir une voyelle : ni « a », ni « i », ni « ou ».',
    ],
    rules: ['q'],
    examples: [
      TajwidExample(112, 3, 'لَمْ يَلِدْ وَلَمْ يُولَدْ : qalqala sur le د.'),
      TajwidExample(113, 1, 'ٱلْفَلَقِ : grande qalqala en s\'arrêtant sur le ق.'),
    ],
  ),
  TajwidLesson(
    id: 'lam',
    title: 'Le lâm de l\'article (ال)',
    arabic: 'اللام الشمسية والقمرية',
    intro:
        'Le lâm de l\'article ال se prononce ou s\'assimile selon la lettre qui suit.',
    points: [
      'Lâm qamariyya (« lunaire ») : prononcé devant 14 lettres réunies dans ٱبْغِ حَجَّكَ وَخَفْ عَقِيمَهُ (ex. ٱلْحَمْدُ).',
      'Lâm shamsiyya (« solaire ») : non prononcé devant les 14 autres lettres, qui sont alors doublées (ex. ٱلرَّحْمَٰنِ, ٱلصِّرَٰطَ).',
    ],
    rules: ['l'],
    examples: [
      TajwidExample(1, 2, 'ٱلْحَمْدُ : lâm prononcé (qamariyya).'),
      TajwidExample(1, 6, 'ٱلصِّرَٰطَ : lâm assimilé au ص (shamsiyya).'),
    ],
  ),
  TajwidLesson(
    id: 'madd',
    title: 'Le madd naturel',
    arabic: 'المد الطبيعي',
    intro:
        'Les lettres de prolongation sont ا (après fatha), و (après damma) et ي (après kasra). '
        'Sans hamza ni sukûn après elles, on les prolonge de 2 temps : c\'est le madd naturel.',
    points: [
      'Un « temps » (haraka) : la durée d\'une voyelle brève.',
      'Le petit alif (ٰ) suit la même règle : مَٰلِكِ.',
      'Ne pas raccourcir : c\'est une erreur manifeste.',
    ],
    rules: ['n'],
    examples: [TajwidExample(1, 4, 'مَٰلِكِ يَوْمِ ٱلدِّينِ : madd naturel de 2 temps.')],
  ),
  TajwidLesson(
    id: 'madd2',
    title: 'Les madd prolongés',
    arabic: 'المد الفرعي',
    intro:
        'Quand la lettre de prolongation est suivie d\'une hamza ou d\'un sukûn, le madd s\'allonge.',
    points: [
      'Madd muttasil (obligatoire) : hamza dans le même mot, 4 ou 5 temps (جَآءَ).',
      'Madd munfasil (permis) : hamza au début du mot suivant, 4 ou 5 temps chez Hafs par ash-Shâtibiyya (إِنَّآ أَعْطَيْنَٰكَ).',
      'Madd lâzim (nécessaire) : sukûn permanent, 6 temps (ٱلضَّآلِّينَ, الٓمٓ).',
      'Madd ʿâriḍ li-s-sukûn : à l\'arrêt sur un mot qui finit par madd + lettre, 2, 4 ou 6 temps (ٱلْعَٰلَمِينَ).',
      'Madd lîn : و ou ي sâkin après fatha, à l\'arrêt, 2, 4 ou 6 temps (خَوْفٍۭ, قُرَيْشٍ).',
      'Gardez la même durée pour un même type de madd dans toute la récitation.',
    ],
    rules: ['o', 'p', 'm'],
    examples: [
      TajwidExample(110, 1, 'جَآءَ : madd muttasil.'),
      TajwidExample(108, 1, 'إِنَّآ أَعْطَيْنَٰكَ : madd munfasil.'),
      TajwidExample(1, 7, 'ٱلضَّآلِّينَ : madd lâzim, 6 temps.', from: 7, to: 9),
    ],
  ),
  TajwidLesson(
    id: 'wasl',
    title: 'Hamzat al-wasl et lettres muettes',
    arabic: 'همزة الوصل',
    intro:
        'La hamza de liaison (ٱ) se prononce seulement quand on commence la lecture par ce mot ; '
        'dans l\'enchaînement, elle disparaît. Certaines lettres écrites ne se prononcent pas.',
    points: [
      'Au début : ٱلْحَمْدُ se lit « al-ḥamdu » ; dans بِسْمِ ٱللَّهِ, la hamza disparaît.',
      'Lettres muettes : l\'alif après le و du pluriel (قَالُوا), certains alifs du Mushaf.',
    ],
    rules: ['h', 's'],
    examples: [TajwidExample(1, 2, 'ٱلْحَمْدُ : hamzat al-wasl, prononcée seulement au début.')],
  ),
  TajwidLesson(
    id: 'tafkhim',
    title: 'Lettres épaisses et fines',
    arabic: 'التفخيم والترقيق',
    intro:
        'Certaines lettres sont toujours épaisses (tafkhîm) : on les prononce avec la langue relevée. '
        'D\'autres sont fines (tarqîq). Le râ\' et le lâm du nom d\'Allah changent selon le contexte.',
    points: [
      'Toujours épaisses : خ ص ض غ ط ق ظ (خُصَّ ضَغْطٍ قِظْ).',
      'Le lâm de « Allah » est épais après fatha ou damma (قُلْ هُوَ ٱللَّهُ), fin après kasra (بِسْمِ ٱللَّهِ).',
      'Le râ\' est épais avec fatha ou damma (رَبِّ), fin avec kasra (رِجَالٌ) ; pour le râ\' sâkin, on regarde la lettre d\'avant.',
    ],
    examples: [
      TajwidExample(112, 1, 'قُلْ هُوَ ٱللَّهُ : lâm d\'Allah épais.'),
      TajwidExample(1, 6, 'ٱلصِّرَٰطَ : ص et ط épaisses, râ\' épais.'),
    ],
  ),
  TajwidLesson(
    id: 'waqf',
    title: 'Les signes d\'arrêt',
    arabic: 'علامات الوقف',
    intro:
        'Le Mushaf de Médine porte des signes au-dessus du texte pour guider l\'arrêt et la reprise.',
    points: [
      'مـ : arrêt obligatoire (continuer changerait le sens).',
      'لا : ne pas s\'arrêter ici.',
      'ج : arrêt ou continuation permis, de même valeur.',
      'صلى : continuer est préférable.',
      'قلى : s\'arrêter est préférable.',
      '∴ ∴ : s\'arrêter à l\'un des deux endroits, pas aux deux.',
      'À l\'arrêt, la dernière voyelle tombe (sukûn) ; un tanwîn fatha devient un alif (عَلِيمًا → ʿalîmâ).',
    ],
  ),
];
