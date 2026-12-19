import 'dart:io';
import 'dart:typed_data';

/// Assemble des fichiers MP3 (un par verset) en un seul fichier de sourate,
/// et mesure la durée exacte de chacun en comptant ses trames MPEG.
///
/// Les fichiers MP3 sont des suites de trames indépendantes : en retirant les
/// étiquettes (ID3v2 au début, ID3v1 à la fin) et la trame d'information
/// (Xing / Info), on peut les mettre bout à bout. La durée d'une trame est
/// fixe (1152 ou 576 échantillons), d'où un minutage exact à la trame près.
class VerseAssembler {
  /// Nombre de versets de chaque sourate (Hafs).
  static const ayahCounts = [
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135,
    112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85,
    54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13,
    14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42,
    29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11,
    11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
  ];

  /// Écrit [parts] bout à bout dans [output] ; renvoie la durée de chaque
  /// partie en millisecondes (même ordre).
  static List<int> assemble(List<String> parts, String output) {
    final sink = File(output).openSync(mode: FileMode.write);
    final durations = <int>[];
    try {
      for (final path in parts) {
        final bytes = File(path).readAsBytesSync();
        final r = _frames(bytes);
        for (final f in r.frames) {
          sink.writeFromSync(bytes, f.$1, f.$1 + f.$2);
        }
        durations.add(r.ms);
      }
    } finally {
      sink.closeSync();
    }
    return durations;
  }

  static const _br1 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0];
  static const _br2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0];
  static const _sr = {
    3: [44100, 48000, 32000], // MPEG 1
    2: [22050, 24000, 16000], // MPEG 2
    0: [11025, 12000, 8000], // MPEG 2.5
  };

  /// Trames audio (début, longueur) et durée totale (ms).
  static ({List<(int, int)> frames, int ms}) _frames(Uint8List b) {
    var start = 0;
    var end = b.length;
    // ID3v2 au début (éventuellement suivi d'un pied de page)
    if (end > 10 && b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) {
      final size = (b[6] & 0x7f) << 21 | (b[7] & 0x7f) << 14 | (b[8] & 0x7f) << 7 | (b[9] & 0x7f);
      start = 10 + size + ((b[5] & 0x10) != 0 ? 10 : 0);
    }
    // ID3v1 à la fin
    if (end - start > 128 && b[end - 128] == 0x54 && b[end - 127] == 0x41 && b[end - 126] == 0x47) {
      end -= 128;
    }
    final frames = <(int, int)>[];
    var samples = 0;
    var rate = 0;
    var i = start;
    var first = true;
    while (i + 4 <= end) {
      if (b[i] != 0xff || (b[i + 1] & 0xe0) != 0xe0) {
        i++;
        continue;
      }
      final version = (b[i + 1] >> 3) & 3; // 3 : MPEG1, 2 : MPEG2, 0 : MPEG2.5
      final layer = (b[i + 1] >> 1) & 3; // 1 : Layer III
      final brIndex = b[i + 2] >> 4;
      final srIndex = (b[i + 2] >> 2) & 3;
      final padding = (b[i + 2] >> 1) & 1;
      if (version == 1 || layer != 1 || brIndex == 0 || brIndex == 15 || srIndex == 3) {
        i++;
        continue;
      }
      final mpeg1 = version == 3;
      final sr = _sr[version]![srIndex];
      final kbps = (mpeg1 ? _br1 : _br2)[brIndex];
      final length = (mpeg1 ? 144 : 72) * kbps * 1000 ~/ sr + padding;
      if (length < 24 || i + length > end) break;
      // Trame d'information (Xing / Info / VBRI) : pas de son, on la retire.
      if (first && _isInfo(b, i, i + length)) {
        first = false;
        i += length;
        continue;
      }
      first = false;
      frames.add((i, length));
      samples += mpeg1 ? 1152 : 576;
      rate = sr;
      i += length;
    }
    return (frames: frames, ms: rate == 0 ? 0 : samples * 1000 ~/ rate);
  }

  static bool _isInfo(Uint8List b, int from, int to) {
    for (var k = from + 4; k + 4 <= to && k < from + 64; k++) {
      final c = String.fromCharCodes(b.sublist(k, k + 4));
      if (c == 'Xing' || c == 'Info' || c == 'VBRI') return true;
    }
    return false;
  }
}
