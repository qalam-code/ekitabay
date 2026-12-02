/// Une lettre de l'alphabet arabe.
class ArabicLetter {
  const ArabicLetter({
    required this.letter,
    required this.name,
    required this.arabicName,
    required this.sound,
    required this.word,
    required this.wordMeaning,
    this.connects = true,
  });

  final String letter;
  final String name; // translittération française
  final String arabicName;
  final String sound; // indication de prononciation
  final String word; // mot d'exemple vocalisé
  final String wordMeaning;

  /// false pour ا د ذ ر ز و : elles ne se lient pas à la lettre suivante.
  final bool connects;

  static const _tatweel = 'ـ';
  String get isolated => letter;
  String get initial => connects ? '$letter$_tatweel' : letter;
  String get medial => connects ? '$_tatweel$letter$_tatweel' : '$_tatweel$letter';
  String get finalForm => '$_tatweel$letter';
}

const arabicAlphabet = <ArabicLetter>[
  ArabicLetter(letter: 'ا', name: 'alif', arabicName: 'أَلِف', sound: 'Support de la hamza ou « â » long', word: 'أَسَد', wordMeaning: 'lion', connects: false),
  ArabicLetter(letter: 'ب', name: 'bâʾ', arabicName: 'بَاء', sound: '« b »', word: 'بَاب', wordMeaning: 'porte'),
  ArabicLetter(letter: 'ت', name: 'tâʾ', arabicName: 'تَاء', sound: '« t »', word: 'تُفَّاح', wordMeaning: 'pommes'),
  ArabicLetter(letter: 'ث', name: 'thâʾ', arabicName: 'ثَاء', sound: '« th » anglais de « think »', word: 'ثَوْب', wordMeaning: 'vêtement'),
  ArabicLetter(letter: 'ج', name: 'jîm', arabicName: 'جِيم', sound: '« dj »', word: 'جَمَل', wordMeaning: 'chameau'),
  ArabicLetter(letter: 'ح', name: 'ḥâʾ', arabicName: 'حَاء', sound: '« h » soufflé du fond de la gorge', word: 'حَلِيب', wordMeaning: 'lait'),
  ArabicLetter(letter: 'خ', name: 'khâʾ', arabicName: 'خَاء', sound: '« kh », comme la jota espagnole', word: 'خُبْز', wordMeaning: 'pain'),
  ArabicLetter(letter: 'د', name: 'dâl', arabicName: 'دَال', sound: '« d »', word: 'دَار', wordMeaning: 'maison', connects: false),
  ArabicLetter(letter: 'ذ', name: 'dhâl', arabicName: 'ذَال', sound: '« th » anglais de « this »', word: 'ذَهَب', wordMeaning: 'or', connects: false),
  ArabicLetter(letter: 'ر', name: 'râʾ', arabicName: 'رَاء', sound: '« r » roulé', word: 'رَجُل', wordMeaning: 'homme', connects: false),
  ArabicLetter(letter: 'ز', name: 'zây', arabicName: 'زَاي', sound: '« z »', word: 'زَيْت', wordMeaning: 'huile', connects: false),
  ArabicLetter(letter: 'س', name: 'sîn', arabicName: 'سِين', sound: '« s »', word: 'سَمَك', wordMeaning: 'poissons'),
  ArabicLetter(letter: 'ش', name: 'shîn', arabicName: 'شِين', sound: '« ch »', word: 'شَمْس', wordMeaning: 'soleil'),
  ArabicLetter(letter: 'ص', name: 'ṣâd', arabicName: 'صَاد', sound: '« s » emphatique (langue relevée)', word: 'صَبْر', wordMeaning: 'patience'),
  ArabicLetter(letter: 'ض', name: 'ḍâd', arabicName: 'ضَاد', sound: '« d » emphatique, propre à l\'arabe', word: 'ضَوْء', wordMeaning: 'lumière'),
  ArabicLetter(letter: 'ط', name: 'ṭâʾ', arabicName: 'طَاء', sound: '« t » emphatique', word: 'طَعَام', wordMeaning: 'nourriture'),
  ArabicLetter(letter: 'ظ', name: 'ẓâʾ', arabicName: 'ظَاء', sound: '« th » de « this », emphatique', word: 'ظِلّ', wordMeaning: 'ombre'),
  ArabicLetter(letter: 'ع', name: 'ʿayn', arabicName: 'عَيْن', sound: 'Son guttural serré au milieu de la gorge', word: 'عَيْن', wordMeaning: 'œil'),
  ArabicLetter(letter: 'غ', name: 'ghayn', arabicName: 'غَيْن', sound: '« r » grasseyé français', word: 'غَيْم', wordMeaning: 'nuages'),
  ArabicLetter(letter: 'ف', name: 'fâʾ', arabicName: 'فَاء', sound: '« f »', word: 'فِيل', wordMeaning: 'éléphant'),
  ArabicLetter(letter: 'ق', name: 'qâf', arabicName: 'قَاف', sound: '« q », plus profond que le « k »', word: 'قَلَم', wordMeaning: 'stylo'),
  ArabicLetter(letter: 'ك', name: 'kâf', arabicName: 'كَاف', sound: '« k »', word: 'كِتَاب', wordMeaning: 'livre'),
  ArabicLetter(letter: 'ل', name: 'lâm', arabicName: 'لَام', sound: '« l »', word: 'لَبَن', wordMeaning: 'lait caillé'),
  ArabicLetter(letter: 'م', name: 'mîm', arabicName: 'مِيم', sound: '« m »', word: 'مَاء', wordMeaning: 'eau'),
  ArabicLetter(letter: 'ن', name: 'nûn', arabicName: 'نُون', sound: '« n »', word: 'نُور', wordMeaning: 'lumière'),
  ArabicLetter(letter: 'ه', name: 'hâʾ', arabicName: 'هَاء', sound: '« h » aspiré léger', word: 'هِلَال', wordMeaning: 'croissant de lune'),
  ArabicLetter(letter: 'و', name: 'wâw', arabicName: 'وَاو', sound: '« w » ou « oû » long', word: 'وَرْد', wordMeaning: 'roses', connects: false),
  ArabicLetter(letter: 'ي', name: 'yâʾ', arabicName: 'يَاء', sound: '« y » ou « î » long', word: 'يَد', wordMeaning: 'main'),
];

