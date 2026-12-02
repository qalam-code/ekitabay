import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_client.dart';

/// Une personne présentée dans la Ḥilya et les récits rapportés à son sujet.
class HilyaPerson {
  const HilyaPerson({required this.index, required this.name, required this.reports});
  final int index;
  final String name;
  final List<String> reports;
}

/// Ḥilyat al-Awliyāʾ wa Ṭabaqāt al-Aṣfiyāʾ d'Abû Nuʿaym al-Aṣbahânî (m. 430 H),
/// texte arabe numérisé par le projet OpenITI (licence CC BY-NC-SA 4.0).
/// Téléchargé une fois, découpé par personne, puis gardé :
///   <support>/salaf/hilya.json
class HilyaRepository {
  HilyaRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  List<HilyaPerson>? _memory;

  static const sourceUrl =
      'https://raw.githubusercontent.com/openiti/release/master/data/0430AbuNucaymIsbahani/'
      '0430AbuNucaymIsbahani.HilyatAwliya/0430AbuNucaymIsbahani.HilyatAwliya.JK000022-ara1.mARkdown';

  Future<File> _file() async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/salaf/hilya.json');
  }

  Future<bool> isDownloaded() async => (await _file()).exists();

  Future<List<HilyaPerson>> persons({void Function(int bytes)? onProgress}) async {
    if (_memory != null) return _memory!;
    final file = await _file();
    if (!await file.exists()) {
      final res = await _client
          .send(http.Request('GET', Uri.parse(sourceUrl)))
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
      final bytes = <int>[];
      await for (final chunk in res.stream.timeout(const Duration(seconds: 90))) {
        bytes.addAll(chunk);
        onProgress?.call(bytes.length);
      }
      final parsed = await compute(_split, utf8.decode(bytes, allowMalformed: true));
      await file.parent.create(recursive: true);
      await file.writeAsString(parsed);
    }
    final list = await compute(_decode, await file.readAsString());
    _memory = list;
    return list;
  }
}

/// Découpe le texte OpenITI : « ### $ nom » ouvre une personne, « # » un récit,
/// « ~~ » continue le récit ; les repères de page et de jalon sont retirés.
String _split(String text) {
  final start = text.indexOf('#META#Header#End#');
  final body = start >= 0 ? text.substring(start) : text;
  final noise = RegExp(r'PageV\d+P\d+|ms\d+|#META#Header#End#');
  final persons = <Map<String, Object>>[];
  Map<String, Object>? current;
  List<String> reports = [];
  StringBuffer? report;

  void closeReport() {
    final r = report?.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (r != null && r.isNotEmpty) reports.add(r);
    report = null;
  }

  void closePerson() {
    closeReport();
    if (current != null && reports.isNotEmpty) {
      current!['r'] = reports;
      persons.add(current!);
    }
    current = null;
    reports = [];
  }

  for (var line in const LineSplitter().convert(body)) {
    line = line.replaceAll(noise, ' ');
    if (line.startsWith('### \$')) {
      closePerson();
      current = {'n': line.substring(5).replaceAll(RegExp(r'[\[\]]'), '').trim()};
    } else if (line.startsWith('###')) {
      // autre titre (introduction, chapitres) : on ferme la personne en cours
      closePerson();
    } else if (line.startsWith('# ')) {
      closeReport();
      if (current != null) report = StringBuffer(line.substring(2));
    } else if (line.startsWith('~~')) {
      report?.write(' ${line.substring(2)}');
    }
  }
  closePerson();
  return json.encode(persons);
}

List<HilyaPerson> _decode(String body) {
  final list = json.decode(body) as List;
  return [
    for (var i = 0; i < list.length; i++)
      HilyaPerson(
        index: i,
        name: (list[i] as Map)['n'] as String,
        reports: ((list[i] as Map)['r'] as List).cast<String>(),
      ),
  ];
}
