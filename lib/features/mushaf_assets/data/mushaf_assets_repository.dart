import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;

import '../../../core/network/http_client.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/riwaya/riwaya_config.dart';
import 'mushaf_assets_config.dart';

typedef DownloadProgress = void Function(int receivedBytes, int totalBytes);

class MushafAssetsException implements Exception {
  MushafAssetsException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Télécharge, vérifie et installe les images des pages de la riwaya [config].
///
/// Disposition sur l'appareil (un dossier par riwaya et par version) :
///   <support>/mushaf/<assetsVersion>/pages/page_001.png … page_604.png
///   <support>/mushaf/<assetsVersion>/.complete          (installation terminée)
///   <support>/mushaf/<assetsVersion>/download.zip.part  (téléchargement en cours)
///   <support>/mushaf/<assetsVersion>/download.zip       (archive vérifiée)
class MushafAssetsRepository {
  MushafAssetsRepository({http.Client? client})
      : _client = client ?? createHttpClient();

  final http.Client _client;

  /// Riwaya courante, fixée par RiwayaProvider.
  late RiwayaConfig config;

  static const _timeout = Duration(seconds: 30);

  Future<Directory> _root() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/mushaf/${config.assetsVersion}');
  }

  Future<Directory> pagesDirectory() async =>
      Directory('${(await _root()).path}/pages');

  Future<File> _completeMarker() async =>
      File('${(await _root()).path}/.complete');

  Future<File> _partialArchive() async =>
      File('${(await _root()).path}/download.zip.part');

  /// Archive vérifiée. extractFileToDisk (archive 4.x) déduit le format de
  /// l'extension : le fichier doit se terminer par .zip.
  Future<File> _verifiedArchive() async =>
      File('${(await _root()).path}/download.zip');

  /// Fichier image d'une page (1 à 604).
  Future<File> pageFile(int page) async => File(
      '${(await pagesDirectory()).path}/${MushafAssetsConfig.pageFileName(page)}');

  /// Les images sont-elles installées et utilisables ?
  Future<bool> isInstalled() async {
    if (!await (await _completeMarker()).exists()) return false;
    return await (await pageFile(1)).exists() &&
        await (await pageFile(MushafAssetsConfig.pageCount)).exists();
  }

  /// Octets déjà téléchargés lors d'une tentative précédente (reprise).
  Future<int> resumableBytes() async {
    final verified = await _verifiedArchive();
    if (await verified.exists()) return await verified.length();
    final part = await _partialArchive();
    return await part.exists() ? await part.length() : 0;
  }

  /// Télécharge l'archive (avec reprise), vérifie son empreinte puis
  /// l'extrait. Peut être rappelée sans risque après une erreur.
  Future<void> install({
    required DownloadProgress onProgress,
    void Function()? onVerifying,
    void Function()? onExtracting,
  }) async {
    final cfg = config; // la riwaya ne doit pas changer en cours de route
    final root = await _root();
    await root.create(recursive: true);
    var part = await _partialArchive();

    // Extraction précédente interrompue : on repart de l'archive déjà
    // téléchargée (elle sera revérifiée, sans nouveau téléchargement).
    final previous = await _verifiedArchive();
    if (await previous.exists()) {
      if (await part.exists()) await part.delete();
      part = await previous.rename(part.path);
    }

    await _download(cfg, part, onProgress);

    onVerifying?.call();
    final digest = await crypto.sha256.bind(part.openRead()).first;
    if (digest.toString() != cfg.archiveSha256) {
      await part.delete();
      throw MushafAssetsException(
          'Le fichier téléchargé est corrompu. Veuillez réessayer.');
    }

    onExtracting?.call();
    final archive = await part.rename((await _verifiedArchive()).path);
    final pagesDir = await pagesDirectory();
    if (await pagesDir.exists()) await pagesDir.delete(recursive: true);
    await pagesDir.create(recursive: true);
    final zipPath = archive.path;
    final outPath = pagesDir.path;
    // Extraction hors du thread UI.
    await Isolate.run(() => extractFileToDisk(zipPath, outPath));

    final count = await pagesDir
        .list()
        .where((e) => e is File && e.path.endsWith('.png'))
        .length;
    if (count < MushafAssetsConfig.pageCount) {
      throw MushafAssetsException(
          'Installation incomplète ($count/${MushafAssetsConfig.pageCount} pages).');
    }

    await archive.delete();
    await (await _completeMarker())
        .writeAsString(DateTime.now().toIso8601String());
    await _deleteOldVersions(cfg, root);
  }

  Future<void> _download(RiwayaConfig cfg, File part, DownloadProgress onProgress) async {
    final total = cfg.archiveSizeBytes;
    var start = await part.exists() ? await part.length() : 0;
    if (start == total) {
      onProgress(total, total);
      return;
    }
    if (start > total) {
      await part.delete();
      start = 0;
    }

    final request = http.Request('GET', Uri.parse(cfg.archiveUrl));
    if (start > 0) request.headers['Range'] = 'bytes=$start-';

    final response = await _client.send(request).timeout(_timeout);
    if (response.statusCode == 200) {
      start = 0; // Le serveur ignore la reprise : on repart de zéro.
    } else if (response.statusCode != 206) {
      throw MushafAssetsException(
          'Le serveur a répondu ${response.statusCode}. Réessayez plus tard.');
    }

    final sink =
        part.openWrite(mode: start == 0 ? FileMode.write : FileMode.append);
    var received = start;
    onProgress(received, total);
    try {
      await for (final chunk in response.stream.timeout(_timeout)) {
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
    } finally {
      await sink.flush();
      await sink.close();
    }

    if (received != total) {
      throw MushafAssetsException(
          'Téléchargement interrompu. Il reprendra là où il s\'est arrêté.');
    }
  }

  /// Supprime les anciennes versions de la même riwaya (jamais celles des autres).
  Future<void> _deleteOldVersions(RiwayaConfig cfg, Directory current) async {
    await for (final entity in current.parent.list()) {
      final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entity is Directory &&
          entity.path != current.path &&
          name.startsWith('${cfg.id}_')) {
        try {
          await entity.delete(recursive: true);
        } catch (_) {/* sans gravité */}
      }
    }
  }
}
