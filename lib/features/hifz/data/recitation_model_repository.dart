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
    required this.urls,
  });

  final String id;
  final String label;
  final String description;
  final int sizeMb;
  /// Sources, essayées dans l'ordre (GitHub, puis Hugging Face).
  final List<String> urls;

  String get fileName => 'quran-$id.bin';
}

const _gh = 'https://github.com/qalam-code/ayahpainter-douri-assets/releases/download/v1.0.0/';
const _hf = 'https://huggingface.co/ram-a-dhan/tarteel-whisper-quran-ggml/resolve/main/';

const recitationModels = <RecitationModel>[
  RecitationModel(
    id: 'base-q8',
    label: 'Précis',
    description: 'Recommandé : reconnaît mieux la récitation.',
    sizeMb: 82,
    urls: ['${_gh}quran-base-q8.bin', '${_hf}tarteel-ai-whisper-base-ar-quran-ggml-q8_0.bin'],
  ),
  RecitationModel(
    id: 'tiny-q8',
    label: 'Rapide',
    description: 'Plus léger et plus rapide, pour les téléphones modestes ; un peu moins précis.',
    sizeMb: 44,
    urls: ['${_gh}quran-tiny-q8.bin', '${_hf}tarteel-ai-whisper-tiny-ar-quran-ggml-q8_0.bin'],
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
      if (await f.exists()) {
        await _fixTextContext(f); // modèle déjà téléchargé avant la correction
        return (m, f.path);
      }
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
    Object? error;
    for (final url in model.urls) {
      if (await part.exists()) await part.delete();
      try {
        await _fetch(url, model, part, onProgress: onProgress, isCancelled: isCancelled);
        error = null;
        break;
      } on RecitationModelCancelled {
        rethrow;
      } catch (e) {
        error = e;
      }
    }
    if (error != null) throw error;

    await _fixTextContext(part);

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

  /// Télécharge depuis une source dans [part] et vérifie le fichier reçu.
  Future<void> _fetch(
    String url,
    RecitationModel model,
    File part, {
    void Function(int received, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final res = await _client
        .send(http.Request('GET', Uri.parse(url)))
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
  }

  /// La conversion publiée du modèle « base » annonce dans son en-tête une
  /// fenêtre de texte de 1024 (n_text_ctx), alors que ses données en ont 448,
  /// comme tous les modèles Whisper : whisper.cpp refuse alors de le charger.
  /// On corrige ce seul nombre (octets 24 à 27 de l'en-tête).
  static Future<void> _fixTextContext(File file) async {
    final raf = await file.open(mode: FileMode.append);
    try {
      await raf.setPosition(24);
      final b = await raf.read(4);
      final value = b[0] | (b[1] << 8) | (b[2] << 16) | (b[3] << 24);
      if (value == 1024) {
        await raf.setPosition(24);
        await raf.writeFrom(const [0xC0, 0x01, 0x00, 0x00]); // 448
      }
    } finally {
      await raf.close();
    }
  }

  /// Supprime le modèle de l'appareil.
  Future<void> delete() async {
    final dir = await _dir();
    if (await dir.exists()) await dir.delete(recursive: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
