import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/http_client.dart';
import '../../usul/data/usul_repository.dart';
import '../../../core/review/review_store.dart';

/// Cours du module Fiqh hébergés sur GitHub (dossier content/fiqh du dépôt
/// de l'application) : téléchargés à la première ouverture, gardés sur
/// l'appareil, puis mis à jour en arrière-plan quand le champ « version »
/// augmente.
class FiqhContentRepository {
  FiqhContentRepository({http.Client? client}) : _client = client ?? createHttpClient();

  static const baseUrl = 'https://raw.githubusercontent.com/qalam-code/ekitabay/main/content/fiqh/';

  final http.Client _client;
  FiqhCourse? _course;

  Future<File> _file(String name) async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/fiqh/$name');
  }

  Future<FiqhCourse> course() async {
    final cached = _course;
    if (cached != null) return cached;
    const name = 'lessons.json';
    final file = await _file(name);
    Map<String, dynamic> data;
    if (await file.exists()) {
      data = json.decode(await file.readAsString()) as Map<String, dynamic>;
      _refresh(name, (data['version'] as num?)?.toInt() ?? 0); // sans attendre
    } else {
      data = await _download(name);
      await file.parent.create(recursive: true);
      await file.writeAsString(json.encode(data));
    }
    return _course = FiqhCourse.fromJson(data);
  }

  Future<Map<String, dynamic>> _download(String name) async {
    final res = await _client.get(Uri.parse('$baseUrl$name')).timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
    return json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  Future<void> _refresh(String name, int version) async {
    try {
      final fresh = await _download(name);
      if (((fresh['version'] as num?)?.toInt() ?? 0) > version) {
        await (await _file(name)).writeAsString(json.encode(fresh));
      }
    } catch (_) {
      // Hors ligne : on garde la copie locale.
    }
  }

  // --- Progression : meilleur score de chaque leçon (en %) ---
  static const _scoreKey = 'fiqh_lessons_score_v1';

  Future<Map<String, int>> scores() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final e in prefs.getStringList(_scoreKey) ?? const <String>[])
        if (e.contains(':')) e.split(':').first: int.tryParse(e.split(':').last) ?? 0,
    };
  }

  Future<void> saveScore(String id, int percent) async {
    // Révision espacée : chaque résultat compte, même sous le meilleur score.
    await ReviewStore.instance.result('fiqh', id, good: percent >= 75);
    final all = await scores();
    if ((all[id] ?? -1) >= percent) return;
    all[id] = percent;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_scoreKey, [for (final e in all.entries) '${e.key}:${e.value}']);
  }
}

// ---------------------------------------------------------------------------
// Modèles
// ---------------------------------------------------------------------------

class FiqhPillar {
  const FiqhPillar({required this.id, required this.title, required this.arabic, this.note});
  final String id;
  final String title;
  final String arabic;
  final String? note;

  static FiqhPillar fromJson(Map<String, dynamic> j) => FiqhPillar(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        arabic: j['arabic'] as String? ?? '',
        note: j['note'] as String?,
      );
}

class FiqhItem {
  const FiqhItem({required this.fr, this.ar, this.note});
  final String fr;
  final String? ar;
  final String? note;

  static FiqhItem fromJson(Map<String, dynamic> j) =>
      FiqhItem(fr: j['fr'] as String? ?? '', ar: j['ar'] as String?, note: j['note'] as String?);
}

sealed class FiqhBlock {
  static FiqhBlock fromJson(Map<String, dynamic> j) => switch (j['type']) {
        'rule' => FiqhRule(j['fr'] as String? ?? ''),
        'note' => FiqhNote(j['fr'] as String? ?? ''),
        'evidence' => FiqhEvidence(
            ar: j['ar'] as String? ?? '', fr: j['fr'] as String? ?? '', ref: j['ref'] as String? ?? ''),
        'list' => FiqhList(
            j['title'] as String? ?? '',
            [for (final i in (j['items'] as List? ?? const [])) FiqhItem.fromJson(i as Map<String, dynamic>)],
          ),
        'table' => FiqhTable(
            [for (final h in (j['head'] as List? ?? const [])) '$h'],
            [
              for (final r in (j['rows'] as List? ?? const [])) [for (final c in r as List) '$c'],
            ],
          ),
        _ => FiqhText(j['fr'] as String? ?? ''),
      };
}

