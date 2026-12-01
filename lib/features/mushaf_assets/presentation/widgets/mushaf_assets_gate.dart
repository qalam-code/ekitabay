import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../pages/mushaf_download_page.dart';
import '../providers/mushaf_assets_provider.dart';

/// Affiche [child] lorsque les pages du Mushaf sont installées,
/// sinon l'écran de téléchargement.
class MushafAssetsGate extends StatefulWidget {
  const MushafAssetsGate({super.key, required this.child});
  final Widget child;

  @override
  State<MushafAssetsGate> createState() => _MushafAssetsGateState();
}

class _MushafAssetsGateState extends State<MushafAssetsGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<MushafAssetsProvider>().check());
  }

  @override
  Widget build(BuildContext context) {
    final status = context.select<MushafAssetsProvider, MushafAssetsStatus>(
        (p) => p.status);
    return status == MushafAssetsStatus.ready
        ? widget.child
        : const MushafDownloadPage();
  }
}