/// Les voyelles et signes (sur la lettre ب).
class ArabicSign {
  const ArabicSign(this.example, this.name, this.sound, this.explanation);
  final String example;
  final String name;
  final String sound;
  final String explanation;
}

const arabicSigns = <ArabicSign>[
  ArabicSign('بَ', 'Fatḥa', 'ba', 'Petit trait au-dessus de la lettre : son « a » bref.'),
  ArabicSign('بِ', 'Kasra', 'bi', 'Petit trait au-dessous : son « i » bref.'),
  ArabicSign('بُ', 'Ḍamma', 'bou', 'Petit wâw au-dessus : son « ou » bref.'),
  ArabicSign('بْ', 'Sukûn', 'b', 'Petit rond : la lettre n\'a pas de voyelle.'),
  ArabicSign('بّ', 'Shadda', 'bb', 'La lettre est doublée (prononcée deux fois).'),
  ArabicSign('بَا', 'Alif de prolongation', 'bâ', 'Fatḥa suivie d\'un alif : « a » long.'),
  ArabicSign('بِي', 'Yâʾ de prolongation', 'bî', 'Kasra suivie d\'un yâʾ : « i » long.'),
  ArabicSign('بُو', 'Wâw de prolongation', 'boû', 'Ḍamma suivie d\'un wâw : « ou » long.'),
  ArabicSign('بًا', 'Tanwîn fatḥ', 'ban', 'Double fatḥa : « an » en fin de mot.'),
  ArabicSign('بٍ', 'Tanwîn kasr', 'bin', 'Double kasra : « in » en fin de mot.'),
  ArabicSign('بٌ', 'Tanwîn ḍamm', 'boun', 'Double ḍamma : « oun » en fin de mot.'),
];
