import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/mushaf_assets_provider.dart';
import '../../../../core/theme/palette.dart';

/// Écran du premier lancement : téléchargement des pages du Mushaf.
class MushafDownloadPage extends StatelessWidget {
  const MushafDownloadPage({super.key});

  static String _mb(int bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final p = context.watch<MushafAssetsProvider>();
    final theme = Theme.of(context);
    final green = theme.colorScheme.primary;

    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF8),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.menu_book_rounded, size: 72, color: green),
                const SizedBox(height: 20),
                Text(
                  'Pages du Mushaf',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                      fontFamily: 'Montserrat', fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  '${p.riwayaName} : 604 pages, '
                  '${_mb(p.totalBytes)} Mo à télécharger une seule fois. '
                  'Ensuite, la lecture fonctionne hors ligne.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'Montserrat', fontSize: 15),
                ),
                const SizedBox(height: 6),
                Text(
                  'Une connexion Wi-Fi est conseillée.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Montserrat', fontSize: 13, color: P.muted),
                ),
                const SizedBox(height: 32),
                _Body(provider: p, mb: _mb),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.provider, required this.mb});
  final MushafAssetsProvider provider;
  final String Function(int) mb;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontFamily: 'Montserrat', fontSize: 14);
    switch (provider.status) {
      case MushafAssetsStatus.checking:
        return const CircularProgressIndicator();

      case MushafAssetsStatus.downloading:
        return Column(children: [
          LinearProgressIndicator(value: provider.progress, minHeight: 8),
          const SizedBox(height: 10),
          Text(
            '${mb(provider.receivedBytes)} / ${mb(provider.totalBytes)} Mo  '
            '(${(provider.progress * 100).toStringAsFixed(0)} %)',
            style: label,
          ),
        ]);

      case MushafAssetsStatus.verifying:
        return const Column(children: [
          LinearProgressIndicator(minHeight: 8),
          SizedBox(height: 10),
          Text('Vérification du fichier…', style: label),
        ]);

      case MushafAssetsStatus.extracting:
        return const Column(children: [
          LinearProgressIndicator(minHeight: 8),
          SizedBox(height: 10),
          Text('Installation des pages…', style: label),
        ]);

      case MushafAssetsStatus.error:
        return Column(children: [
          Text(provider.errorMessage ?? 'Erreur',
              textAlign: TextAlign.center,
              style: label.copyWith(color: Colors.red.shade700)),
          const SizedBox(height: 16),
          _button(provider, resume: provider.receivedBytes > 0),
        ]);

      case MushafAssetsStatus.notInstalled:
        return _button(provider, resume: provider.receivedBytes > 0);

      case MushafAssetsStatus.ready:
        return const Icon(Icons.check_circle, color: Colors.green, size: 40);
    }
  }

  Widget _button(MushafAssetsProvider p, {required bool resume}) {
    return FilledButton.icon(
      onPressed: p.download,
      icon: Icon(resume ? Icons.play_arrow : Icons.download),
      label: Text(
        resume
            ? 'Reprendre (${mb(p.receivedBytes)} / ${mb(p.totalBytes)} Mo)'
            : 'Télécharger',
        style: const TextStyle(fontFamily: 'Montserrat'),
      ),
      style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14)),
    );
  }
}