class FiqhText extends FiqhBlock {
  FiqhText(this.fr);
  final String fr;
}

/// Règle à retenir (encadrée).
class FiqhRule extends FiqhBlock {
  FiqhRule(this.fr);
  final String fr;
}

/// Précision, divergence entre savants, mise en garde.
class FiqhNote extends FiqhBlock {
  FiqhNote(this.fr);
  final String fr;
}

/// Preuve : verset ou hadith, en arabe, avec son sens et sa référence.
class FiqhEvidence extends FiqhBlock {
  FiqhEvidence({required this.ar, required this.fr, required this.ref});
  final String ar;
  final String fr;
  final String ref;
}

class FiqhList extends FiqhBlock {
  FiqhList(this.title, this.items);
  final String title;
  final List<FiqhItem> items;
}

class FiqhTable extends FiqhBlock {
  FiqhTable(this.head, this.rows);
  final List<String> head;
  final List<List<String>> rows;
}

class FiqhQuestion {
  const FiqhQuestion({required this.question, required this.options, required this.answer, required this.why});
  final String question;
  final List<String> options;
  final int answer;
  final String why;

  static FiqhQuestion fromJson(Map<String, dynamic> j) => FiqhQuestion(
        question: j['q'] as String? ?? '',
        options: [for (final o in (j['options'] as List? ?? const [])) '$o'],
        answer: (j['answer'] as num?)?.toInt() ?? 0,
        why: j['why'] as String? ?? '',
      );
}

class FiqhLesson {
  const FiqhLesson({
    required this.id,
    required this.pillar,
    required this.title,
    required this.arabic,
    required this.goal,
    required this.blocks,
    required this.sources,
    required this.quiz,
  });

  final String id;
  final String pillar;
  final String title;
  final String arabic;
  final String goal;
  final List<FiqhBlock> blocks;
  final String sources;
  final List<FiqhQuestion> quiz;

  static FiqhLesson fromJson(Map<String, dynamic> j) => FiqhLesson(
        id: j['id'] as String? ?? '',
        pillar: j['pillar'] as String? ?? '',
        title: j['title'] as String? ?? '',
        arabic: j['arabic'] as String? ?? '',
        goal: j['goal'] as String? ?? '',
        blocks: [for (final b in (j['blocks'] as List? ?? const [])) FiqhBlock.fromJson(b as Map<String, dynamic>)],
        sources: j['sources'] as String? ?? '',
        quiz: [for (final q in (j['quiz'] as List? ?? const [])) FiqhQuestion.fromJson(q as Map<String, dynamic>)],
      );
}

class FiqhCourse {
  const FiqhCourse({required this.title, required this.credit, required this.pillars, required this.lessons});
  final String title;
  final String credit;
  final List<FiqhPillar> pillars;
  final List<FiqhLesson> lessons;

  static FiqhCourse fromJson(Map<String, dynamic> j) => FiqhCourse(
        title: j['title'] as String? ?? '',
        credit: j['credit'] as String? ?? '',
        pillars: [for (final p in (j['pillars'] as List? ?? const [])) FiqhPillar.fromJson(p as Map<String, dynamic>)],
        lessons: [for (final l in (j['lessons'] as List? ?? const [])) FiqhLesson.fromJson(l as Map<String, dynamic>)],
      );
}

// ---------------------------------------------------------------------------
// Bibliothèque : livres complets (IslamHouse), lus avec le lecteur du module Usul
// ---------------------------------------------------------------------------

const _ihCredit = 'Traduction française : IslamHouse.com, bureau de prêche de Rabwah '
    '(Riyad). Diffusion gratuite autorisée sans modification du texte.';

UsulSource _ih(String url) => UsulSource(url: url, credit: _ihCredit, format: UsulFormat.islamhouse);

