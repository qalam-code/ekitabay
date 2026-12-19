/// Récitateur Hafs disposant du minutage verset par verset.
class Reciter {
  const Reciter({
    required this.readId,
    required this.name,
    required this.arabicName,
    required this.folder,
  });

  /// Identifiant de la lecture sur mp3quran (minutage : ayat_timing?read=…).
  final int readId;
  final String name;
  final String arabicName;

  /// Dossier des fichiers audio, un par sourate (001.mp3 … 114.mp3).
  final String folder;

  /// Récitateurs de quran.com (QuranicAudio) : identifiant décalé de
  /// [qdcBase] pour ne jamais se confondre avec une lecture mp3quran.
  static const qdcBase = 100000;
  bool get isQdc => readId >= qdcBase && readId < everyAyahBase;
  int get qdcId => readId - qdcBase;

  /// Récitateurs d'EveryAyah (un fichier par verset) : identifiant décalé de
  /// [everyAyahBase]. Les versets sont téléchargés puis assemblés en un
  /// fichier de sourate sur l'appareil, avec un minutage exact.
  static const everyAyahBase = 200000;
  bool get isEveryAyah => readId >= everyAyahBase;

  /// mp3quran : 001.mp3 … ; quran.com : 1.mp3 …
  String audioUrl(int surah) =>
      isQdc ? '$folder$surah.mp3' : '$folder${surah.toString().padLeft(3, '0')}.mp3';

  /// EveryAyah : fichier du verset [ayah] de la sourate [surah] (001001.mp3 …).
  String verseUrl(int surah, int ayah) =>
      '$folder${surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3';

  Map<String, dynamic> toJson() =>
      {'readId': readId, 'name': name, 'arabicName': arabicName, 'folder': folder};

  factory Reciter.fromJson(Map<String, dynamic> j) => Reciter(
        readId: j['readId'] as int,
        name: j['name'] as String,
        arabicName: j['arabicName'] as String,
        folder: j['folder'] as String,
      );

  /// Récitateur par défaut : al-ʿAfāsy, verset par verset (EveryAyah),
  /// assemblé sur l'appareil avec un minutage exact.
  static final alafasy = everyAyahList.first;

