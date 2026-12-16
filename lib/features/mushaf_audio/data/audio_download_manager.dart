import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/errors/user_message.dart';
import '../../../core/notifications/notification_service.dart';
import '../../mushaf/data/models/mushaf_models.dart';
import 'audio_cache_repository.dart';
import 'reciter_repository.dart';

/// Une sourate à télécharger pour un récitateur.
class AudioDownloadJob {
  AudioDownloadJob(this.reciter, this.surah) {
    // Personne n'attend forcément le résultat (page quittée) : une erreur
    // ne doit pas remonter comme « non gérée ».
    completer.future.ignore();
  }

  final Reciter reciter;
  final MushafSurah surah;
  final completer = Completer<File>();
  int received = 0;
  int total = 0;
  bool cancelled = false;

  String get key => keyOf(reciter, surah.number);
  static String keyOf(Reciter r, int surah) => '${r.readId}-$surah';
  double? get progress => total > 0 ? (received / total).clamp(0, 1).toDouble() : null;
}

/// Téléchargements de l'audio des sourates, indépendants des pages : ils
/// continuent quand on quitte le lecteur. Une file (une sourate à la fois),
/// suivie par la pastille globale et par une notification Android.
class AudioDownloadManager extends ChangeNotifier {
  AudioDownloadManager({required this.cache, required this.notifications});

  final AudioCacheRepository cache;
  final NotificationService notifications;

  final _queue = <AudioDownloadJob>[];
  bool _running = false;
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastSystem = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _doneTimer;

  /// Sourate en cours de téléchargement, ou null.
  AudioDownloadJob? get current => _queue.isEmpty ? null : _queue.first;

  /// Sourates en attente après celle en cours.
  int get waiting => _queue.length > 1 ? _queue.length - 1 : 0;

  /// Dernière sourate terminée (affichée « prête » quelques secondes).
  MushafSurah? get justDone => _justDone;
  MushafSurah? _justDone;

  /// Dernier échec (avec de quoi réessayer).
  String? get error => _error;
  String? _error;
  AudioDownloadJob? _failed;

  bool isQueued(Reciter r, int surah) => _queue.any((j) => j.key == AudioDownloadJob.keyOf(r, surah));

  /// Le fichier de la sourate : tout de suite s'il est déjà là, sinon après
  /// son téléchargement (partagé si la sourate est déjà dans la file).
  Future<File> request(Reciter reciter, MushafSurah surah) async {
    if (await cache.isDownloaded(reciter, surah.number)) return cache.fileFor(reciter, surah.number);
    final key = AudioDownloadJob.keyOf(reciter, surah.number);
    for (final j in _queue) {
      if (j.key == key && !j.cancelled) return j.completer.future;
    }
    final job = AudioDownloadJob(reciter, surah);
    _queue.add(job);
    if (_failed?.key == key) {
      _failed = null;
      _error = null;
    }
    notifyListeners();
    unawaited(_pump());
    return job.completer.future;
  }

  /// Annule la sourate [key] (en cours ou en attente).
  void cancel(String key) {
    for (final j in List.of(_queue)) {
      if (j.key != key) continue;
      j.cancelled = true;
      if (!identical(j, current)) {
        _queue.remove(j);
        j.completer.completeError(AudioDownloadCancelled());
      }
    }
    notifyListeners();
  }

  /// Annule le téléchargement en cours (bouton ✕, notification).
  void cancelCurrent() {
    final c = current;
    if (c != null) cancel(c.key);
  }

  void retry() {
    final f = _failed;
    if (f == null) return;
    _failed = null;
    _error = null;
    unawaited(request(f.reciter, f.surah));
  }

  void dismiss() {
    _failed = null;
    _error = null;
    _justDone = null;
    notifyListeners();
  }

  Future<void> _pump() async {
    if (_running) return;
    _running = true;
    while (_queue.isNotEmpty) {
      final job = _queue.first;
      try {
        final file = await cache.ensure(
          job.reciter,
          job.surah.number,
          onProgress: (received, total) {
            job.received = received;
            job.total = total;
            final now = DateTime.now();
            if (now.difference(_lastNotify).inMilliseconds > 150) {
              _lastNotify = now;
              notifyListeners();
            }
            if (now.difference(_lastSystem).inMilliseconds > 1000) {
              _lastSystem = now;
              _showProgress(job);
            }
          },
          isCancelled: () => job.cancelled,
        );
        _queue.remove(job);
        job.completer.complete(file);
        _markDone(job);
      } on AudioDownloadCancelled {
        _queue.remove(job);
        job.completer.completeError(AudioDownloadCancelled());
      } catch (e) {
        debugPrint('Téléchargement audio : $e');
        _queue.remove(job);
        job.completer.completeError(e);
        // Le lecteur ouvert affiche déjà l'erreur dans sa barre.
        if (job.key == playerKey) {
          notifyListeners();
          continue;
        }
        _failed = job;
        final s = e.toString();
        _error = s.contains('CERT') || s.contains('Handshake')
            ? 'Ce réseau bloque le téléchargement. Essayez un autre Wi-Fi.'
            : userMessage(e, fallback: 'Téléchargement impossible. Vérifiez la connexion.');
      }
      notifyListeners();
    }
    _running = false;
    unawaited(notifications.hideDownloadProgress());
  }

  /// Sourate attendue par le lecteur ouvert : terminée, elle est lue tout
  /// de suite, inutile d'annoncer « prête ».
  String? playerKey;

  void _markDone(AudioDownloadJob job) {
    if (job.key == playerKey) {
      unawaited(notifications.hideDownloadProgress());
      return;
    }
    _justDone = job.surah;
    _doneTimer?.cancel();
    _doneTimer = Timer(const Duration(milliseconds: 2500), () {
      _justDone = null;
      notifyListeners();
    });
    unawaited(notifications.showDownloadDone(
      title: '${job.surah.englishName} est prête',
      body: 'À écouter hors ligne · ${job.reciter.name}',
      surah: job.surah.number,
    ));
  }

  void _showProgress(AudioDownloadJob job) {
    String mo(int b) => (b / (1024 * 1024)).toStringAsFixed(1);
    final more = waiting > 0 ? ' · +$waiting en attente' : '';
    unawaited(notifications.showDownloadProgress(
      title: 'Téléchargement · ${job.surah.englishName}$more',
      body: job.total > 0
          ? '${mo(job.received)} / ${mo(job.total)} Mo · ${job.reciter.name}'
          : '${mo(job.received)} Mo · ${job.reciter.name}',
      progress: job.total > 0 ? (job.received * 100 ~/ job.total) : 0,
      indeterminate: job.total <= 0,
      surah: job.surah.number,
    ));
  }
}
