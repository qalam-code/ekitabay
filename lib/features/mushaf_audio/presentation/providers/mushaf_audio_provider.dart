import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../../../core/riwaya/riwaya_config.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../data/ayah_timing_repository.dart';

/// Lecture audio verset par verset : la sourate est lue en streaming et le
/// verset en cours est déduit de la position de lecture grâce au minutage.
class MushafAudioProvider extends ChangeNotifier {
  MushafAudioProvider({
    required this.player,
    required this.timings,
    required this.mushaf,
  }) {
    _positionSub = player.positionStream.listen(_onPosition);
    _stateSub = player.playerStateStream.listen(_onPlayerState);
  }

  final AudioPlayer player;
  final AyahTimingRepository timings;
  final MushafRepository mushaf;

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
  String? _error;

  /// Verset en cours de récitation (numéro en série), ou null.
  int? get currentSerial => _currentSerial;
  bool get isPlaying => player.playing;
  bool get isLoading => _loading;
  bool get hasSession => _surah != null;
  String? get errorMessage => _error;
  String get reciterName => config.reciterName;
  String get riwayaName => config.name;

  /// Lance la lecture à partir du verset [serial] (1 à 6236).
  Future<void> playFrom(int serial) async {
    if (serial < 1 || serial > _lastSerial) return;
    final ref = mushaf.refOf(serial);
    final surah = ref.surah.number;
    _error = null;
    _loading = true;
    _currentSerial = serial;
    notifyListeners();
    try {
      if (_surah != surah) {
        final t = await timings.forSurah(config, surah);
        await player.setAudioSource(
          AudioSource.uri(Uri.parse(config.audioUrl(surah))),
        );
        _timings = t;
        _surah = surah;
      }
      final timing = _timings.where((t) => t.ayah == ref.ayah).firstOrNull;
      await player.seek(Duration(milliseconds: timing?.start ?? 0));
      _loading = false;
      notifyListeners();
      unawaited(player.play());
    } catch (e) {
      debugPrint('Audio : $e');
      _loading = false;
      _error = 'Lecture impossible. Vérifiez votre connexion Internet.';
      notifyListeners();
    }
  }

  void pause() => player.pause();

  void resume() {
    if (_surah == null) return;
    unawaited(player.play());
  }

  Future<void> next() async {
    final s = _currentSerial;
    if (s != null && s < _lastSerial) await playFrom(s + 1);
  }

  Future<void> previous() async {
    final s = _currentSerial;
    if (s != null && s > 1) await playFrom(s - 1);
  }

  Future<void> stop() async {
    await player.stop();
    _surah = null;
    _timings = const [];
    _currentSerial = null;
    notifyListeners();
  }

  void _onPosition(Duration position) {
    final surah = _surah;
    if (surah == null || _timings.isEmpty || _loading) return;
    final ms = position.inMilliseconds;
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
      notifyListeners();
    }
  }

  Future<void> _onPlayerState(PlayerState state) async {
    if (state.processingState == ProcessingState.completed && !_advancing) {
      // Fin de sourate : on enchaîne sur la suivante.
      final surah = _surah;
      if (surah != null && surah < 114) {
        _advancing = true;
        await playFrom(mushaf.surahs[surah].firstSerial);
        _advancing = false;
        return;
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _positionSub.cancel();
    _stateSub.cancel();
    super.dispose();
  }
}