  /// Récitateurs d'EveryAyah dont les 6236 versets sont présents (contrôle
  /// tool/everyayah) : numéro fixe (ne jamais le changer, il identifie les
  /// fichiers déjà téléchargés), dossier, nom, nom arabe, et partie du nom
  /// arabe qui sert à reconnaître ce récitateur chez mp3quran et quran.com.
  static const everyAyah = <(int, String, String, String, String)>[
    (1, 'Alafasy_128kbps', 'Mishary Rashid Alafasy', 'مشاري راشد العفاسي', 'العفاسي'),
    (2, 'Husary_128kbps', 'Mahmoud Khalil Al-Husary', 'محمود خليل الحصري', 'الحصري'),
    (3, 'Husary_128kbps_Mujawwad', 'Mahmoud Khalil Al-Husary (mujawwad)', 'محمود خليل الحصري · مجوّد', 'الحصري'),
    (4, 'Husary_Muallim_128kbps', 'Mahmoud Khalil Al-Husary (enseignement)', 'محمود خليل الحصري · المعلّم', 'الحصري'),
    (5, 'Minshawy_Murattal_128kbps', 'Muhammad Siddiq Al-Minshawi', 'محمد صديق المنشاوي', 'المنشاوي'),
    (6, 'Minshawy_Mujawwad_192kbps', 'Muhammad Siddiq Al-Minshawi (mujawwad)', 'محمد صديق المنشاوي · مجوّد', 'المنشاوي'),
    (7, 'Abdul_Basit_Murattal_192kbps', 'Abdul Basit Abdul Samad', 'عبد الباسط عبد الصمد', 'عبد الباسط'),
    (8, 'Abdul_Basit_Mujawwad_128kbps', 'Abdul Basit Abdul Samad (mujawwad)', 'عبد الباسط عبد الصمد · مجوّد', 'عبد الباسط'),
    (9, 'Abdurrahmaan_As-Sudais_192kbps', 'Abdur-Rahman As-Sudais', 'عبد الرحمن السديس', 'السديس'),
    (10, 'Saood_ash-Shuraym_128kbps', 'Sa\'ud Ash-Shuraym', 'سعود الشريم', 'الشريم'),
    (11, 'Abu_Bakr_Ash-Shaatree_128kbps', 'Abu Bakr Ash-Shatri', 'أبو بكر الشاطري', 'الشاطري'),
    (12, 'Hani_Rifai_192kbps', 'Hani Ar-Rifai', 'هاني الرفاعي', 'هاني الرفاعي'),
    (13, 'Hudhaify_128kbps', 'Ali Al-Hudhayfi', 'علي الحذيفي', 'الحذيفي'),
    (14, 'MaherAlMuaiqly128kbps', 'Maher Al-Muaiqly', 'ماهر المعيقلي', 'المعيقلي'),
    (15, 'Yasser_Ad-Dussary_128kbps', 'Yasser Ad-Dossary', 'ياسر الدوسري', 'ياسر الدوسري'),
    (16, 'khalefa_al_tunaiji_64kbps', 'Khalifa Al-Tunaiji', 'خليفة الطنيجي', 'الطنيجي'),
    (17, 'ahmed_ibn_ali_al_ajamy_128kbps', 'Ahmed Al-Ajamy', 'أحمد بن علي العجمي', 'العجمي'),
    (18, 'Muhammad_Ayyoub_128kbps', 'Muhammad Ayyub', 'محمد أيوب', 'محمد أيوب'),
    (19, 'Muhammad_Jibreel_128kbps', 'Muhammad Jibreel', 'محمد جبريل', 'محمد جبريل'),
    (20, 'Muhsin_Al_Qasim_192kbps', 'Muhsin Al-Qasim', 'محسن القاسم', 'محسن القاسم'),
    (21, 'Nasser_Alqatami_128kbps', 'Nasser Al-Qatami', 'ناصر القطامي', 'القطامي'),
    (22, 'Salah_Al_Budair_128kbps', 'Salah Al-Budair', 'صلاح البدير', 'البدير'),
    (23, 'Abdullaah_3awwaad_Al-Juhaynee_128kbps', 'Abdullah Awwad Al-Juhany', 'عبد الله عواد الجهني', 'الجهني'),
    (24, 'Abdullah_Basfar_192kbps', 'Abdullah Basfar', 'عبد الله بصفر', 'بصفر'),
    (25, 'Abdullah_Matroud_128kbps', 'Abdullah Al-Matroud', 'عبد الله المطرود', 'المطرود'),
    (26, 'Mohammad_al_Tablaway_128kbps', 'Muhammad At-Tablawi', 'محمد الطبلاوي', 'الطبلاوي'),
    (27, 'Salaah_AbdulRahman_Bukhatir_128kbps', 'Salah Bukhatir', 'صلاح بو خاطر', 'بو خاطر'),
    (28, 'Khaalid_Abdullaah_al-Qahtaanee_192kbps', 'Khalid Al-Qahtani', 'خالد القحطاني', 'خالد القحطاني'),
    (29, 'Fares_Abbad_64kbps', 'Fares Abbad', 'فارس عباد', 'فارس عباد'),
    (30, 'Ghamadi_40kbps', 'Saad Al-Ghamdi', 'سعد الغامدي', 'الغامدي'),
    (31, 'Ali_Jaber_64kbps', 'Ali Jaber', 'علي جابر', 'علي جابر'),
    (32, 'Akram_AlAlaqimy_128kbps', 'Akram Al-Alaqimy', 'أكرم العلاقمي', 'العلاقمي'),
    (33, 'Ali_Hajjaj_AlSuesy_128kbps', 'Ali Hajjaj As-Suesy', 'علي حجاج السويسي', 'السويسي'),
    (34, 'aziz_alili_128kbps', 'Aziz Alili', 'عزيز عليلي', 'عليلي'),
    (35, 'Ayman_Sowaid_64kbps', 'Ayman Suwayd', 'أيمن سويد', 'أيمن سويد'),
    (36, 'Yaser_Salamah_128kbps', 'Yasser Salamah', 'ياسر سلامة', 'ياسر سلامة'),
    (37, 'Sahl_Yassin_128kbps', 'Sahl Yassin', 'سهل ياسين', 'سهل ياسين'),
    (38, 'Ahmed_Neana_128kbps', 'Ahmed Neana', 'أحمد نعينع', 'نعينع'),
    (39, 'Muhammad_AbdulKareem_128kbps', 'Muhammad Abdul Kareem', 'محمد عبد الكريم', 'محمد عبد الكريم'),
    (41, 'Karim_Mansoori_40kbps', 'Karim Mansoori', 'كريم منصوري', 'منصوري'),
    (42, 'mahmoud_ali_al_banna_32kbps', 'Mahmoud Ali Al-Banna', 'محمود علي البنا', 'محمود علي البنا'),
    (43, 'Ibrahim_Akhdar_32kbps', 'Ibrahim Al-Akhdar', 'إبراهيم الأخضر', 'الأخضر'),
  ];

