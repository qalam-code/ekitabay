import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/http_client.dart';
import 'package:path_provider/path_provider.dart';

import 'reciter_repository.dart';

class AudioDownloadCancelled implements Exception {}

/// Fichiers audio des sourates, téléchargés en entier et gardés sur l'appareil :
///   <support>/audio/<lecture mp3quran>/<001…114>.mp3
/// Un téléchargement interrompu reprend là où il s'était arrêté (.part).
class AudioCacheRepository {
  AudioCacheRepository({http.Client? client}) : _client = client ?? createHttpClient();

  final http.Client _client;
  static const _timeout = Duration(seconds: 30);

  Future<Directory> _root() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/audio');
  }

  Future<File> fileFor(Reciter reciter, int surah) async => File(
      '${(await _root()).path}/${reciter.readId}/${surah.toString().padLeft(3, '0')}.mp3');

  Future<bool> isDownloaded(Reciter reciter, int surah) async =>
      (await fileFor(reciter, surah)).exists();

  /// Télécharge la sourate si besoin et renvoie le fichier local.
  /// [onProgress] reçoit (octets reçus, taille totale ou 0 si inconnue).
  /// [isCancelled] est consulté pendant le téléchargement.
  Future<File> ensure(
    Reciter reciter,
    int surah, {
    void Function(int received, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final file = await fileFor(reciter, surah);
    if (await file.exists()) return file;
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');

    var start = await part.exists() ? await part.length() : 0;
    final request = http.Request('GET', Uri.parse(reciter.audioUrl(surah)));
    if (start > 0) request.headers['Range'] = 'bytes=$start-';
    final response = await _client.send(request).timeout(_timeout);
    if (response.statusCode == 200) {
      start = 0; // reprise non acceptée : on repart de zéro
    } else if (response.statusCode != 206) {
      throw HttpException('Audio indisponible (${response.statusCode})');
    }
    final total = response.contentLength == null ? 0 : start + response.contentLength!;

    final sink = part.openWrite(mode: start == 0 ? FileMode.write : FileMode.append);
    var received = start;
    onProgress?.call(received, total);
    try {
      await for (final chunk in response.stream.timeout(_timeout)) {
        if (isCancelled?.call() ?? false) throw AudioDownloadCancelled();
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
    if (total > 0 && received != total) {
      throw const HttpException('Téléchargement interrompu');
    }
    return part.rename(file.path);
  }

  /// Espace occupé par l'audio téléchargé (octets).
  Future<int> usedBytes() async {
    final root = await _root();
    if (!await root.exists()) return 0;
    var total = 0;
    await for (final e in root.list(recursive: true)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  /// Supprime tout l'audio téléchargé.
  Future<void> deleteAll() async {
    final root = await _root();
    if (await root.exists()) await root.delete(recursive: true);
  }
}
