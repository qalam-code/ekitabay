import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/http_client.dart';
import 'package:path_provider/path_provider.dart';

/// Récitateur Hafs de mp3quran.net disposant du minutage verset par verset.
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

/// Liste des récitateurs Hafs avec minutage complet (114 sourates),
/// téléchargée depuis mp3quran.net puis gardée en cache pour le hors ligne.
class ReciterRepository {
  ReciterRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;

  Future<File> _cache() async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/reciters_hafs.json');
  }

  /// Cause du dernier échec de chargement (affichée pour la corriger).
  String? lastError;

  /// Récitateurs quran.com : le dossier de leurs fichiers est lu une fois
  /// dans l'API (adresse du fichier de la sourate 1).
  Future<List<Reciter>> _qdcReciters() async {
    Future<Reciter?> one((int, String, String) r) async {
      try {
        final res = await _client
            .get(Uri.parse('https://api.quran.com/api/v4/chapter_recitations/${r.$1}/1'))
            .timeout(const Duration(seconds: 20));
        if (res.statusCode != 200) return null;
        final url = (json.decode(utf8.decode(res.bodyBytes))['audio_file'] as Map)['audio_url'] as String?;
        if (url == null || !url.endsWith('/1.mp3')) return null;
        return Reciter(
          readId: Reciter.qdcBase + r.$1,
          name: r.$2,
          arabicName: r.$3,
          folder: url.substring(0, url.length - '1.mp3'.length),
        );
      } catch (_) {
        return null;
      }
    }

    final found = await Future.wait(Reciter.qdc.map(one));
    return [for (final r in found) if (r != null) r];
  }

  /// EveryAyah d'abord (minutage exact, toujours disponible), puis les
  /// récitateurs mp3quran qu'EveryAyah n'a pas. Les récitateurs quran.com
  /// sont tous chez EveryAyah : ils ne sont plus proposés.
  Future<List<Reciter>> hafsReciters() async {
    final others = await _mp3quranReciters();
    return [
      ...Reciter.everyAyahList,
      for (final r in others)
        if (!r.isQdc && Reciter.everyAyahTwin(r) == null) r
    ];
  }

  Future<List<Reciter>> _mp3quranReciters() async {
    final cache = await _cache();
    lastError = null;
    try {
      final reads = await Mp3Quran.get(_client, '/api/v3/ayat_timing/reads');
      if (reads.statusCode == 200) {
        // Noms en français : facultatifs (en cas d'échec, les noms arabes).
        final frNames = <int, String>{};
        try {
          final names = await Mp3Quran.get(_client, '/api/v3/reciters?language=fr');
          if (names.statusCode == 200) {
            // Toujours décoder en UTF-8 : le serveur n'indique pas toujours
            // l'encodage, et l'arabe serait alors illisible.
            for (final r in json.decode(utf8.decode(names.bodyBytes))['reciters'] as List) {
              for (final m in r['moshaf'] as List) {
                frNames[(m['id'] as num).toInt()] = (r['name'] as String).trim();
              }
            }
          }
        } catch (_) {/* noms arabes */}
        final list = <Reciter>[
          for (final r in json.decode(utf8.decode(reads.bodyBytes)) as List)
            if ((r['rewaya'] as String?)?.trim() == 'حفص عن عاصم' && (r['soar_count'] as num?) == 114)
              Reciter(
                readId: (r['id'] as num).toInt(),
                name: frNames[(r['id'] as num).toInt()] ?? (r['name'] as String).trim(),
                arabicName: (r['name'] as String).trim(),
                folder: r['folder_url'] as String,
              )
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        // Liste vide (réponse inattendue) : on garde le cache précédent.
        if (list.isNotEmpty) {
          await cache.writeAsString(json.encode([for (final r in list) r.toJson()]));
          return list;
        }
        lastError = 'réponse reçue mais aucun récitateur Hafs reconnu';
      } else {
        lastError = 'le serveur a répondu ${reads.statusCode}';
      }
    } catch (e) {
      // hors ligne : on utilise le cache
      lastError = '$e'.split('\n').first;
    }
    if (await cache.exists()) {
      final cached = [
        for (final r in json.decode(await cache.readAsString()) as List)
          Reciter.fromJson(r as Map<String, dynamic>)
      ];
      if (cached.isNotEmpty) return cached;
    }
    return const [];
  }
}
