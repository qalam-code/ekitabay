import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/hilya_repository.dart';

/// Ḥilyat al-Awliyāʾ : chargement, favoris (récits) et parole du jour.
class SalafProvider extends ChangeNotifier {
  SalafProvider({required this.repository});

  final HilyaRepository repository;
  static const _favKey = 'salaf_favorites_v1';

  List<HilyaPerson>? _persons;
  List<HilyaPerson>? get persons => _persons;
  bool _loading = false;
  bool get isLoading => _loading;
  int _received = 0;
  int get receivedBytes => _received;
  String? _error;
  String? get errorMessage => _error;

  /// Favoris : « personne:récit ».
  final Set<String> _favorites = {};
  bool isFavorite(int person, int report) => _favorites.contains('$person:$report');

  List<(HilyaPerson, int)> get favorites {
    final list = _persons;
    if (list == null) return const [];
    final out = <(HilyaPerson, int)>[];
    for (final f in _favorites) {
      final parts = f.split(':');
      final p = int.tryParse(parts.first);
      final r = int.tryParse(parts.last);
      if (p != null && r != null && p < list.length && r < list[p].reports.length) {
        out.add((list[p], r));
      }
    }
    return out;
  }

  /// Parole du jour : un récit court, choisi selon la date (le même toute la journée).
  (HilyaPerson, int)? _day;
  int _dayKey = -1;

  (HilyaPerson, int)? get ofTheDay {
    final list = _persons;
    if (list == null || list.isEmpty) return null;
    final today = DateTime.now();
    final key = today.year * 1000 + today.month * 40 + today.day;
    if (key == _dayKey) return _day;
    _dayKey = key;
    _day = _pick(list);
    return _day;
  }

  (HilyaPerson, int)? _pick(List<HilyaPerson> list) {
    final short = <(HilyaPerson, int)>[
      for (final p in list)
        for (var i = 0; i < p.reports.length; i++)
          if (p.reports[i].length < 420) (p, i),
    ];
    if (short.isEmpty) return null;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day).difference(DateTime(2020)).inDays;
    return short[(day * 7919) % short.length];
  }

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _favorites.addAll(prefs.getStringList(_favKey) ?? const []);
  }

  Future<void> load() async {
    if (_loading || _persons != null) return;
    _loading = true;
    _error = null;
    _received = 0;
    notifyListeners();
    try {
      _persons = await repository.persons(onProgress: (b) {
        _received = b;
        notifyListeners();
      });
    } catch (e) {
      debugPrint('Hilya : $e');
      _error = 'Téléchargement impossible. Vérifiez votre connexion Internet.';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> toggleFavorite(int person, int report) async {
    final k = '$person:$report';
    if (!_favorites.remove(k)) _favorites.add(k);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favKey, _favorites.toList());
  }
}
