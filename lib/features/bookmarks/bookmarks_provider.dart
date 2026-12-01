import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Un marque-page : une page du Mushaf (ou un verset précis, [serial]) et la
/// date à laquelle il a été posé.
class Bookmark {
  const Bookmark(this.page, this.createdAt, {this.serial});
  final int page;
  final DateTime createdAt;

  /// Verset marqué depuis sa fenêtre (« Signet ») ; null pour une page.
  final int? serial;

  bool get isVerse => serial != null;

  Map<String, dynamic> toJson() => {
        'page': page,
        'createdAt': createdAt.toIso8601String(),
        if (serial != null) 'serial': serial,
      };

  factory Bookmark.fromJson(Map<String, dynamic> j) => Bookmark(
        j['page'] as int,
        DateTime.parse(j['createdAt'] as String),
        serial: j['serial'] as int?,
      );
}

/// Marque-pages et dernière page lue (mémorisés sur l'appareil).
class BookmarksProvider extends ChangeNotifier {
  static const _bookmarksKey = 'bookmarks_v1';
  static const _lastPageKey = 'last_page_v1';

  final List<Bookmark> _bookmarks = [];
  int? _lastPage;

  /// Marque-pages, du plus récent au plus ancien.
  List<Bookmark> get bookmarks => List.unmodifiable(_bookmarks);

  /// Dernière page ouverte dans le lecteur, ou null.
  int? get lastPage => _lastPage;

  /// Marque-page de page (posé depuis la barre du lecteur).
  bool isBookmarked(int page) => _bookmarks.any((b) => !b.isVerse && b.page == page);

  /// Signet posé sur ce verset.
  bool isVerseBookmarked(int serial) => _bookmarks.any((b) => b.serial == serial);

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _lastPage = prefs.getInt(_lastPageKey);
    final raw = prefs.getString(_bookmarksKey);
    if (raw != null) {
      try {
        _bookmarks
          ..clear()
          ..addAll([
            for (final b in json.decode(raw) as List) Bookmark.fromJson(b as Map<String, dynamic>)
          ]);
      } catch (_) {/* données illisibles : liste vide */}
    }
    notifyListeners();
  }

  /// Pose ou retire un marque-page sur [page]. Renvoie true s'il est posé.
  Future<bool> toggle(int page) async {
    final added = !isBookmarked(page);
    if (added) {
      _bookmarks.insert(0, Bookmark(page, DateTime.now()));
    } else {
      _bookmarks.removeWhere((b) => !b.isVerse && b.page == page);
    }
    notifyListeners();
    await _save();
    return added;
  }

  /// Pose ou retire un signet sur le verset [serial] (situé page [page]).
  /// Renvoie true s'il est posé.
  Future<bool> toggleVerse(int serial, int page) async {
    final added = !isVerseBookmarked(serial);
    if (added) {
      _bookmarks.insert(0, Bookmark(page, DateTime.now(), serial: serial));
    } else {
      _bookmarks.removeWhere((b) => b.serial == serial);
    }
    notifyListeners();
    await _save();
    return added;
  }

  Future<void> remove(Bookmark bookmark) async {
    _bookmarks.removeWhere((b) => b.page == bookmark.page && b.serial == bookmark.serial);
    notifyListeners();
    await _save();
  }

  /// Appelé par le lecteur à chaque changement de page.
  Future<void> setLastPage(int page) async {
    if (_lastPage == page) return;
    _lastPage = page;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPageKey, page);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bookmarksKey, json.encode([for (final b in _bookmarks) b.toJson()]));
  }
}
