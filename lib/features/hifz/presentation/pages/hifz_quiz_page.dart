import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../mushaf/data/models/mushaf_models.dart';
import '../../data/review_schedule.dart';
import '../hifz_provider.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

const _violetBase = Color(0xFF4B3B8F);
Color get _violet => P.tone(_violetBase);
const _latin = TextStyle(fontFamily: 'Roboto');
TextStyle get _quran => TextStyle(fontFamily: 'UthmanicHafs', fontSize: 22, height: 1.85, color: P.arabic);

/// Meilleur score de quiz par sourate (sur 100), gardé sur le téléphone.
class HifzQuizScores {
  static const _key = 'hifz_quiz_best_v1';

  static Future<Map<int, int>> all() async {
    final prefs = await SharedPreferences.getInstance();
    final out = <int, int>{};
    for (final e in prefs.getStringList(_key) ?? const <String>[]) {
      final p = e.split(':');
      if (p.length == 2) out[int.tryParse(p[0]) ?? 0] = int.tryParse(p[1]) ?? 0;
    }
    return out;
  }

  static Future<void> save(int surah, int percent) async {
    final m = await all();
    if ((m[surah] ?? -1) >= percent) return;
    m[surah] = percent;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [for (final e in m.entries) '${e.key}:${e.value}']);
  }
}

enum _Kind { next, ending, order }

class _Question {
  _Question.choice(this.kind, this.prompt, this.options, this.answer) : order = const [];
  _Question.order(this.order, this.options)
      : kind = _Kind.order,
        prompt = '',
        answer = -1;

  final _Kind kind;
  final String prompt;

  /// Choix proposés (dans l'ordre affiché).
  final List<String> options;

  /// Indice de la bonne réponse (questions à choix).
  final int answer;

  /// Questions d'ordre : pour chaque choix affiché, sa place réelle (0, 1, 2…).
  final List<int> order;

  String get title => switch (kind) {
        _Kind.next => 'Quel verset vient ensuite ?',
        _Kind.ending => 'Comment se termine ce verset ?',
        _Kind.order => 'Touchez les versets dans l\'ordre',
      };
}

/// Quiz de mémorisation d'une sourate, créé à partir du texte du Coran :
/// verset suivant, fin d'un verset, versets à remettre dans l'ordre.
class HifzQuizPage extends StatefulWidget {
  const HifzQuizPage({super.key, required this.surah});
  final MushafSurah surah;

  @override
  State<HifzQuizPage> createState() => _HifzQuizPageState();
}

