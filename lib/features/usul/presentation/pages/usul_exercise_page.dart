import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/usul_progress.dart';
import '../../data/usul_repository.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

const _usul = Color(0xFF3A4A6B);
const _latin = TextStyle(fontFamily: 'Roboto');

enum _Kind { blank, ending, chapter }

class _Q {
  const _Q(this.kind, this.prompt, this.options, this.answer, this.full);
  final _Kind kind;
  final String prompt;
  final List<String> options;
  final int answer;

  /// La phrase complète du texte, montrée après la réponse.
  final String full;

  String get title => switch (kind) {
        _Kind.blank => 'Complétez la phrase du texte',
        _Kind.ending => 'Comment se poursuit ce passage ?',
        _Kind.chapter => 'De quel chapitre vient ce passage ?',
      };
}

/// Exercice d'un chapitre d'un texte de Usul, créé à partir du texte lui-même
/// (aucune question rédigée à la main) : phrase à compléter, suite d'un
/// passage, chapitre d'origine. Le chapitre est validé à partir de 75 %.
class UsulExercisePage extends StatefulWidget {
  const UsulExercisePage({
    super.key,
    required this.text,
    required this.lang,
    required this.sections,
    required this.section,
  });

  final UsulText text;
  final UsulLang lang;
  final List<UsulSection> sections;
  final int section;

  @override
  State<UsulExercisePage> createState() => _UsulExercisePageState();
}

class _UsulExercisePageState extends State<UsulExercisePage> {
  final _rand = math.Random();
  late List<_Q> _questions = _build();
  int _index = 0;
  int _score = 0;
  int? _picked;
  bool _checked = false;

  bool get _ar => widget.lang == UsulLang.ar;

  static const _stopFr = {
    'alors', 'ainsi', 'après', 'autre', 'autres', 'avant', 'avec', 'avoir', 'cela', 'celle', 'celles', 'celui', 'certes', 'ceux', 'chaque', 'comme', 'comment', 'dans', 'depuis', 'donc', 'elle', 'elles', 'encore', 'entre', 'étaient', 'était', 'étant', 'leur', 'leurs', 'lorsque', 'mais', 'même', 'nous', 'notre', 'parce', 'parmi', 'pendant', 'peut', 'plus', 'pour', 'quand', 'quel', 'quelle', 'quelque', 'sans', 'selon', 'sera', 'seront', 'sont', 'sous', 'tous', 'tout', 'toute', 'toutes', 'très', 'votre', 'vous', 'dont', 'aussi', 'celui-ci', 'c’est', 'qu’il', 'qu’elle', 'puis', 'faire', 'doit', 'dire', 'dit', 'ceci', 'avait', 'auront', 'aura', 'cette',
  };
  static const _stopAr = {
    'الذي', 'التي', 'الذين', 'ذلك', 'هذا', 'هذه', 'تعالى', 'قوله', 'وقوله', 'والدليل', 'كما', 'الله',
  };

  String _plain(String w) {
    var s = w.replaceAll(RegExp(r'[«»"“”()\[\]{}.,;:!?؟،…\-–—]'), '');
    if (_ar) return s.replaceAll(RegExp(r'[ً-ْٰـ]'), '');
    final apo = s.lastIndexOf(RegExp('[\'’]'));
    if (apo >= 0 && apo < s.length - 1) s = s.substring(apo + 1);
    return s;
  }

  bool _content(String w) {
    final p = _plain(w);
    if (_ar) return p.length >= 4 && !_stopAr.contains(p);
    return p.length >= 5 &&
        RegExp(r'^[A-Za-zÀ-ÿŒœÆæĀ-ž]+$').hasMatch(p) &&
        !_stopFr.contains(p.toLowerCase());
  }

  List<String> _sentences(UsulSection s) {
    final out = <String>[];
    for (final p in s.paragraphs) {
      if (UsulSection.isSubheading(p)) continue;
      for (final raw in UsulSection.text(p).split(RegExp(r'(?<=[.!?؟;])\s+'))) {
        final t = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
        final n = t.split(' ').length;
        if (n >= 7 && n <= 45) out.add(t);
      }
    }
    return out;
  }

