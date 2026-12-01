import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf_assets/data/mushaf_assets_config.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/mushaf_repository.dart';
import '../providers/highlights_provider.dart';
import 'highlight_painter.dart';
import 'highlight_palette_sheet.dart';

/// Une page du Mushaf : image rognée au cadre, agrandie au maximum de
/// l'espace disponible, avec les surlignages par-dessus.
/// Toucher un verset ouvre la palette ; toucher ailleurs appelle [onEmptyTap].
class MushafPageView extends StatefulWidget {
  const MushafPageView({
    super.key,
    required this.page,
    required this.pagesDir,
    this.focusSerial,
    this.onEmptyTap,
  });

  final int page;
  final String pagesDir;

  /// Verset à mettre en évidence quelques secondes à l'ouverture.
  final int? focusSerial;

  /// Toucher hors d'un verset (affiche ou masque les commandes du lecteur).
  final VoidCallback? onEmptyTap;

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  int? _selected;
  Timer? _focusTimer;

  @override
  void initState() {
    super.initState();
    final focus = widget.focusSerial;
    if (focus != null &&
        sl<MushafRepository>().layout(widget.page).ayahs.any((a) => a.serial == focus)) {
      _selected = focus;
      _focusTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _selected = null);
      });
    }
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    super.dispose();
  }

  Future<void> _onTap(Offset imagePoint) async {
    final repo = sl<MushafRepository>();
    final serial = repo.layout(widget.page).hitTest(imagePoint);
    if (serial == null) {
      widget.onEmptyTap?.call();
      return;
    }
    _focusTimer?.cancel();
    setState(() => _selected = serial);
    await showHighlightPalette(context, repo.refOf(serial));
    if (mounted) setState(() => _selected = null);
  }

  @override
  Widget build(BuildContext context) {
    final layout = sl<MushafRepository>().layout(widget.page);
    final highlights = context.watch<HighlightsProvider>().highlights;
    final playing = context.select<MushafAudioProvider, int?>((a) => a.currentSerial);
    const imgW = MushafAssetsConfig.imageWidth;
    const imgH = MushafAssetsConfig.imageHeight;
    final crop = MushafAssetsConfig.cropFor(widget.page);

    return GestureDetector(
      // Toucher les bords de l'écran (hors page) affiche aussi les commandes.
      behavior: HitTestBehavior.opaque,
      onTap: widget.onEmptyTap,
      child: ColoredBox(
        color: Colors.white,
        child: LayoutBuilder(builder: (context, constraints) {
          // La partie utile (le cadre) remplit au mieux l'espace disponible.
          final scale = math.min(
              constraints.maxWidth / crop.width, constraints.maxHeight / crop.height);
          final dpr = MediaQuery.devicePixelRatioOf(context);

          return Center(
            child: SizedBox(
              width: crop.width * scale,
              height: crop.height * scale,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 0,
                  minHeight: 0,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: Transform.translate(
                    offset: Offset(-crop.left * scale, -crop.top * scale),
                    child: SizedBox(
                      width: imgW * scale,
                      height: imgH * scale,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => _onTap(d.localPosition / scale),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              File('${widget.pagesDir}/${MushafAssetsConfig.pageFileName(widget.page)}'),
                              fit: BoxFit.fill,
                              // Décodage à la taille affichée : économise la mémoire.
                              cacheWidth: (imgW * scale * dpr).round(),
                              filterQuality: FilterQuality.medium,
                              gaplessPlayback: true,
                              errorBuilder: (_, __, ___) =>
                                  const Center(child: Text('Page introuvable')),
                            ),
                            CustomPaint(
                              painter: HighlightPainter(
                                layout: layout,
                                highlights: highlights,
                                scale: scale,
                                selected: _selected,
                                playing: playing,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
