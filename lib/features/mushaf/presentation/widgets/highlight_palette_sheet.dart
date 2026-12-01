import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/mushaf_models.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../providers/highlights_provider.dart';

/// Feuille du bas : choisir la couleur de surlignage d'un verset, ou l'effacer.
Future<void> showHighlightPalette(BuildContext context, AyahRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => _PaletteSheet(ref: ref),
  );
}

class _PaletteSheet extends StatelessWidget {
  const _PaletteSheet({required this.ref});
  final AyahRef ref;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HighlightsProvider>();
    final current = provider.colorOf(ref.serial);
    const latin = TextStyle(fontFamily: 'Roboto');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ref.surah.name,
                style: const TextStyle(
                    fontFamily: 'UthmanicHafs',
                    fontSize: 24,
                    color: Color(0xFF006437))),
            Text('${ref.surah.englishName} · verset ${ref.ayah}',
                style: latin.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 20),
            Wrap(
              spacing: 16,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                for (final c in highlightPalette)
                  _ColorDot(
                    color: c,
                    selected: current?.toARGB32() == c.toARGB32(),
                    onTap: () {
                      provider.setColor(ref.serial, c);
                      Navigator.pop(context);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                context.read<MushafAudioProvider>().playFrom(ref.serial);
                Navigator.pop(context);
              },
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Écouter à partir de ce verset', style: latin),
            ),
            if (current != null)
              TextButton.icon(
                onPressed: () {
                  provider.remove(ref.serial);
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.format_color_reset),
                label: const Text('Effacer le surlignage', style: latin),
              ),
          ],
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.selected, required this.onTap});
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 28,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? const Color(0xFF006437) : Colors.black12,
            width: selected ? 3 : 1,
          ),
        ),
        child: selected
            ? const Icon(Icons.check, color: Color(0xFF006437))
            : null,
      ),
    );
  }
}