  List<_Q> _build() {
    final all = widget.sections;
    final here = _sentences(all[widget.section]);
    if (here.isEmpty) return const [];
    // Mots et phrases de tout le texte, pour les mauvaises réponses.
    final allSentences = [for (final s in all) ..._sentences(s)];
    final pool = <String>{
      for (final s in allSentences)
        for (final w in s.split(' '))
          if (_content(w)) _plain(w),
    }.toList();

    List<String> options(String correct, List<String> candidates) {
      final others = candidates.where((c) => c != correct).toSet().toList()..shuffle(_rand);
      return [correct, ...others.take(3)]..shuffle(_rand);
    }

    final out = <_Q>[];
    final order = [...here]..shuffle(_rand);

    // Phrases à compléter
    for (final s in order.take(4)) {
      final words = s.split(' ');
      final idx = [for (var i = 1; i < words.length; i++) if (_content(words[i])) i];
      if (idx.isEmpty) continue;
      idx.sort((a, b) => _plain(words[b]).length.compareTo(_plain(words[a]).length));
      final i = idx[_rand.nextInt(math.min(3, idx.length))];
      final answer = _plain(words[i]);
      final near = pool.where((w) => (w.length - answer.length).abs() <= 3).toList();
      final opts = options(answer, near.length >= 3 ? near : pool);
      if (opts.length < 3) continue;
      final blanked = [...words]..[i] = _ar ? '______' : words[i].replaceFirst(answer, '______');
      out.add(_Q(_Kind.blank, blanked.join(' '), opts, opts.indexOf(answer), s));
    }

    // Suite d'un passage
    String tail(String s) {
      final w = s.split(' ');
      return '… ${w.skip(w.length ~/ 2).join(' ')}';
    }

    for (final s in order.reversed.take(2)) {
      final w = s.split(' ');
      if (w.length < 10) continue;
      final opts = options(tail(s), [for (final x in allSentences) if (x != s && x.split(' ').length >= 10) tail(x)]);
      if (opts.length < 3) continue;
      out.add(_Q(_Kind.ending, '${w.take(w.length ~/ 2).join(' ')} …', opts, opts.indexOf(tail(s)), s));
    }

    // Chapitre d'origine (textes à plusieurs chapitres titrés)
    final titled = [for (var i = 0; i < all.length; i++) if (all[i].title.trim().isNotEmpty) i];
    if (titled.length >= 4 && titled.contains(widget.section)) {
      final s = order.first;
      final correct = all[widget.section].title.trim();
      final opts = options(correct, [for (final i in titled) all[i].title.trim()]);
      out.add(_Q(_Kind.chapter, s, opts, opts.indexOf(correct), s));
    }
    return out..shuffle(_rand);
  }

  void _check() {
    final ok = _picked == _questions[_index].answer;
    setState(() {
      _checked = true;
      if (ok) _score++;
    });
  }

  void _next() {
    setState(() {
      _index++;
      _picked = null;
      _checked = false;
    });
    if (_index >= _questions.length) {
      UsulProgress.instance.saveScore(
          widget.text.id, widget.lang, widget.section, (_score * 100 / _questions.length).round());
    }
  }

  void _restart() => setState(() {
        _questions = _build();
        _index = 0;
        _score = 0;
        _picked = null;
        _checked = false;
      });

  TextStyle get _textStyle => _ar
      ? TextStyle(fontSize: 20, height: 1.8, color: P.ink)
      : _latin.copyWith(fontSize: 15.5, height: 1.5, color: P.ink);

  Widget _txt(String s, {TextStyle? style}) => Text(s,
      textDirection: _ar ? TextDirection.rtl : TextDirection.ltr,
      textAlign: _ar ? TextAlign.right : TextAlign.left,
      style: style ?? _textStyle);

