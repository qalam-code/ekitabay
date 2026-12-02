import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/http_client.dart';

/// Modèle de reconnaissance de la récitation : Whisper affiné sur le Coran
/// par Tarteel AI (licence Apache-2.0), converti au format whisper.cpp.
class RecitationModel {
  const RecitationModel({
    required this.id,
    required this.label,
    required this.description,
    required this.sizeMb,
    required this.url,
  });

  final String id;
  final String label;
  final String description;
  final int sizeMb;
  final String url;

  String get fileName => 'quran-$id.bin';
}

const _hf = 'https://huggingface.co/ram-a-dhan/tarteel-whisper-quran-ggml/resolve/main/';

const recitationModels = <RecitationModel>[
  RecitationModel(
    id: 'base-q8',
    label: 'Précis',
    description: 'Recommandé : reconnaît mieux la récitation.',
    sizeMb: 82,
    url: '${_hf}tarteel-ai-whisper-base-ar-quran-ggml-q8_0.bin',
  ),
  RecitationModel(
    id: 'tiny-q8',
    label: 'Rapide',
    description: 'Plus léger et plus rapide, pour les téléphones modestes ; un peu moins précis.',
    sizeMb: 44,
    url: '${_hf}tarteel-ai-whisper-tiny-ar-quran-ggml-q8_0.bin',
  ),
];

class RecitationModelCancelled implements Exception {}

/// Télécharge le modèle une seule fois et le garde sur l'appareil :
///   <support>/recitation/quran-<id>.bin
class RecitationModelRepository {
  RecitationModelRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  static const _key = 'recitation_model_v1';

  Future<Directory> _dir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/recitation');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Modèle installé (fichier présent), ou null.
  Future<(RecitationModel, String)?> installed() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_key);
    final dir = await _dir();
    for (final m in [
      ...recitationModels.where((m) => m.id == id),
      ...recitationModels.where((m) => m.id != id),
    ]) {
      final f = File('${dir.path}/${m.fileName}');
      if (await f.exists()) return (m, f.path);
    }
    return null;
  }

  /// Télécharge [model] avec reprise impossible : un fichier partiel est
  /// effacé. Vérifie l'en-tête whisper.cpp avant de l'adopter.
  Future<String> download(
    RecitationModel model, {
    void Function(int received, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final dir = await _dir();
    final target = File('${dir.path}/${model.fileName}');
    final part = File('${target.path}.part');
    if (await part.exists()) await part.delete();

    final res = await _client
        .send(http.Request('GET', Uri.parse(model.url)))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw Exception('Le serveur a répondu ${res.statusCode}.');
    final total = res.contentLength ?? model.sizeMb * 1000000;
    final sink = part.openWrite();
    var received = 0;
    try {
      await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
        if (isCancelled?.call() ?? false) throw RecitationModelCancelled();
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (isCancelled?.call() ?? false) {
      await part.delete();
      throw RecitationModelCancelled();
    }
    // Téléchargement coupé avant la fin : fichier incomplet.
    if (res.contentLength != null && received != res.contentLength) {
      await part.delete();
      throw Exception('Téléchargement incomplet ($received / ${res.contentLength} octets).');
    }

    // En-tête « ggml » (0x67676d6c) : sinon ce n'est pas un modèle whisper.cpp.
    final head = await part.openRead(0, 4).fold<List<int>>([], (a, b) => a..addAll(b));
    if (head.length < 4 || head[0] != 0x6c || head[1] != 0x6d || head[2] != 0x67 || head[3] != 0x67) {
      await part.delete();
      throw Exception('Fichier reçu invalide.');
    }

    // Un seul modèle gardé à la fois.
    for (final m in recitationModels) {
      final f = File('${dir.path}/${m.fileName}');
      if (m.id != model.id && await f.exists()) await f.delete();
    }
    if (await target.exists()) await target.delete();
    await part.rename(target.path);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, model.id);
    return target.path;
  }

  /// Supprime le modèle de l'appareil.
  Future<void> delete() async {
    final dir = await _dir();
    if (await dir.exists()) await dir.delete(recursive: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
