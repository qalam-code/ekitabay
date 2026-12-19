import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/riwaya/riwaya_config.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../../data/audio_cache_repository.dart';
import '../../data/audio_download_manager.dart';
import '../../data/ayah_timing_repository.dart';
import '../../data/reciter_repository.dart';

/// Réglages du lecteur (mémorisés).
class PlayerSettings {
  const PlayerSettings({
    this.verseRepeat = 1,
    this.rangeRepeat = 1,
    this.pauseSeconds = 0,
    this.speed = 1.0,
  });

  /// Nombre de lectures de chaque verset (1 = pas de répétition, 0 = sans fin).
  final int verseRepeat;

  /// Nombre de lectures d'une plage de versets (1 = une fois, 0 = sans fin).
  final int rangeRepeat;

  /// Silence avant chaque répétition (verset ou plage).
  final int pauseSeconds;

  /// Vitesse de récitation.
  final double speed;

  PlayerSettings copyWith({int? verseRepeat, int? rangeRepeat, int? pauseSeconds, double? speed}) =>
      PlayerSettings(
        verseRepeat: verseRepeat ?? this.verseRepeat,
        rangeRepeat: rangeRepeat ?? this.rangeRepeat,
        pauseSeconds: pauseSeconds ?? this.pauseSeconds,
        speed: speed ?? this.speed,
      );

  Map<String, dynamic> toJson() => {
        'verseRepeat': verseRepeat,
        'rangeRepeat': rangeRepeat,
        'pauseSeconds': pauseSeconds,
        'speed': speed,
      };

  factory PlayerSettings.fromJson(Map<String, dynamic> j) => PlayerSettings(
        verseRepeat: j['verseRepeat'] as int? ?? 1,
        rangeRepeat: j['rangeRepeat'] as int? ?? 1,
        pauseSeconds: j['pauseSeconds'] as int? ?? 0,
        speed: (j['speed'] as num?)?.toDouble() ?? 1.0,
      );
}

/// Lecture audio verset par verset : la sourate est lue en streaming et le
/// verset en cours est déduit de la position de lecture grâce au minutage.
/// Gère la répétition de chaque verset et la répétition d'une plage de versets.
/// Positionnement exact dans les MP3 de récitation.
///
/// Par défaut, Android suppose un débit constant pour aller à une position :
/// avec les MP3 à débit variable de certains récitateurs, il arrive quelques
/// secondes trop tôt, dans la fin du verset précédent. L'index des trames
/// (construit une fois à l'ouverture du fichier) donne la position exacte.
const _preciseSeek = ProgressiveAudioSourceOptions(
  androidExtractorOptions: AndroidExtractorOptions(
    constantBitrateSeekingEnabled: false,
    mp3Flags: AndroidExtractorOptions.flagMp3EnableIndexSeeking,
  ),
  darwinAssetOptions: DarwinAssetOptions(preferPreciseDurationAndTiming: true),
);

class MushafAudioProvider extends ChangeNotifier {
  MushafAudioProvider({
    required this.player,
    required this.timings,
    required this.mushaf,
    required this.audioCache,
    required this.downloads,
  }) {
    downloads.addListener(_onDownloadProgress);
    _positionSub = player.positionStream.listen(_onPosition);
    _stateSub = player.playerStateStream.listen(_onPlayerState);
  }

  final AudioPlayer player;

  /// Téléchargements de l'audio (continuent quand on quitte le lecteur).
  final AudioDownloadManager downloads;

  /// Sourate attendue par le lecteur (clé du téléchargement), ou null.
  String? _waitingKey;
  set _waiting(String? key) {
    _waitingKey = key;
    downloads.playerKey = key;
  }

  void _onDownloadProgress() {
    final job = downloads.current;
    if (!_downloading || job == null || job.key != _waitingKey) return;
    _downloadReceived = job.received;
    _downloadTotal = job.total;
    notifyListeners();
  }

  /// Annule le téléchargement attendu par le lecteur, puis arrête.
  Future<void> cancelDownload() async {
    final key = _waitingKey;
    if (key != null) downloads.cancel(key);
    await stop();
  }
  final AyahTimingRepository timings;
  final MushafRepository mushaf;
  final AudioCacheRepository audioCache;

  /// Riwaya courante, fixée par RiwayaProvider.
  late RiwayaConfig config;

  int get _lastSerial => config.totalAyahs;

  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<PlayerState> _stateSub;

