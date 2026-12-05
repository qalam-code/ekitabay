import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Écrans ouverts, du module à la page la plus profonde, gardés sur
/// l'appareil. Si le téléphone ferme l'application (verrouillage de l'écran,
/// économie de batterie), elle rouvre ces écrans au lancement suivant au lieu
/// de repartir de l'accueil.
class ResumeService with WidgetsBindingObserver {
  ResumeService._();
  static final instance = ResumeService._();

  static const _stackKey = 'resume_stack_v1';
  static const _timeKey = 'resume_time_v1';

  /// Au-delà, on repart de l'accueil : l'utilisateur a probablement fini.
  static const maxAge = Duration(hours: 3);

  final List<Map<String, dynamic>> _stack = [];
  var _next = 0;
  bool _observing = false;

  /// Écran [kind] ouvert avec [args] ; renvoie son identifiant.
  int push(String kind, Map<String, dynamic> args) {
    if (!_observing) {
      _observing = true;
      WidgetsBinding.instance.addObserver(this);
    }
    final id = ++_next;
    _stack.add({'id': id, 'kind': kind, 'args': args});
    _save();
    return id;
  }

  /// Met à jour les arguments d'un écran (page tournée, verset suivant…).
  void update(int id, Map<String, dynamic> args) {
    for (final e in _stack) {
      if (e['id'] == id) e['args'] = args;
    }
    _save();
  }

  /// Écran refermé normalement.
  void pop(int id) {
    _stack.removeWhere((e) => e['id'] == id);
    _save();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Passage en arrière-plan : c'est là que le téléphone peut fermer l'appli.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_stackKey, json.encode([
        for (final e in _stack) {'kind': e['kind'], 'args': e['args']},
      ]));
      await prefs.setInt(_timeKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// Écrans à rouvrir au lancement (vide si rien à reprendre), puis oubliés :
  /// les écrans rouverts s'enregistrent de nouveau eux-mêmes.
  Future<List<(String, Map<String, dynamic>)>> takePending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_stackKey);
      final time = prefs.getInt(_timeKey) ?? 0;
      await prefs.remove(_stackKey);
      if (raw == null) return const [];
      final age = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(time));
      if (age > maxAge) return const [];
      return [
        for (final e in json.decode(raw) as List)
          ('${e['kind']}', Map<String, dynamic>.from(e['args'] as Map? ?? const {})),
      ];
    } catch (_) {
      return const [];
    }
  }
}

/// Enregistre l'écran [kind] tant qu'il est ouvert.
class ResumeMarker extends StatefulWidget {
  const ResumeMarker({super.key, required this.kind, required this.args, required this.child});

  final String kind;
  final Map<String, dynamic> args;
  final Widget child;

  @override
  State<ResumeMarker> createState() => _ResumeMarkerState();
}

class _ResumeMarkerState extends State<ResumeMarker> {
  late final int _id = ResumeService.instance.push(widget.kind, widget.args);

  @override
  void initState() {
    super.initState();
    _id; // enregistré dès l'ouverture
  }

  @override
  void didUpdateWidget(ResumeMarker old) {
    super.didUpdateWidget(old);
    if (jsonEncode(old.args) != jsonEncode(widget.args)) ResumeService.instance.update(_id, widget.args);
  }

  @override
  void dispose() {
    ResumeService.instance.pop(_id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
