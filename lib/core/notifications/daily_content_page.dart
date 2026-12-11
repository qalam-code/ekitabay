import 'package:flutter/material.dart';

import '../share/share_content.dart';
import '../share/share_sheet.dart';
import '../../core/theme/palette.dart';
import '../widgets/premium_widgets.dart';

Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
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
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.bar,
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Text(c.label, style: _latin),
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
                    color: P.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: P.goldLine, width: 0.8),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (c.arabic.isNotEmpty)
                      SelectableText(
                        c.arabic,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 24, height: 1.9, color: P.arabic),
                      ),
                    if (c.arabic.isNotEmpty && c.translation.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(child: Ornament()),
                      ),
                    if (c.translation.isNotEmpty)
                      SelectableText(
                        c.translation,
                        style: _latin.copyWith(fontSize: 16, height: 1.55, color: _ink),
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
              GoldButton(
                icon: Icons.share_rounded,
                label: 'Partager (texte, image ou vidéo)',
                arrow: false,
                height: 52,
                onTap: () => showShareSheet(context, c),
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
