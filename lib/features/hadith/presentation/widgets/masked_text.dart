import 'package:flutter/material.dart';

/// Texte dont une partie des mots est masquée, pour s'entraîner à réciter.
/// [level] : 0 = tout visible, 1 ≈ un tiers masqué, 2 ≈ deux tiers, 3 = tout masqué.
/// Toucher un mot masqué le révèle.
class MaskedText extends StatefulWidget {
  const MaskedText({
    super.key,
    required this.text,
    required this.level,
    required this.style,
    this.textDirection = TextDirection.rtl,
    this.maskColor = const Color(0xFFE6E0D2),
  });

  final String text;
  final int level;
  final TextStyle style;
  final TextDirection textDirection;
  final Color maskColor;

  @override
  State<MaskedText> createState() => _MaskedTextState();
}

class _MaskedTextState extends State<MaskedText> {
  final _revealed = <int>{};

  @override
  void didUpdateWidget(covariant MaskedText old) {
    super.didUpdateWidget(old);
    if (old.level != widget.level || old.text != widget.text) _revealed.clear();
  }

  /// Répartition stable des mots masqués (toujours les mêmes à un niveau donné).
  bool _hidden(int i) => widget.level >= 3 || ((i * 37 + 11) % 3) < widget.level;

  @override
  Widget build(BuildContext context) {
    final words = widget.text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return Directionality(
      textDirection: widget.textDirection,
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (var i = 0; i < words.length; i++)
            if (_hidden(i) && !_revealed.contains(i))
              GestureDetector(
                onTap: () => setState(() => _revealed.add(i)),
                child: Container(
                  decoration: BoxDecoration(
                    color: widget.maskColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  // le mot invisible garde la place qu'il occuperait
                  child: Text(words[i], style: widget.style.copyWith(color: Colors.transparent)),
                ),
              )
            else
              Text(words[i], style: widget.style),
        ],
      ),
    );
  }
}