  static final everyAyahList = [
    for (final r in everyAyah)
      Reciter(
        readId: everyAyahBase + r.$1,
        name: r.$3,
        arabicName: r.$4,
        folder: 'https://everyayah.com/data/${r.$2}/',
      )
  ];

  /// Arabe simplifié pour comparer les noms : sans voyelles ni espaces,
  /// alifs et tâ' marbûṭa unifiés.
  static String _plain(String s) => s
      .replaceAll(RegExp(r'[\u064B-\u0652\u0670\s·()]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');

  /// Version EveryAyah du même récitateur (choix enregistré d'une ancienne
  /// version, doublon mp3quran ou quran.com), ou null.
  static Reciter? everyAyahTwin(Reciter r) {
    if (r.isEveryAyah) return null;
    final name = _plain(r.arabicName);
    final mujawwad = name.contains('مجود') || r.name.toLowerCase().contains('mujaw');
    Reciter? found;
    for (var i = 0; i < everyAyah.length; i++) {
      if (!name.contains(_plain(everyAyah[i].$5))) continue;
      final m = everyAyah[i].$3.contains('(mujawwad)');
      if (found == null && !everyAyah[i].$3.contains('(')) found = everyAyahList[i];
      if (mujawwad && m) return everyAyahList[i];
    }
    return found;
  }

  /// Ancien récitateur par défaut (mp3quran), remplacé par [alafasy].
  static const alafasyMp3quranId = 123;

  /// Récitations de quran.com avec minutage par verset (chapter_reciters),
  /// en murattal (et Abdul Basit mujawwad) : id, nom, nom arabe.
  static const qdc = <(int, String, String)>[
    (7, 'Mishary Rashid Alafasy', 'مشاري العفاسي'),
    (6, 'Mahmoud Khalil Al-Husary', 'محمود خليل الحصري'),
    (9, 'Muhammad Siddiq Al-Minshawi', 'محمد صديق المنشاوي'),
    (2, 'Abdul Basit Abdul Samad', 'عبد الباسط عبد الصمد'),
    (1, 'Abdul Basit Abdul Samad (mujawwad)', 'عبد الباسط عبد الصمد · مجوّد'),
    (3, 'Abdur-Rahman As-Sudais', 'عبد الرحمن السديس'),
    (10, "Sa'ud Ash-Shuraym", 'سعود الشريم'),
    (4, 'Abu Bakr Al-Shatri', 'أبو بكر الشاطري'),
    (5, 'Hani Ar-Rifai', 'هاني الرفاعي'),
    (97, 'Yasser Ad-Dossary', 'ياسر الدوسري'),
    (161, 'Khalifa Al-Tunaiji', 'خليفة الطنيجي'),
  ];
}

/// Liste des récitateurs proposés : ceux d'EveryAyah (fichiers verset par
/// verset, minutage exact mesuré sur l'appareil). Liste fixe, sans réseau.
class ReciterRepository {
  /// Gardé pour l'écran de choix (message d'erreur) : la liste ne se
  /// télécharge plus, il n'y a donc plus d'échec possible.
  String? lastError;

  Future<List<Reciter>> hafsReciters() async => Reciter.everyAyahList;
}
