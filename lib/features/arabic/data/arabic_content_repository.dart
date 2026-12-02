import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';

/// Contenus du module Arabe hébergés sur GitHub (dossier content/arabic du
/// dépôt de l'application). Téléchargés à la première ouverture, gardés sur
/// l'appareil, puis mis à jour en arrière-plan quand une version plus récente
/// est publiée (champ « version » du fichier).
class ArabicContentRepository {
  ArabicContentRepository({http.Client? client}) : _client = client ?? createHttpClient();

  static const baseUrl =
      'https://raw.githubusercontent.com/qalam-code/ekitabay/main/content/arabic/';

  final http.Client _client;
  final Map<String, Map<String, dynamic>> _memory = {};

  Future<File> _file(String name) async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/arabic/$name');
  }

  /// Contenu JSON [name] (ex. « lessons.json »).
  Future<Map<String, dynamic>> load(String name) async {
    final cached = _memory[name];
    if (cached != null) return cached;
    final file = await _file(name);
    if (await file.exists()) {
      final data = json.decode(await file.readAsString()) as Map<String, dynamic>;
      _memory[name] = data;
      _refresh(name, (data['version'] as num?)?.toInt() ?? 0); // sans attendre
      return data;
    }
    final data = await _download(name);
    await file.parent.create(recursive: true);
    await file.writeAsString(json.encode(data));
    _memory[name] = data;
    return data;
  }

  Future<Map<String, dynamic>> _download(String name) async {
    final res = await _client
        .get(Uri.parse('$baseUrl$name'))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
    return json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// Remplace la copie locale si GitHub a une version plus récente ; la
  /// nouvelle version servira à la prochaine ouverture.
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
}

// ---------------------------------------------------------------------------
// Cours (lessons.json)
// ---------------------------------------------------------------------------

class ArabicPair {
  const ArabicPair(this.ar, this.fr);
  final String ar;
  final String fr;

  static ArabicPair fromJson(Map<String, dynamic> j) =>
      ArabicPair(j['ar'] as String? ?? '', j['fr'] as String? ?? '');
}

sealed class LessonBlock {
  static LessonBlock fromJson(Map<String, dynamic> j) => switch (j['type']) {
        'rule' => LessonRule(j['fr'] as String? ?? ''),
        'examples' => LessonExamples([
            for (final e in (j['items'] as List? ?? const [])) ArabicPair.fromJson(e as Map<String, dynamic>),
          ]),
        'table' => LessonTable(
            [for (final h in (j['head'] as List? ?? const [])) '$h'],
            [
              for (final r in (j['rows'] as List? ?? const []))
                [for (final c in r as List) '$c'],
            ],
          ),
        _ => LessonText(j['fr'] as String? ?? ''),
      };
}

class LessonText extends LessonBlock {
  LessonText(this.fr);
  final String fr;
}

class LessonRule extends LessonBlock {
  LessonRule(this.fr);
  final String fr;
}

class LessonExamples extends LessonBlock {
  LessonExamples(this.items);
  final List<ArabicPair> items;
}

class LessonTable extends LessonBlock {
  LessonTable(this.head, this.rows);
  final List<String> head;
  final List<List<String>> rows;
}

class QuizQuestion {
  const QuizQuestion({
    required this.question,
    required this.options,
    required this.answer,
    required this.why,
  });

  final String question;
  final List<String> options;
  final int answer;
  final String why;

  static QuizQuestion fromJson(Map<String, dynamic> j) => QuizQuestion(
        question: j['q'] as String? ?? '',
        options: [for (final o in (j['options'] as List? ?? const [])) '$o'],
        answer: (j['answer'] as num?)?.toInt() ?? 0,
        why: j['why'] as String? ?? '',
      );
}

class ArabicLesson {
  const ArabicLesson({
    required this.id,
    required this.part,
    required this.title,
    required this.arabic,
    required this.goal,
    required this.blocks,
    required this.vocab,
    required this.quiz,
  });

  final String id;

  /// « nahw » (grammaire) ou « sarf » (morphologie).
  final String part;
  final String title;
  final String arabic;
  final String goal;
  final List<LessonBlock> blocks;
  final List<ArabicPair> vocab;
  final List<QuizQuestion> quiz;

  static ArabicLesson fromJson(Map<String, dynamic> j) => ArabicLesson(
        id: j['id'] as String? ?? '',
        part: j['part'] as String? ?? 'nahw',
        title: j['title'] as String? ?? '',
        arabic: j['arabic'] as String? ?? '',
        goal: j['goal'] as String? ?? '',
        blocks: [
          for (final b in (j['blocks'] as List? ?? const [])) LessonBlock.fromJson(b as Map<String, dynamic>),
        ],
        vocab: [
          for (final v in (j['vocab'] as List? ?? const [])) ArabicPair.fromJson(v as Map<String, dynamic>),
        ],
        quiz: [
          for (final q in (j['quiz'] as List? ?? const [])) QuizQuestion.fromJson(q as Map<String, dynamic>),
        ],
      );
}

class ArabicCourse {
  const ArabicCourse({required this.title, required this.credit, required this.lessons});
  final String title;
  final String credit;
  final List<ArabicLesson> lessons;

  static ArabicCourse fromJson(Map<String, dynamic> j) => ArabicCourse(
        title: j['title'] as String? ?? '',
        credit: j['credit'] as String? ?? '',
        lessons: [
          for (final l in (j['lessons'] as List? ?? const [])) ArabicLesson.fromJson(l as Map<String, dynamic>),
        ],
      );
}

// ---------------------------------------------------------------------------
// Texte classique bilingue (ajurrumiyya.json)
// ---------------------------------------------------------------------------

class ClassicChapter {
  const ClassicChapter({required this.ar, required this.fr, required this.paragraphs});
  final String ar;
  final String fr;
  final List<ArabicPair> paragraphs;

  static ClassicChapter fromJson(Map<String, dynamic> j) => ClassicChapter(
        ar: j['ar'] as String? ?? '',
        fr: j['fr'] as String? ?? '',
        paragraphs: [
          for (final p in (j['paras'] as List? ?? const [])) ArabicPair.fromJson(p as Map<String, dynamic>),
        ],
      );
}

class ClassicText {
  const ClassicText({
    required this.title,
    required this.arabicTitle,
    required this.author,
    required this.credit,
    required this.chapters,
  });

  final String title;
  final String arabicTitle;
  final String author;
  final String credit;
  final List<ClassicChapter> chapters;

  static ClassicText fromJson(Map<String, dynamic> j) => ClassicText(
        title: j['title'] as String? ?? '',
        arabicTitle: j['arabicTitle'] as String? ?? '',
        author: j['author'] as String? ?? '',
        credit: j['credit'] as String? ?? '',
        chapters: [
          for (final c in (j['chapters'] as List? ?? const [])) ClassicChapter.fromJson(c as Map<String, dynamic>),
        ],
      );
}
