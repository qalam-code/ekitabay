import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:whisper_cpp_flutter_plus/whisper_cpp_flutter_plus.dart';

import '../../features/mushaf/data/mushaf_repository.dart';
import '../../features/mushaf_audio/data/audio_cache_repository.dart';
import '../../features/mushaf_audio/data/ayah_timing_repository.dart';
import '../../features/mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../injection_container.dart';

/// Vidéo de partage (image + son), fabriquée par les codecs du téléphone
/// (Android) : aucune bibliothèque ni modèle à télécharger.
class VideoMaker {
  static const _channel = MethodChannel('ekitabay/system');

  static bool get supported => Platform.isAndroid;

  /// Crée la vidéo et renvoie son fichier MP4. La première image est
  /// montrée pendant le son ; une seconde image (la traduction) suit
  /// pendant [tailMs], le temps de la lire.
  static Future<File> make({
    required List<String> imagePaths,
    required String audioPath,
    int startMs = 0,
    int endMs = 0,
    int tailMs = 0,
    required String name,
  }) async {
    final dir = await getTemporaryDirectory();
    final out = File('${dir.path}/$name.mp4');
    await _channel.invokeMethod<int>('makeVideo', {
      'images': imagePaths,
      'audio': audioPath,
      'startMs': startMs,
      'endMs': endMs,
      'tailMs': tailMs,
      'out': out.path,
    });
    return out;
  }
}

/// Son du verset [serial] avec le récitateur choisi : fichier de la sourate
/// (téléchargé une fois) et début/fin du verset.
Future<(String, int, int)> verseAudio(int serial, {void Function(int, int)? onProgress}) async {
  final ref = sl<MushafRepository>().refOf(serial);
  final reciter = sl<MushafAudioProvider>().reciter;
  final timings = await sl<AyahTimingRepository>()
      .forSurah(reciter.readId, ref.surah.number, ayahCount: ref.surah.ayahCount);
  final t = timings.where((t) => t.ayah == ref.ayah).firstOrNull;
  if (t == null) throw StateError('Minutage du verset indisponible pour ce récitateur.');
  final file = await sl<AudioCacheRepository>().ensure(reciter, ref.surah.number, onProgress: onProgress);
  // un peu de marge pour ne pas couper la dernière syllabe
  return (file.path, t.start, t.end + 250);
}

/// Enregistre la voix de l'utilisateur (récitation) dans un fichier WAV.
class VoiceRecorder {
  static const sampleRate = 44100;

  WhisperRecorder? _recorder;
  StreamSubscription<RecordingChunk>? _sub;
  final List<Float32List> _chunks = [];
  int _samples = 0;
  double level = 0;

  bool get isRecording => _recorder != null;
  Duration get duration => Duration(milliseconds: _samples * 1000 ~/ sampleRate);

  /// Démarre ; [onTick] est appelé à chaque morceau reçu (niveau, durée).
  Future<bool> start(void Function() onTick) async {
    final r = WhisperRecorder();
    if (!await r.requestPermission()) return false;
    _chunks.clear();
    _samples = 0;
    final stream = await r.start(sampleRate: sampleRate);
    _recorder = r;
    _sub = stream.listen((c) {
      _chunks.add(Float32List.fromList(c.samples));
      _samples += c.samples.length;
      var peak = 0.0;
      for (final v in c.samples) {
        final a = v.abs();
        if (a > peak) peak = a;
      }
      level = peak;
      onTick();
    });
    return true;
  }

  /// Arrête et écrit le WAV (16 bits, mono, volume normalisé).
  Future<File?> stop() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}
    _recorder = null;
    if (_samples < sampleRate ~/ 2) return null; // moins d'une demi-seconde
    var peak = 0.0;
    for (final c in _chunks) {
      for (final v in c) {
        if (v.abs() > peak) peak = v.abs();
      }
    }
    final gain = peak > 0.001 ? (0.9 / peak).clamp(1.0, 6.0) : 1.0;
    final data = ByteData(44 + _samples * 2);
    void str(int o, String s) {
      for (var i = 0; i < s.length; i++) {
        data.setUint8(o + i, s.codeUnitAt(i));
      }
    }

    str(0, 'RIFF');
    data.setUint32(4, 36 + _samples * 2, Endian.little);
    str(8, 'WAVE');
    str(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 1, Endian.little); // mono
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    str(36, 'data');
    data.setUint32(40, _samples * 2, Endian.little);
    var o = 44;
    for (final c in _chunks) {
      for (final v in c) {
        data.setInt16(o, (v * gain * 32767).round().clamp(-32768, 32767), Endian.little);
        o += 2;
      }
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ekitabay-ma-voix.wav');
    await file.writeAsBytes(data.buffer.asUint8List());
    return file;
  }

  Future<void> cancel() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}
    _recorder = null;
  }
}
