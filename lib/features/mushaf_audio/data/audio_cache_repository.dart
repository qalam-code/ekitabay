import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:http/http.dart' as http;

import '../../../core/network/http_client.dart';
import 'package:path_provider/path_provider.dart';

import 'reciter_repository.dart';
import 'verse_assembler.dart';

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

  Future<bool> isDownloaded(Reciter reciter, int surah) async {
    final file = await fileFor(reciter, surah);
    if (!await file.exists()) return false;
    // EveryAyah : le minutage mesuré doit aussi être là.
    return !reciter.isEveryAyah || await File(_timingsPath(file)).exists();
  }

  static String _timingsPath(File audio) =>
      '${audio.path.substring(0, audio.path.length - '.mp3'.length)}.json';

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
    if (await isDownloaded(reciter, surah)) return file;
    await file.parent.create(recursive: true);
    if (reciter.isEveryAyah) {
      return _ensureVerses(reciter, surah, file, onProgress: onProgress, isCancelled: isCancelled);
    }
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

  /// EveryAyah : télécharge chaque verset (4 à la fois, reprise possible :
  /// les versets déjà reçus sont gardés), puis les assemble en un seul
  /// fichier de sourate et enregistre la durée exacte de chaque verset.
  /// Hors Al-Fātiḥa et At-Tawba, la basmala (001001) est placée en tête.
  Future<File> _ensureVerses(
    Reciter reciter,
    int surah,
    File file, {
    void Function(int received, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final count = VerseAssembler.ayahCounts[surah - 1];
    final withBasmala = surah != 1 && surah != 9;
    final parts = Directory('${file.path}.parts');
    await parts.create(recursive: true);
    // (sourate, verset) de chaque morceau, dans l'ordre de lecture
    final pieces = <(int, int)>[
      if (withBasmala) (1, 1),
      for (var a = 1; a <= count; a++) (surah, a),
    ];
    String pathOf((int, int) p) =>
        '${parts.path}/${p.$1.toString().padLeft(3, '0')}${p.$2.toString().padLeft(3, '0')}.mp3';

    final sizes = <int, int>{}; // index du morceau -> octets reçus
    for (var i = 0; i < pieces.length; i++) {
      final f = File(pathOf(pieces[i]));
      if (await f.exists()) sizes[i] = await f.length();
    }
    void report() {
      final received = sizes.values.fold<int>(0, (a, b) => a + b);
      final done = sizes.length;
      // taille totale estimée : moyenne des versets reçus × nombre de versets
      final total = done == 0 ? 0 : (received / done * pieces.length).round();
      onProgress?.call(received, done == pieces.length ? received : total);
    }

    report();
    var next = 0;
    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() ?? false) throw AudioDownloadCancelled();
        final i = next++;
        if (i >= pieces.length) return;
        if (sizes.containsKey(i)) continue;
        final target = File(pathOf(pieces[i]));
        final res = await _client
            .get(Uri.parse(reciter.verseUrl(pieces[i].$1, pieces[i].$2)))
            .timeout(_timeout);
        if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
          throw HttpException('Audio indisponible (${res.statusCode})');
        }
        final tmp = File('${target.path}.tmp');
        await tmp.writeAsBytes(res.bodyBytes, flush: true);
        await tmp.rename(target.path);
        sizes[i] = res.bodyBytes.length;
        report();
      }
    }

    await Future.wait(List.generate(4, (_) => worker()));
    if (isCancelled?.call() ?? false) throw AudioDownloadCancelled();

    // Assemblage hors du fil principal (quelques Mo à lire et écrire).
    final paths = [for (final p in pieces) pathOf(p)];
    final out = '${file.path}.part';
    final durations = await _assemble(paths, out);
    final timings = <List<int>>[];
    var t = withBasmala ? durations.first : 0;
    for (var a = 1; a <= count; a++) {
      final d = durations[withBasmala ? a : a - 1];
      timings.add([a, t, t + d]);
      t += d;
    }
    await File(_timingsPath(file)).writeAsString(json.encode(timings));
    final done = await File(out).rename(file.path);
    await parts.delete(recursive: true);
    return done;
  }

  // Fonction statique : la fermeture envoyée à l'isolat ne capture que ses
  // deux arguments (pas le client HTTP du dépôt).
  static Future<List<int>> _assemble(List<String> paths, String out) =>
      Isolate.run(() => VerseAssembler.assemble(paths, out));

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
