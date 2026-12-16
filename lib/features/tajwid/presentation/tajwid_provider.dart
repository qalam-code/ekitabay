import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/tajwid_repository.dart';
import '../../../core/review/review_store.dart';

/// Leçons de tajwid terminées.
class TajwidProvider extends ChangeNotifier {
  TajwidProvider({required this.repository});

  final TajwidRepository repository;
  static const _key = 'tajwid_done_v1';

  final Set<String> _done = {};
  bool isDone(String id) => _done.contains(id);
  int get doneCount => _done.length;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _done.addAll(prefs.getStringList(_key) ?? const []);
  }

  Future<void> toggle(String id) async {
    final done = !_done.remove(id);
    if (done) _done.add(id);
    notifyListeners();
    // Leçon apprise : entre dans les révisions ; décochée : en sort.
    if (done) {
      await ReviewStore.instance.result('tajwid', id, good: true);
    } else {
      await ReviewStore.instance.remove('tajwid', id);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _done.toList());
  }
}
