import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../notifications/notification_router.dart';
import '../../features/home/home_page.dart';
import '../../features/mushaf/data/mushaf_text_repository.dart';
import '../../features/mushaf/presentation/pages/mushaf_text_download_page.dart';
import '../../features/mushaf_assets/presentation/widgets/mushaf_assets_gate.dart';
import 'riwaya_config.dart';
import 'riwaya_provider.dart';
import '../../core/theme/palette.dart';

/// Racine de l'application : choix de la riwaya, puis téléchargement des pages,
/// puis l'index des sourates.
class RiwayaGate extends StatelessWidget {
  const RiwayaGate({super.key});

  @override
  Widget build(BuildContext context) {
    final riwaya = context.watch<RiwayaProvider>().current;
    if (riwaya == null) return const RiwayaChoicePage();
    // Les notifications touchées s'ouvrent une fois l'accueil prêt.
    final home = NotificationRouter(child: HomePage(key: ValueKey('home_${riwaya.id}')));
    // Mushaf en texte (par défaut) : pas de téléchargement des images au
    // démarrage ; elles ne le sont que si l'utilisateur choisit « Images ».
    return ListenableBuilder(
      listenable: MushafDisplay.instance,
      builder: (context, _) => MushafDisplay.instance.text
          ? MushafTextGate(child: home)
          : MushafAssetsGate(key: ValueKey(riwaya.id), child: home),
    );
  }
}

/// Premier lancement : l'utilisateur choisit sa riwaya.
class RiwayaChoicePage extends StatelessWidget {
  const RiwayaChoicePage({super.key});

  @override
  Widget build(BuildContext context) {
    const latin = TextStyle(fontFamily: 'Roboto');
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF8),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.menu_book_rounded, size: 64, color: Color(0xFF006437)),
                const SizedBox(height: 16),
                Text('Choisissez votre lecture',
                    style: latin.copyWith(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Vous pourrez en changer à tout moment depuis l\'accueil.',
                    textAlign: TextAlign.center,
                    style: latin.copyWith(color: P.muted)),
                const SizedBox(height: 24),
                const RiwayaOptions(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Liste des riwayat disponibles (premier lancement et changement depuis l'accueil).
class RiwayaOptions extends StatelessWidget {
  const RiwayaOptions({super.key, this.onSelected});
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RiwayaProvider>();
    const latin = TextStyle(fontFamily: 'Roboto');
    const green = Color(0xFF006437);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final r in RiwayaConfig.all)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: provider.current?.id == r.id ? green : Colors.black12,
                width: provider.current?.id == r.id ? 2 : 1,
              ),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              title: Text(r.name, style: latin.copyWith(fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${r.description}\n'
                'Récitation : ${r.reciterName} · ${r.totalAyahs} versets\n'
                'Pages : ${(r.archiveSizeBytes / (1024 * 1024)).round()} Mo à télécharger une fois',
                style: latin.copyWith(fontSize: 12),
              ),
              isThreeLine: true,
              trailing: Text(r.arabicName,
                  style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 18, color: green)),
              onTap: () async {
                await context.read<RiwayaProvider>().select(r);
                onSelected?.call();
              },
            ),
          ),
      ],
    );
  }
}
