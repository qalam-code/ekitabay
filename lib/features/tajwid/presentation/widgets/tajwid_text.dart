import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../data/tajwid_rules.dart';
import '../../../../core/theme/palette.dart';

/// Texte coranique coloré selon les règles de tajwid.
/// [only] : ne colorer que ces règles (les autres restent en noir).
/// Toucher un passage coloré affiche le nom de la règle.
class TajwidText extends StatefulWidget {
  const TajwidText({
    super.key,
    required this.segments,
    this.only,
    this.fontSize = 26,
    this.suffix,
  });

  final List<TajwidSegment> segments;
  final Set<String>? only;
  final double fontSize;

  /// Texte ajouté à la fin (ex. numéro du verset).
  final String? suffix;

  @override
  State<TajwidText> createState() => _TajwidTextState();
}

class _TajwidTextState extends State<TajwidText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  void _explain(TajwidRule rule) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 4),
        backgroundColor: rule.color.computeLuminance() > 0.5 ? Colors.black87 : rule.color,
        content: Text('${rule.name} · ${rule.arabic}\n${rule.description}',
            style: const TextStyle(fontFamily: 'Montserrat', color: Colors.white)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    final base = TextStyle(
        fontFamily: 'UthmanicHafs', fontSize: widget.fontSize, height: 1.9, color: P.arabic);
    final spans = <InlineSpan>[];
    for (final s in widget.segments) {
      final rule = s.rule == null ? null : tajwidRules[s.rule];
      final only = widget.only;
      if (rule == null || (only != null && !only.contains(rule.code))) {
        spans.add(TextSpan(text: s.text));
        continue;
      }
      final r = TapGestureRecognizer()..onTap = () => _explain(rule);
      _recognizers.add(r);
      spans.add(TextSpan(text: s.text, style: TextStyle(color: rule.color), recognizer: r));
    }
    if (widget.suffix != null) spans.add(TextSpan(text: ' ${widget.suffix}'));
    return Text.rich(
      TextSpan(style: base, children: spans),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
    );
  }
}

/// Légende des couleurs (pastilles).
class TajwidLegend extends StatelessWidget {
  const TajwidLegend({super.key, this.codes});
  final Iterable<String>? codes;

  @override
  Widget build(BuildContext context) {
    final rules = (codes ?? tajwidRules.keys).map((c) => tajwidRules[c]!).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final r in rules)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: r.color, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Text(r.name, style: const TextStyle(fontFamily: 'Montserrat', fontSize: 12)),
          ]),
      ],
    );
  }
}
