import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/mushaf_audio_provider.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

/// Réglages du lecteur (dans la fenêtre « Lecteur ») : répétition de chaque verset, pause et vitesse.
class PlayerSettingsSection extends StatelessWidget {
  const PlayerSettingsSection({super.key});

  static const _latin = TextStyle(fontFamily: 'Roboto');

  Widget _choices<T>({
    required String title,
    String? help,
    required List<T> values,
    required T selected,
    required String Function(T) label,
    required ValueChanged<T> onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _latin.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600, color: P.ink)),
          if (help != null)
            Text(help, style: _latin.copyWith(fontSize: 12, color: P.muted, height: 1.35)),
          const SizedBox(height: 8),
          GoldChoices<T>(values: values, selected: selected, label: label, onSelected: onSelected),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<MushafAudioProvider>();
    final s = audio.settings;
    String times(int n) => n == 0 ? '∞' : (n == 1 ? 'Non' : '$n×');

    Widget sep() => Divider(height: 1, color: P.line);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: P.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: P.goldLine, width: 0.8),
      ),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choices<double>(
          title: 'Vitesse de récitation',
          values: const [0.75, 1.0, 1.25, 1.5],
          selected: s.speed,
          label: (v) => '${v.toString().replaceAll('.', ',')}×'.replaceAll(',0×', '×'),
          onSelected: (v) => audio.updateSettings(s.copyWith(speed: v)),
        ),
        sep(),
        _choices<int>(
          title: 'Répéter chaque verset',
          help: 'Chaque verset est lu plusieurs fois avant de passer au suivant.',
          values: const [1, 2, 3, 5, 10, 0],
          selected: s.verseRepeat,
          label: times,
          onSelected: (v) => audio.updateSettings(s.copyWith(verseRepeat: v)),
        ),
        sep(),
        _choices<int>(
          title: 'Pause avant chaque répétition',
          values: const [0, 1, 2, 3, 5],
          selected: s.pauseSeconds,
          label: (n) => n == 0 ? 'Aucune' : '$n s',
          onSelected: (v) => audio.updateSettings(s.copyWith(pauseSeconds: v)),
        ),
      ],
      ),
    );
  }
}