  int? _surah; // sourate chargée dans le lecteur
  List<AyahTiming> _timings = const [];
  int? _currentSerial;
  bool _loading = false;
  bool _advancing = false;
  bool _repeating = false; // retour en arrière (répétition) en cours
  DateTime _lastJump = DateTime.fromMillisecondsSinceEpoch(0);
  String? _error;
  String? _warning;

  // --- extrait isolé (exemples du Tajwid), hors lecture des sourates ---
  String? _clipId;

  // --- téléchargement de la sourate (audio gardé sur l'appareil) ---
  bool _downloading = false;
  int _downloadReceived = 0;
  int _downloadTotal = 0;
  int _downloadToken = 0; // change pour annuler un téléchargement en cours

  // --- répétitions ---
  int _verseCount = 1; // lecture en cours du verset (1 = première)
  int? _rangeStart;
  int? _rangeEnd;
  int _rangeRepeat = 1;
  int _rangeCount = 1; // passage en cours dans la plage

  /// Plage terminée : la lecture est mise en pause à la fin de ce verset.
  /// Tant qu'elle n'est pas relancée, les dernières positions reçues du
  /// lecteur ne doivent plus déclencher de répétition.
  int? _haltedAt;

  /// La fin du verset en cours ne compte qu'une fois par passage : elle est
  /// « réarmée » seulement quand la lecture est revue nettement avant la fin
  /// du verset. Sans cela, une position ancienne reçue après un retour en
  /// arrière (téléphone lent) comptait comme une nouvelle fin et relançait
  /// la répétition sans fin.
  bool _endArmed = false;

  /// Après un saut (début de lecture, répétition), verset attendu : tant que
  /// le lecteur n'y est pas réellement, ses positions sont ignorées (elles
  /// pourraient faire croire à un changement de verset et remettre le
  /// compteur de répétitions à zéro).
  int? _awaiting;

  /// Verset en cours de récitation (numéro en série), ou null.
  int? get currentSerial => _currentSerial;
  bool get isPlaying => player.playing;
  bool get isLoading => _loading;
  bool get hasSession => _surah != null;

  /// Extrait en cours (voir [playClip]), ou null.
  String? get clipId => _clipId;
  String? get errorMessage => _error;

  /// Avertissement non bloquant (minutage incomplet pour la sourate en cours).
  String? get warningMessage => _warning;

  /// Téléchargement de l'audio de la sourate en cours.
  bool get isDownloading => _downloading;
  int get downloadReceived => _downloadReceived;
  int get downloadTotal => _downloadTotal;
  String get riwayaName => config.name;

  /// Plage en cours de répétition (numéros en série), ou null.
  int? get rangeStart => _rangeStart;
  int? get rangeEnd => _rangeEnd;
  bool get hasRange => _rangeStart != null;
  int get rangeCount => _rangeCount;
  int get rangeRepeat => _rangeRepeat;
  int get verseCount => _verseCount;

  // --- récitateur ---
  static const _reciterKey = 'reciter_v1';
  Reciter _reciter = Reciter.alafasy;

  /// Récitateur choisi dans les paramètres.
  Reciter get reciter => _reciter;
  String get reciterName => _reciter.name;

  // --- réglages du lecteur ---
  static const _settingsKey = 'player_settings_v1';
  PlayerSettings _settings = const PlayerSettings();
  PlayerSettings get settings => _settings;

