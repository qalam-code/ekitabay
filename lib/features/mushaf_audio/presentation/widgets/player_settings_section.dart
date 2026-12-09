import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/mushaf_audio_provider.dart';
import '../../../../core/theme/palette.dart';

/// Réglages du lecteur (dans la fenêtre « Lecteur ») : répétition de chaque verset, pause et vitesse.
class PlayerSettingsSection extends StatelessWidget {
  const PlayerSettingsSection({super.key});

  static const _latin = TextStyle(fontFamily: 'Montserrat');

  Widget _choices<T>({
    required String title,
    String? help,
    required List<T> values,
    required T selected,
    required String Function(T) label,
    required ValueChanged<T> onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _latin.copyWith(fontWeight: FontWeight.w600)),
          if (help != null)
            Text(help, style: _latin.copyWith(fontSize: 12, color: P.muted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final v in values)
                ChoiceChip(
                  label: Text(label(v), style: _latin),
                  selected: v == selected,
                  onSelected: (_) => onSelected(v),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<MushafAudioProvider>();
    final s = audio.settings;
    String times(int n) => n == 0 ? '∞' : (n == 1 ? 'Non' : '$n×');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choices<int>(
          title: 'Répéter chaque verset',
          help: 'Chaque verset est lu plusieurs fois avant de passer au suivant.',
          values: const [1, 2, 3, 5, 10, 0],
          selected: s.verseRepeat,
          label: times,
          onSelected: (v) => audio.updateSettings(s.copyWith(verseRepeat: v)),
        ),
        _choices<int>(
          title: 'Pause avant chaque répétition',
          values: const [0, 1, 2, 3, 5],
          selected: s.pauseSeconds,
          label: (n) => n == 0 ? 'Aucune' : '$n s',
          onSelected: (v) => audio.updateSettings(s.copyWith(pauseSeconds: v)),
        ),
        _choices<double>(
          title: 'Vitesse de récitation',
          values: const [0.75, 1.0, 1.25, 1.5],
          selected: s.speed,
          label: (v) => '${v.toString().replaceAll('.', ',')}×'.replaceAll(',0×', '×'),
          onSelected: (v) => audio.updateSettings(s.copyWith(speed: v)),
        ),
      ],
    );
  }
}