  @override
  Widget build(BuildContext context) {
    final chapter = widget.sections[widget.section].title.trim();
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Exercice', color: _usul),
      body: _questions.isEmpty
          ? ListView(padding: const EdgeInsets.all(24), children: [
              const PremiumEmpty(
                icon: Icons.menu_book_rounded,
                title: 'Chapitre très court',
                text: 'Il n\'y a pas assez de texte pour un exercice. Lisez-le attentivement, puis validez-le.',
              ),
              GoldButton(
                icon: Icons.task_alt_rounded,
                label: 'J\'ai lu et compris ce chapitre',
                arrow: false,
                onTap: () async {
                  await UsulProgress.instance.saveScore(widget.text.id, widget.lang, widget.section, 100);
                  if (context.mounted) Navigator.pop(context);
                },
              ),
            ])
          : _index >= _questions.length
              ? _result()
              : _question(_questions[_index], chapter),
    );
  }

  Widget _result() {
    final pct = (_score * 100 / _questions.length).round();
    final ok = pct >= UsulProgress.passScore;
    return ListView(padding: const EdgeInsets.fromLTRB(24, 40, 24, 24), children: [
      Center(child: StarMedal(label: '$pct%', color: _usul, size: 96, gold: ok)),
      const SizedBox(height: 18),
      Text(ok ? 'Chapitre validé' : 'Pas encore validé',
          textAlign: TextAlign.center,
          style: _latin.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: P.ink)),
      const SizedBox(height: 8),
      Text(
        ok
            ? '$_score bonnes réponses sur ${_questions.length}. Bārak Allāhu fīk !'
            : '$_score bonnes réponses sur ${_questions.length}. Il faut ${UsulProgress.passScore} % : '
                'relisez le chapitre, puis recommencez.',
        textAlign: TextAlign.center,
        style: _latin.copyWith(fontSize: 14.5, height: 1.45, color: P.muted),
      ),
      const SizedBox(height: 28),
      GoldButton(icon: Icons.replay_rounded, label: 'Recommencer', arrow: false, onTap: _restart),
      const SizedBox(height: 10),
      OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Terminer', style: _latin)),
    ]);
  }

  Widget _question(_Q q, String chapter) {
    Widget option(int i) {
      final picked = _picked == i;
      var border = picked ? P.gold : P.goldLine;
      Color? fill;
      if (_checked && (picked || i == q.answer)) {
        final right = i == q.answer;
        border = right ? const Color(0xFF2E8A5C) : const Color(0xFFC0392B);
        fill = border.withValues(alpha: 0.1);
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
            onTap: _checked ? null : () => setState(() => _picked = i),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: _txt(q.options[i],
                  style: q.kind == _Kind.chapter
                      ? (_ar
                          ? TextStyle(fontSize: 18, color: P.ink)
                          : _latin.copyWith(fontSize: 14.5, color: P.ink))
                      : _textStyle.copyWith(fontSize: _ar ? 19 : 15)),
            ),
          ),
        ),
      );
    }

    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
      ReadingProgress(index: _index, total: _questions.length, prefix: 'Score : $_score'),
      const SizedBox(height: 6),
      if (chapter.isNotEmpty)
        _txt(chapter, style: _latin.copyWith(fontSize: 12, color: P.muted)),
      const SizedBox(height: 12),
      SectionTitle(q.title.toUpperCase(), padding: const EdgeInsets.only(bottom: 12)),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: P.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: P.gold, width: 1),
        ),
        child: _txt(q.prompt),
      ),
      const SizedBox(height: 14),
      for (var i = 0; i < q.options.length; i++) option(i),
      if (_checked && q.kind != _Kind.chapter) ...[
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: const Color(0xFF2E8A5C).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Le texte dit :',
                style: _latin.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF2E8A5C))),
            const SizedBox(height: 4),
            _txt(q.full, style: _textStyle.copyWith(fontSize: _ar ? 18 : 14.5)),
          ]),
        ),
        const SizedBox(height: 12),
      ],
      const SizedBox(height: 4),
      if (!_checked)
        GoldButton(icon: Icons.check_rounded, label: 'Valider', arrow: false, onTap: _picked == null ? null : _check)
      else
        GoldButton(
          label: _index == _questions.length - 1 ? 'Voir le résultat' : 'Question suivante',
          onTap: _next,
        ),
    ]);
  }
}
