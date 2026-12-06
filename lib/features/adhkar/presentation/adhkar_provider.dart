import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/adhkar_repository.dart';

/// Chapitres d'invocations et favoris.
class AdhkarProvider extends ChangeNotifier {
  AdhkarProvider({required this.repository});

  final AdhkarRepository repository;

  static const _favKey = 'adhkar_favorites_v1';

  /// Chapitres proposés en tête : la journée d'un musulman.
  static const daily = [1, 27, 2, 3, 7, 8, 9, 11, 69, 70, 96, 129];

  List<AdhkarCategory>? _categories;
  List<AdhkarCategory>? get categories => _categories;
  bool _loading = false;
  bool get isLoading => _loading;
  String? _error;
  String? get errorMessage => _error;

  final Set<int> _favorites = {};
  bool isFavorite(int id) => _favorites.contains(id);

  AdhkarCategory? byId(int id) {
    for (final c in _categories ?? const <AdhkarCategory>[]) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<AdhkarCategory> get favorites =>
      [for (final id in _favorites) if (byId(id) != null) byId(id)!];

  // Affichage sous le texte arabe (réglable depuis un chapitre).
  bool _showTranslit = true;
  bool _showFrench = true;
  bool get showTranslit => _showTranslit;
  bool get showFrench => _showFrench;

  Future<void> setDisplay({bool? translit, bool? french}) async {
    if (translit != null) _showTranslit = translit;
    if (french != null) _showFrench = french;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('adhkar_show_translit_v1', _showTranslit);
    await prefs.setBool('adhkar_show_french_v1', _showFrench);
  }

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _showTranslit = prefs.getBool('adhkar_show_translit_v1') ?? true;
    _showFrench = prefs.getBool('adhkar_show_french_v1') ?? true;
    _favorites.addAll((prefs.getStringList(_favKey) ?? const []).map(int.parse));
  }

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _categories = await repository.categories();
    } catch (e) {
      debugPrint('Adhkar : $e');
      _error = 'Téléchargement impossible. Vérifiez votre connexion Internet.';
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> toggleFavorite(int id) async {
    if (!_favorites.remove(id)) _favorites.add(id);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favKey, [for (final f in _favorites) '$f']);
  }
}
