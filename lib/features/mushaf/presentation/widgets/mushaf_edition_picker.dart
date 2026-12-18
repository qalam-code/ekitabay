import 'package:flutter/material.dart';

import '../../../../core/theme/palette.dart';
import '../../../../injection_container.dart';
import '../../data/mushaf_edition.dart';
import '../../data/mushaf_text_repository.dart';

const _latin = TextStyle(fontFamily: 'Roboto');

/// Choix de l'édition du Mushaf : Médine 1441 (V2) ou Médine 1405 (V1).
/// La V1 se télécharge à la demande (pack séparé) ; on ne bascule dessus
/// qu'une fois le téléchargement réussi.
class MushafEditionPicker extends StatefulWidget {
  const MushafEditionPicker({super.key});

  @override
  State<MushafEditionPicker> createState() => _MushafEditionPickerState();
}

class _MushafEditionPickerState extends State<MushafEditionPicker> {
  final _edition = sl<MushafEdition>();
  final _text = sl<MushafTextRepository>();
  late Future<bool> _v1Installed = _text.isInstalled(MushafTextRepository.editionV1);
  String? _error;

  Future<void> _chooseV2() async {
    setState(() => _error = null);
    await _edition.apply(MushafTextRepository.editionV2);
  }

  Future<void> _chooseV1(bool installed) async {
    setState(() => _error = null);
    if (!installed) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Mushaf de Médine 1405', style: _latin),
          content: const Text(
            'Cette édition se télécharge une fois (environ 130 Mo, en Wi-Fi de préférence), '
            'puis fonctionne hors ligne. Vos marque-pages, surlignages et lectures sont gardés.',
            style: _latin,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler', style: _latin)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Télécharger', style: _latin)),
          ],
        ),
      );
      if (ok != true) return;
      final error = await _text.downloadEdition(MushafTextRepository.editionV1);
      if (!mounted) return;
      if (error != null) {
        setState(() => _error = error);
        return;
      }
      setState(() => _v1Installed = _text.isInstalled(MushafTextRepository.editionV1));
    }
    final error = await _edition.apply(MushafTextRepository.editionV1);
    if (mounted && error != null) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_edition, _text]),
      builder: (context, _) => FutureBuilder<bool>(
        future: _v1Installed,
        builder: (context, snap) {
          final installed = snap.data ?? false;
          final downloading = _text.otherDownloading;
          String mo(int b) => (b / (1024 * 1024)).toStringAsFixed(0);
          final v1Status = downloading
              ? (_text.otherTotal > 0
                  ? 'Téléchargement… ${mo(_text.otherReceived)} / ${mo(_text.otherTotal)} Mo'
                  : 'Téléchargement… ${mo(_text.otherReceived)} Mo')
              : installed
                  ? 'Trait épais, lettres un peu plus grandes · téléchargé'
                  : 'Trait épais, lettres un peu plus grandes · à télécharger (environ 130 Mo)';
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _option(
              selected: !_edition.isV1,
              title: 'Médine 1441',
              subtitle: 'Trait fin, l\'édition actuelle · recommandée',
              onTap: downloading ? null : _chooseV2,
            ),
            const SizedBox(height: 8),
            _option(
              selected: _edition.isV1,
              title: 'Médine 1405',
              subtitle: v1Status,
              progress: downloading
                  ? (_text.otherTotal > 0 ? _text.otherReceived / _text.otherTotal : null)
                  : null,
              showProgress: downloading,
              onTap: downloading || !snap.hasData ? null : () => _chooseV1(installed),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(_error!, style: _latin.copyWith(fontSize: 12.5, color: Colors.red.shade700)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                'Les deux suivent la même mise en page de 604 pages ; quelques versets passent d\'une page à '
                'la voisine entre les deux impressions.',
                style: _latin.copyWith(fontSize: 12, height: 1.4, color: P.muted),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _option({
    required bool selected,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    double? progress,
    bool showProgress = false,
  }) =>
      Material(
        color: P.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? P.gold : P.goldLine, width: selected ? 1.6 : 0.8),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: Row(children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: P.gold),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: P.ink)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: _latin.copyWith(fontSize: 12.5, height: 1.35, color: P.muted)),
                  if (showProgress) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(value: progress, minHeight: 4, color: P.gold),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      );
}