  /// Au démarrage : reprend le récitateur et les réglages mémorisés.
  Future<void> restoreReciter() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final r = prefs.getString(_reciterKey);
      if (r != null) _reciter = Reciter.fromJson(json.decode(r) as Map<String, dynamic>);
      // Choix d'une ancienne version (mp3quran ou quran.com) : même
      // récitateur chez EveryAyah s'il y est (minutage exact).
      // Récitateur absent d'EveryAyah : al-ʿAfāsy (seul EveryAyah est proposé).
      if (!_reciter.isEveryAyah) {
        _reciter = Reciter.everyAyahTwin(_reciter) ?? Reciter.alafasy;
        await prefs.setString(_reciterKey, json.encode(_reciter.toJson()));
      }
      final s = prefs.getString(_settingsKey);
      if (s != null) _settings = PlayerSettings.fromJson(json.decode(s) as Map<String, dynamic>);
    } catch (_) {/* valeurs illisibles : réglages par défaut */}
    await player.setSpeed(_settings.speed);
  }

  /// Change de récitateur (la récitation en cours est arrêtée).
  Future<void> setReciter(Reciter reciter) async {
    if (reciter.readId == _reciter.readId) return;
    if (hasSession) await stop();
    _reciter = reciter;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_reciterKey, json.encode(reciter.toJson()));
  }

  Future<void> updateSettings(PlayerSettings settings) async {
    _settings = settings;
    if (!hasRange) _rangeRepeat = settings.rangeRepeat;
    await player.setSpeed(settings.speed);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, json.encode(settings.toJson()));
  }

  /// Lit un extrait d'un fichier audio local (un verset, ou quelques mots
  /// avec [start] et [end]), [times] fois de suite. Arrête la récitation en cours.
  Future<void> playClip({
    required String id,
    required String path,
    required String title,
    String artist = '',
    Duration? start,
    Duration? end,
    int times = 1,
  }) async {
    await stop();
    _clipId = id;
    notifyListeners();
    try {
      await player.setAudioSources([
        for (var i = 0; i < times; i++)
          ClippingAudioSource(
            child: ProgressiveAudioSource(Uri.file(path), options: _preciseSeek),
            start: start,
            end: end,
            // affiché dans la notification et sur l'écran verrouillé
            tag: MediaItem(id: '$id#$i', title: title, artist: artist, album: 'eKitabay'),
          ),
      ]);
      if (_clipId != id) return; // remplacé entre-temps
      unawaited(player.play());
    } catch (e) {
      debugPrint('Audio (extrait) : $e');
      _clipId = null;
      _error = 'Lecture impossible.';
      notifyListeners();
    }
  }

  /// Lance la lecture à partir du verset [serial] (sans plage).
  Future<void> playFrom(int serial) async {
    _clearRange();
    await _playAt(serial);
  }

  /// Répète les versets [start] à [end] (même sourate), [repeat] fois (0 = sans fin).
  Future<void> playRange(int start, int end, {int? repeat}) async {
    if (end < start) return;
    _rangeStart = start;
    _rangeEnd = end;
    _rangeRepeat = repeat ?? _settings.rangeRepeat;
    _rangeCount = 1;
    await _playAt(start);
  }

  /// Arrête la répétition de la plage (la lecture continue normalement).
  void cancelRange() {
    _clearRange();
    notifyListeners();
  }

  void _clearRange() {
    _rangeStart = _rangeEnd = null;
    _rangeCount = 1;
  }

  Future<void> _playAt(int serial) async {
    if (serial < 1 || serial > _lastSerial) return;
    if (_clipId != null) {
      _clipId = null;
      _surah = null; // le lecteur contient l'extrait : recharger la sourate
    }
    final ref = mushaf.refOf(serial);
    final surah = ref.surah.number;
    _error = null;
    _loading = true;
    _haltedAt = null;
    _endArmed = false;
    _awaiting = serial;
    _currentSerial = serial;
    _verseCount = 1;
    notifyListeners();
    int? token; // jeton du téléchargement lancé par cet appel
    try {
      if (_surah != surah) {
        // Audio de toute la sourate : téléchargé une fois par récitateur,
        // puis lu depuis l'appareil (hors ligne les fois suivantes).
        token = ++_downloadToken;
        if (!await audioCache.isDownloaded(_reciter, surah)) {
          _downloading = true;
          _downloadReceived = 0;
          _downloadTotal = 0;
          notifyListeners();
        }
        // Le téléchargement est confié au gestionnaire : il continue même
        // si l'utilisateur quitte la page (le lecteur, lui, n'attend plus).
        _waiting = AudioDownloadJob.keyOf(_reciter, surah);
        final file = await downloads.request(_reciter, ref.surah);
        if (token != _downloadToken) return; // arrêté pendant le téléchargement
        _downloading = false;
        _waiting = null;
        // Minutage lu après le téléchargement : pour EveryAyah, il est mesuré
        // pendant l'assemblage des versets.
        final t = await timings.forSurah(_reciter.readId, surah, ayahCount: ref.surah.ayahCount);
        if (token != _downloadToken) return;
        // Minutage incomplet chez certains récitateurs (un verset manquant) :
        // on lit quand même, le surlignage de ce verset sera approximatif.
        _warning = t.length != ref.surah.ayahCount
            ? 'Minutage partiel pour cette sourate : surlignage approximatif.'
            : null;
        final length = await player.setAudioSource(ProgressiveAudioSource(
          Uri.file(file.path),
          options: _preciseSeek,
          // affiché dans la notification et sur l'écran verrouillé
          tag: MediaItem(
            id: '${_reciter.readId}-$surah',
            title: '${ref.surah.number}. ${ref.surah.englishName}',
            artist: _reciter.name,
            album: 'eKitabay',
          ),
        ));
        // Garde-fou : fichier nettement plus long que le minutage (plus de
        // 8 s après la fin du dernier verset) : minutage fait pour un autre
        // enregistrement, les versets ne tombent pas juste.
        if (length != null && t.isNotEmpty && length.inMilliseconds - t.last.end > 8000) {
          _warning = 'Minutage approximatif pour ce récitateur : choisissez-en un autre '
              '(par exemple al-ʿAfāsy) pour un suivi précis des versets.';
        }
        _timings = t;
        _surah = surah;
      }
      final timing = _timingOf(serial);
      // Début de sourate : on part du tout début du fichier pour entendre la
      // basmala (et l'isti'âdha) que le récitateur prononce avant le verset 1.
      // Pas pour la répétition d'un seul verset (mémorisation).
      final singleVerse = _rangeStart != null && _rangeStart == _rangeEnd;
      final fromStart = ref.ayah == 1 && !singleVerse;
      await player.seek(Duration(milliseconds: fromStart ? 0 : (timing?.start ?? 0)));
      _lastJump = DateTime.now();
      _loading = false;
      notifyListeners();
      unawaited(player.play());
    } on AudioDownloadCancelled {
      // remplacé par une autre demande ou arrêté : rien à afficher
      if (token != _downloadToken) return;
      _loading = false;
      _downloading = false;
      _waiting = null;
      notifyListeners();
    } catch (e) {
      debugPrint('Audio : $e');
      if (token != null && token != _downloadToken) return;
      _downloading = false;
      _loading = false;
      _waiting = null;
      final s = e.toString();
      // Réseau qui intercepte HTTPS (Wi-Fi d'entreprise, pare-feu, antivirus) :
      // le certificat présenté n'est pas reconnu par le téléphone.
      _error = s.contains('CERT') || s.contains('Handshake')
          ? 'Connexion refusée : ce réseau intercepte les échanges sécurisés. '
              'Essayez un autre Wi-Fi ou les données mobiles.'
          : 'Téléchargement ou lecture impossible. Vérifiez votre connexion Internet.';
      notifyListeners();
    }
  }

  /// Minutage du verset ; s'il manque (minutage partiel), celui du verset
  /// précédent le plus proche, qui contient alors aussi ce verset.
  AyahTiming? _timingOf(int serial) {
    final surah = _surah;
    if (surah == null || _timings.isEmpty) return null;
    final ayah = serial - mushaf.surahs[surah - 1].firstSerial + 1;
    AyahTiming? before, after;
    for (final t in _timings) {
      if (t.ayah == ayah) return t;
      if (t.ayah < ayah && (before == null || t.ayah > before.ayah)) before = t;
      if (t.ayah > ayah && (after == null || t.ayah < after.ayah)) after = t;
    }
    // Verset absent du minutage (souvent le dernier de la sourate, chez
    // certains récitateurs) : il commence où finit le précédent et finit où
    // commence le suivant, ou à la fin du fichier.
    if (before != null) return AyahTiming(ayah, before.end, after?.start ?? before.end + 3600000);
    return _timings.first;
  }

  void pause() => player.pause();

  void resume() {
    if (_surah == null) return;
    _haltedAt = null;
    _verseCount = 1;
    unawaited(player.play());
  }

  Future<void> next() async {
    final s = _currentSerial;
    if (s != null && s < _lastSerial) await _playAt(s + 1);
  }

  Future<void> previous() async {
    final s = _currentSerial;
    if (s != null && s > 1) await _playAt(s - 1);
  }

  Future<void> stop() async {
    // Le lecteur n'attend plus la sourate ; son téléchargement continue
    // (voir [cancelDownload] pour l'annuler).
    _downloadToken++;
    _downloading = false;
    _waiting = null;
    _loading = false;
    await player.stop();
    _clipId = null;
    _warning = null;
    _surah = null;
    _timings = const [];
    _currentSerial = null;
    _haltedAt = null;
    _clearRange();
    notifyListeners();
  }

  /// Revient au début du verset [serial] (même sourate), après la pause réglée.
  Future<void> _jumpBack(int serial) async {
    final t = _timingOf(serial);
    if (t == null) return;
    _repeating = true;
    _endArmed = false;
    _awaiting = serial;
    if (_settings.pauseSeconds > 0) {
      await player.pause();
      await Future.delayed(Duration(seconds: _settings.pauseSeconds));
      if (_surah == null) {
        _repeating = false;
        return; // arrêté pendant la pause
      }
    }
    await player.seek(Duration(milliseconds: t.start));
    _lastJump = DateTime.now();
    _currentSerial = serial;
    notifyListeners();
    unawaited(player.play());
    _repeating = false;
  }

  /// Fin du verset en cours : répétition du verset, de la plage, ou suite normale.
  /// Renvoie true si la lecture a été redirigée (pas de passage au verset suivant).
  bool _onVerseEnd(int serial) {
    // Plage d'un seul verset (« répéter ce verset ») : le nombre de passages
    // suffit, on n'y ajoute pas la répétition de chaque verset.
    final singleVerse = _rangeStart != null && _rangeStart == _rangeEnd;
    final verseRepeat = singleVerse ? 1 : _settings.verseRepeat;
    if (verseRepeat == 0 || _verseCount < verseRepeat) {
      _verseCount++;
      unawaited(_jumpBack(serial));
      return true;
    }
    _verseCount = 1;

    if (_rangeStart != null && serial == _rangeEnd) {
      if (_rangeRepeat == 0 || _rangeCount < _rangeRepeat) {
        _rangeCount++;
        unawaited(_jumpBack(_rangeStart!));
      } else {
        // plage terminée : on s'arrête à la fin du dernier verset
        _haltedAt = serial;
        player.pause();
        _clearRange();
      }
      notifyListeners();
      return true;
    }
    return false;
  }

  void _onPosition(Duration position) {
    final surah = _surah;
    if (surah == null || _timings.isEmpty || _loading || _repeating || _haltedAt != null) return;
    // juste après un retour en arrière, on ignore les positions encore anciennes
    if (DateTime.now().difference(_lastJump).inMilliseconds < 400) return;
    final ms = position.inMilliseconds;

    final awaited = _awaiting;
    if (awaited != null) {
      final t = _timingOf(awaited);
      if (t != null && !(ms >= t.start - 300 && ms < t.end - 200)) return;
      _awaiting = null;
    }

    // Fin du verset en cours atteinte ?
    final current = _currentSerial;
    if (current != null) {
      final t = _timingOf(current);
      if (t != null) {
        if (ms >= t.start - 200 && ms < t.end - 300) _endArmed = true;
        if (_endArmed && ms >= t.end - 60 && ms < t.end + 1500) {
          _endArmed = false;
          if (_onVerseEnd(current)) return;
        }
      }
    }

    // Dernier verset dont le début est déjà passé (recherche dichotomique).
    var lo = 0, hi = _timings.length - 1, idx = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (_timings[mid].start <= ms) {
        idx = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    if (idx < 0) return; // isti'adha / basmala avant le premier verset
    final serial = mushaf.surahs[surah - 1].firstSerial + _timings[idx].ayah - 1;
    if (serial != _currentSerial) {
      _currentSerial = serial;
      _verseCount = 1;
      notifyListeners();
    }
  }

  Future<void> _onPlayerState(PlayerState state) async {
    if (_clipId != null) {
      // Extrait terminé : on libère le bouton « Écouter ».
      if (state.processingState == ProcessingState.completed) {
        _clipId = null;
        await player.pause();
      }
      notifyListeners();
      return;
    }
    if (state.processingState == ProcessingState.completed &&
        !_advancing &&
        !_repeating &&
        _haltedAt == null) {
      final surah = _surah;
      final current = _currentSerial;
      // Dernier verset de la sourate : il peut encore devoir être répété.
      if (current != null && _onVerseEnd(current)) return;
      // Fin de sourate : on enchaîne sur la suivante.
      if (surah != null && surah < 114) {
        _advancing = true;
        await _playAt(mushaf.surahs[surah].firstSerial);
        _advancing = false;
        return;
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    downloads.removeListener(_onDownloadProgress);
    _positionSub.cancel();
    _stateSub.cancel();
    super.dispose();
  }
}

