import 'package:flutter/material.dart';

/// Petite note en haut d'une leçon : comment la leçon est validée.
class LessonValidationNote extends StatelessWidget {
  const LessonValidationNote({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: TextStyle(fontFamily: 'Montserrat', fontSize: 12.5, height: 1.35, color: color)),
        ),
      ]),
    );
  }
}
