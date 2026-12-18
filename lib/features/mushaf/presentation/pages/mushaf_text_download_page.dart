import 'package:flutter/material.dart';

import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';
import '../../../../injection_container.dart';
import '../../data/mushaf_text_repository.dart';

/// Affiche [child] quand les 604 pages du Mushaf en texte sont sur le
/// téléphone ; sinon, à la première ouverture, l'écran de téléchargement
/// (une seule fois, comme pour les images).
class MushafTextGate extends StatefulWidget {
  const MushafTextGate({super.key, required this.child});
  final Widget child;

  @override
  State<MushafTextGate> createState() => _MushafTextGateState();
}

class _MushafTextGateState extends State<MushafTextGate> {
  final _repo = sl<MushafTextRepository>();

  /// « Continuer sans télécharger » : pages téléchargées une à une.
  static bool _skipped = false;

  @override
  void initState() {
    super.initState();
    _repo.check();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _repo,
      builder: (context, _) {
        if (!_repo.checked) return Scaffold(backgroundColor: P.bg);
        if (_skipped) return widget.child;
        if (_repo.installed) {
          // Lignes des pages corrigées : une seule fois, quelques secondes.
          if (_repo.pagesOutdated) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _repo.upgradePages());
            return const _PreparePage(title: 'Mise à jour du Mushaf', upgrading: true);
          }
          if (_repo.measuresDone) return widget.child;
          // Une seule fois : mesure de toutes les pages, message en cours.
          WidgetsBinding.instance.addPostFrameCallback((_) => _repo.prepareMeasures());
          if (!_repo.measuring || _repo.measured == 0) return Scaffold(backgroundColor: P.bg);
          return const _PreparePage();
        }
        return _DownloadPage(onSkip: () => setState(() => _skipped = true));
      },
    );
  }
}

class _DownloadPage extends StatelessWidget {
  const _DownloadPage({required this.onSkip});
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final repo = sl<MushafTextRepository>();
    const latin = TextStyle(fontFamily: 'Roboto');
    String mo(int b) => (b / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');
    final progress = repo.total > 0 ? repo.received / repo.total : null;

    return Scaffold(
      backgroundColor: P.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset('assets/branding/ekitabay_logo_1024.png', width: 84, height: 84),
              ),
              const SizedBox(height: 18),
              Text('Le Mushaf sur votre téléphone',
                  textAlign: TextAlign.center,
                  style: latin.copyWith(fontSize: 21, fontWeight: FontWeight.w800, color: P.ink)),
              const SizedBox(height: 10),
              Text(
                'Les 604 pages du Mushaf de Médine, dessinées avec les polices du complexe du roi Fahd, '
                'se téléchargent une seule fois (environ 52 Mo). Elles s\'ouvrent ensuite instantanément, '
                'même sans connexion.',
                textAlign: TextAlign.center,
                style: latin.copyWith(fontSize: 14, height: 1.45, color: P.muted),
              ),
              const SizedBox(height: 24),
              if (repo.downloading) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(value: progress, minHeight: 6, color: P.gold, backgroundColor: P.line),
                ),
                const SizedBox(height: 8),
                Text(
                  repo.total > 0
                      ? '${mo(repo.received)} / ${mo(repo.total)} Mo'
                      : '${mo(repo.received)} Mo',
                  style: latin.copyWith(fontSize: 13, color: P.muted),
                ),
              ] else ...[
                GoldButton(
                  icon: Icons.download_rounded,
                  label: 'Télécharger le Mushaf',
                  arrow: false,
                  onTap: repo.downloadAll,
                ),
                if (repo.error != null) ...[
                  const SizedBox(height: 10),
                  Text(repo.error!,
                      textAlign: TextAlign.center,
                      style: latin.copyWith(fontSize: 13, color: Colors.red.shade700)),
                ],
                // Pages une à une : seulement l'ancienne édition (1441) ;
                // le Mushaf de 1405 se lit depuis son pack (52 Mo).
                if (!repo.isV1) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: onSkip,
                    child: Text('Continuer sans télécharger (pages une à une)',
                        style: latin.copyWith(fontSize: 13, color: P.muted)),
                  ),
                ],
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// « Préparation des pages » : mesure des 604 pages, une seule fois.
class _PreparePage extends StatelessWidget {
  const _PreparePage({this.title = 'Préparation des pages', this.upgrading = false});
  final String title;

  /// Mise à jour des lignes : pas de compteur de pages.
  final bool upgrading;

  @override
  Widget build(BuildContext context) {
    final repo = sl<MushafTextRepository>();
    const latin = TextStyle(fontFamily: 'Roboto');
    return Scaffold(
      backgroundColor: P.bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const StarMedal(label: '', color: Color(0xFF006437), size: 64),
              const SizedBox(height: 18),
              Text(title,
                  textAlign: TextAlign.center,
                  style: latin.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: P.ink)),
              const SizedBox(height: 8),
              Text(
                upgrading
                    ? 'Correction de la disposition de quelques pages, une seule fois.'
                    : 'Mise en page des 604 pages du Mushaf, une seule fois.\n'
                        'Elles s\'ouvriront ensuite sans aucun calcul.',
                textAlign: TextAlign.center,
                style: latin.copyWith(fontSize: 14, height: 1.45, color: P.muted),
              ),
              const SizedBox(height: 22),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                    value: upgrading ? null : repo.measured / 604,
                    minHeight: 6,
                    color: P.gold,
                    backgroundColor: P.line),
              ),
              if (!upgrading) ...[
                const SizedBox(height: 8),
                Text('Page ${repo.measured} / 604', style: latin.copyWith(fontSize: 13, color: P.muted)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