class _HifzQuizPageState extends State<HifzQuizPage> {
  static const _count = 10;
  final _rand = math.Random();
  late List<_Question> _questions;
  int _index = 0;
  int _score = 0;
  int? _picked;
  final List<int> _orderPicked = [];
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _questions = _build();
  }

  List<String> _words(String s) => s.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  String _start(String s, [int n = 7]) {
    final w = _words(s);
    return w.length <= n ? w.join(' ') : '${w.take(n).join(' ')} …';
  }

  List<_Question> _build() {
    final h = context.read<HifzProvider>();
    final s = widget.surah;
    final serials = [for (var i = 0; i < s.ayahCount; i++) s.firstSerial + i];
    String text(int serial) => h.arabicOf(serial);

    // Versets « leurres » : la sourate, complétée par ses voisines si elle est courte.
    final pool = <int>[...serials];
    for (var d = 1; pool.length < 12 && d < 60; d++) {
      for (final x in [serials.first - d, serials.last + d]) {
        if (x >= 1 && x <= 6236) pool.add(x);
      }
    }

    List<String> withDistractors(String correct, Iterable<String> candidates) {
      final others = candidates.where((c) => c != correct).toSet().toList()..shuffle(_rand);
      return [correct, ...others.take(3)]..shuffle(_rand);
    }

    final out = <_Question>[];
    final kinds = [_Kind.next, _Kind.ending, _Kind.order];
    var guard = 0;
    while (out.length < _count && guard++ < 200) {
      final kind = kinds[out.length % kinds.length];
      switch (kind) {
        case _Kind.next:
          if (serials.length < 2) continue;
          final i = _rand.nextInt(serials.length - 1);
          final correct = _start(text(serials[i + 1]));
          final opts = withDistractors(correct, [for (final x in pool) if (x != serials[i + 1]) _start(text(x))]);
          if (opts.length < 3) continue;
          out.add(_Question.choice(kind, text(serials[i]), opts, opts.indexOf(correct)));
        case _Kind.ending:
          final long = serials.where((x) => _words(text(x)).length >= 6).toList();
          if (long.isEmpty) continue;
          final v = long[_rand.nextInt(long.length)];
          final w = _words(text(v));
          final cut = w.length ~/ 2;
          String ending(int serial) {
            final ww = _words(text(serial));
            final tail = ww.skip(ww.length ~/ 2).take(7).toList();
            return '… ${tail.join(' ')}${ww.length - ww.length ~/ 2 > 7 ? ' …' : ''}';
          }

          final correct = ending(v);
          final opts = withDistractors(
              correct, [for (final x in pool) if (x != v && _words(text(x)).length >= 4) ending(x)]);
          if (opts.length < 3) continue;
          out.add(_Question.choice(kind, '${w.take(cut).join(' ')} …', opts, opts.indexOf(correct)));
        case _Kind.order:
          final n = math.min(4, serials.length);
          if (n < 3) continue;
          final start = _rand.nextInt(serials.length - n + 1);
          final places = List.generate(n, (k) => k)..shuffle(_rand);
          if (places.every((p) => p == places.indexOf(p))) places.shuffle(_rand);
          out.add(_Question.order(places, [for (final p in places) _start(text(serials[start + p]), 6)]));
      }
    }
    return out;
  }

  void _check() {
    final q = _questions[_index];
    final ok = q.kind == _Kind.order
        ? List.generate(_orderPicked.length, (k) => q.order[_orderPicked[k]] == k).every((x) => x)
        : _picked == q.answer;
    setState(() {
      _checked = true;
      if (ok) _score++;
    });
  }

  void _next() {
    setState(() {
      _index++;
      _picked = null;
      _orderPicked.clear();
      _checked = false;
    });
    if (_index >= _questions.length) {
      final pct = (_score * 100 / _questions.length).round();
      HifzQuizScores.save(widget.surah.number, pct);
      // Le quiz compte comme une révision : réussie à partir de 70 %.
      ReviewSchedule.instance.reviewed(widget.surah.number, good: pct >= 70);
    }
  }

  void _restart() => setState(() {
        _questions = _build();
        _index = 0;
        _score = 0;
        _picked = null;
        _orderPicked.clear();
        _checked = false;
      });

  @override
  Widget build(BuildContext context) {
    final s = widget.surah;
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Quiz · ${s.englishName}', color: _violetBase),
      body: _questions.isEmpty
          ? const PremiumEmpty(
              icon: Icons.quiz_outlined,
              title: 'Sourate trop courte',
              text: 'Le quiz demande au moins trois versets.',
            )
          : _index >= _questions.length
              ? _result()
              : _question(_questions[_index]),
    );
  }

  Widget _result() {
    final total = _questions.length;
    final pct = (_score * 100 / total).round();
    final msg = pct == 100
        ? 'Parfait, mā shā\' Allāh !'
        : pct >= 70
            ? 'Très bien : encore un peu de révision et ce sera parfait.'
            : 'Révisez la sourate, puis refaites le quiz.';
    return ListView(padding: const EdgeInsets.fromLTRB(24, 40, 24, 24), children: [
      Center(child: StarMedal(label: '$pct%', color: _violetBase, size: 96, gold: pct >= 70)),
      const SizedBox(height: 18),
      Text('$_score bonnes réponses sur $total',
          textAlign: TextAlign.center,
          style: _latin.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: P.ink)),
      const SizedBox(height: 8),
      Text(msg, textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 14.5, color: P.muted)),
      const SizedBox(height: 28),
      GoldButton(icon: Icons.replay_rounded, label: 'Nouveau quiz', arrow: false, onTap: _restart),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Terminer', style: _latin),
      ),
    ]);
  }

  Widget _question(_Question q) {
    Widget option(int i) {
      final picked = q.kind == _Kind.order ? _orderPicked.contains(i) : _picked == i;
      final rank = q.kind == _Kind.order ? _orderPicked.indexOf(i) : -1;
      Color border = picked ? P.gold : P.goldLine;
      Color? fill;
      if (_checked) {
        final right = q.kind == _Kind.order ? q.order[i] == rank : i == q.answer;
        if (q.kind == _Kind.order || picked || i == q.answer) {
          border = right ? const Color(0xFF2E8A5C) : const Color(0xFFC0392B);
          fill = (right ? const Color(0xFF2E8A5C) : const Color(0xFFC0392B)).withValues(alpha: 0.1);
        }
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: fill ?? P.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: border, width: picked || _checked ? 1.5 : 0.8),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _checked
                ? null
                : () => setState(() {
                      if (q.kind == _Kind.order) {
                        picked ? _orderPicked.remove(i) : _orderPicked.add(i);
                      } else {
                        _picked = i;
                      }
                    }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(children: [
                if (q.kind == _Kind.order)
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: picked ? _violet : Colors.transparent,
                      border: Border.all(color: P.gold),
                    ),
                    child: Text(picked ? '${rank + 1}' : '',
                        style: _latin.copyWith(fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(q.options[i],
                      textDirection: TextDirection.rtl, textAlign: TextAlign.right, style: _quran),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    final ready = q.kind == _Kind.order ? _orderPicked.length == q.options.length : _picked != null;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
      ReadingProgress(index: _index, total: _questions.length, prefix: 'Score : $_score'),
      const SizedBox(height: 16),
      SectionTitle(q.title.toUpperCase(), padding: const EdgeInsets.only(bottom: 12)),
      if (q.prompt.isNotEmpty) ...[
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: P.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: P.gold, width: 1),
          ),
          child: Text(q.prompt, textDirection: TextDirection.rtl, textAlign: TextAlign.right, style: _quran),
        ),
        const SizedBox(height: 14),
        const Center(child: Ornament()),
        const SizedBox(height: 14),
      ],
      for (var i = 0; i < q.options.length; i++) option(i),
      const SizedBox(height: 8),
      if (!_checked)
        GoldButton(
          icon: Icons.check_rounded,
          label: 'Valider',
          arrow: false,
          onTap: ready ? _check : null,
        )
      else
        GoldButton(
          label: _index == _questions.length - 1 ? 'Voir le résultat' : 'Question suivante',
          onTap: _next,
        ),
    ]);
  }
}
