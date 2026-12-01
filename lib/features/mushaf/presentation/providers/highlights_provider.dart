import 'dart:collection';

import 'package:flutter/material.dart';

import '../../../../core/riwaya/riwaya_config.dart';
import '../../data/highlights_repository.dart';

/// Couleurs proposées pour surligner un verset.
const highlightPalette = <Color>[
  Color(0xFFFFE066), // jaune
  Color(0xFF8BD17C), // vert
  Color(0xFF7EC8F2), // bleu
  Color(0xFFF5A3C7), // rose
  Color(0xFFFFB570), // orange
];

class HighlightsProvider extends ChangeNotifier {
  HighlightsProvider({required this.repository});

  final HighlightsRepository repository;
  final Map<int, int> _highlights = {};
  String _riwayaId = 'hafs';

  /// Numéro de verset en série -> couleur (ARGB).
  Map<int, int> get highlights => UnmodifiableMapView(_highlights);

  Future<void> load(RiwayaConfig riwaya) async {
    _riwayaId = riwaya.id;
    _highlights
      ..clear()
      ..addAll(await repository.load(riwaya.id));
    notifyListeners();
  }

  Color? colorOf(int serial) {
    final v = _highlights[serial];
    return v == null ? null : Color(v);
  }

  Future<void> setColor(int serial, Color color) async {
    _highlights[serial] = color.toARGB32();
    notifyListeners();
    await repository.save(_riwayaId, _highlights);
  }

  Future<void> remove(int serial) async {
    if (_highlights.remove(serial) == null) return;
    notifyListeners();
    await repository.save(_riwayaId, _highlights);
  }
}