/// Livres de la bibliothèque, avec le pilier auquel ils se rattachent.
final fiqhBooks = <(String, UsulText)>[
  (
    'shahada',
    UsulText(
      id: 'fiqh-unicite',
      title: 'L\'unicité et la signification des deux témoignages',
      arabicTitle: 'الشَّهَادَتَانِ',
      author: 'Muḥammad ibn Ṣāliḥ al-ʿUthaymīn (m. 1421 H)',
      note: 'Le sens de « lā ilāha illā Allāh » et de « Muḥammad rasūlu Allāh ».',
      arabic: null,
      french: _ih('https://islamhouse.com/read/fr/1431'),
    ),
  ),
  (
    'shahada',
    UsulText(
      id: 'fiqh-conditions-islam',
      title: 'Les conditions de l\'Islam et les actes qui l\'annulent',
      arabicTitle: 'نَوَاقِضُ الإِسْلَامِ',
      author: 'ʿAbd al-ʿAzīz ibn Bāz (m. 1420 H)',
      note: 'Les conditions de l\'attestation de foi, puis les dix annulatifs de l\'Islam '
          'de l\'imam Muḥammad ibn ʿAbd al-Wahhāb (Nawāqiḍ al-Islām).',
      arabic: null,
      french: _ih('https://islamhouse.com/read/fr/1437'),
    ),
  ),
  (
    'tahara',
    UsulText(
      id: 'fiqh-ablutions',
      title: 'Épître sur les ablutions, les ablutions majeures et la prière',
      arabicTitle: 'الطَّهَارَةُ وَالصَّلَاةُ',
      author: 'Muḥammad ibn Ṣāliḥ al-ʿUthaymīn (m. 1421 H)',
      note: 'Ablutions, grand lavage, ablution sèche, prière du malade, prosternation de l\'oubli.',
      arabic: null,
      french: _ih('https://islamhouse.com/fr/books/414157/'),
    ),
  ),
  (
    'salat',
    UsulText(
      id: 'fiqh-priere',
      title: 'La description de la prière du Prophète ﷺ',
      arabicTitle: 'صِفَةُ صَلَاةِ النَّبِيِّ ﷺ',
      author: 'ʿAbd al-ʿAzīz ibn Bāz (m. 1420 H)',
      note: 'La prière pas à pas, d\'après la Sunna.',
      arabic: null,
      french: _ih('https://islamhouse.com/read/fr/1413'),
    ),
  ),
  (
    'salat',
    UsulText(
      id: 'fiqh-priere-qr',
      title: 'Questions/réponses importantes sur la prière',
      arabicTitle: 'فَتَاوَى فِي الصَّلَاةِ',
      author: 'ʿAbd al-ʿAzīz ibn Bāz (m. 1420 H)',
      note: '75 fatwas sur les règles de la prière.',
      arabic: null,
      french: _ih('https://islamhouse.com/read/fr/452564'),
    ),
  ),
  ('salat', shurutSalat),
  (
    'zakat',
    UsulText(
      id: 'fiqh-jeune-zakat',
      title: 'Épîtres sur le jeûne, la prière de tarāwīḥ et la zakat',
      arabicTitle: 'الصِّيَامُ وَالزَّكَاةُ',
      author: 'Muḥammad ibn Ṣāliḥ al-ʿUthaymīn (m. 1421 H)',
      note: 'Les règles du jeûne et de la zakat.',
      arabic: null,
      french: _ih('https://islamhouse.com/read/fr/364036'),
    ),
  ),
  (
    'hajj',
    UsulText(
      id: 'fiqh-hajj',
      title: 'Guide du pèlerin (hajj et ʿumra)',
      arabicTitle: 'الحَجُّ وَالعُمْرَةُ',
      author: 'Ṣāliḥ ibn Fawzān al-Fawzān',
      note: 'Le pèlerinage et la ʿumra, étape par étape.',
      arabic: null,
      french: _ih('https://islamhouse.com/fr/books/1421/'),
    ),
  ),
];

/// Livres d'un pilier (le livre sur le jeûne et la zakat sert aux deux).
List<UsulText> fiqhBooksFor(String pillar) => [
      for (final (p, b) in fiqhBooks)
        if (p == pillar || (pillar == 'sawm' && b.id == 'fiqh-jeune-zakat')) b,
    ];
