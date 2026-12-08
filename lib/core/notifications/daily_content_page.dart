import 'package:flutter/material.dart';

import '../share/share_content.dart';
import '../share/share_sheet.dart';
import '../../core/theme/fonts.dart';

const _paper = Color(0xFFFBF8F1);
const _ink = Color(0xFF1E2A24);
const _muted = Color(0xFF5B6660);
const _line = Color(0xFFECE6D8);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Ouverte en touchant le verset ou le hadith du jour : le texte, un grand
/// bouton « Partager » (texte, image ou vidéo) et l'accès au Mushaf ou au
/// recueil.
class DailyContentPage extends StatelessWidget {
  const DailyContentPage({
    super.key,
    required this.content,
    required this.color,
    required this.openLabel,
    required this.onOpen,
  });

  final ShareContent content;
  final Color color;
  final String openLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = content;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        surfaceTintColor: Colors.transparent,
        title: Text(c.label, style: kTitleStyle),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _line),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (c.arabic.isNotEmpty)
                      SelectableText(
                        c.arabic,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        // Verset : police du Mushaf ; hadith et invocation : naskh.
                        style: TextStyle(
                            fontFamily: c.isVerse ? kFontQuran : kFontArabic,
                            fontSize: 24,
                            height: 1.9,
                            color: Colors.black),
                      ),
                    if (c.arabic.isNotEmpty && c.translation.isNotEmpty)
                      const Divider(height: 28, color: _line),
                    if (c.translation.isNotEmpty)
                      SelectableText(
                        c.translation,
                        style: kReadingStyle.copyWith(fontSize: 18, height: 1.45, color: _ink),
                      ),
                    const SizedBox(height: 12),
                    Text('— ${c.refLong}',
                        textAlign: TextAlign.right,
                        style: _latin.copyWith(fontSize: 13, color: _muted, fontStyle: FontStyle.italic)),
                  ]),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size.fromHeight(52)),
                onPressed: () => showShareSheet(context, c),
                icon: const Icon(Icons.share_rounded),
                label: const Text('Partager (texte, image ou vidéo)', style: _latin),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: color, minimumSize: const Size.fromHeight(48)),
                onPressed: onOpen,
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(openLabel, style: _latin),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
