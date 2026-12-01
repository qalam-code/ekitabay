import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf_assets/data/mushaf_assets_config.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/juz.dart';
import '../../data/mushaf_repository.dart';
import '../providers/highlights_provider.dart';
import 'highlight_painter.dart';
import 'highlight_palette_sheet.dart';

/// Une page du Mushaf (version sobre) : une fine ligne avec la sourate et le
/// juzʾ, la page agrandie au maximum de l'espace disponible, puis le numéro
/// de page. Toucher la page affiche ou masque les commandes ([onEmptyTap]) ;
/// appui long sur un verset : sa fenêtre ; double-tap : écoute à partir de lui.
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

  /// Toucher simple (affiche ou masque les commandes du lecteur).
  final VoidCallback? onEmptyTap;

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  int? _selected;
  Timer? _focusTimer;
  Offset? _doubleTapPoint;

  static const _ink = Color(0xFF4A3B22);
  static const _arabic = TextStyle(fontFamily: 'UthmanicHafs', fontSize: 15, color: _ink, height: 1.2);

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

  /// Appui long : fenêtre du verset (le verset reste mis en évidence).
  Future<void> _onLongPress(Offset imagePoint) async {
    final repo = sl<MushafRepository>();
    final serial = repo.layout(widget.page).hitTest(imagePoint);
    if (serial == null) return;
    _focusTimer?.cancel();
    setState(() => _selected = serial);
    await openVerseSheet(context, repo.refOf(serial));
    if (mounted) setState(() => _selected = null);
  }

  /// Double-tap : récitation à partir du verset touché.
  void _onDoubleTap() {
    final point = _doubleTapPoint;
    if (point == null) return;
    final repo = sl<MushafRepository>();
    final serial = repo.layout(widget.page).hitTest(point);
    if (serial == null) return;
    playFromVerse(context, repo.refOf(serial));
  }

  @override
  Widget build(BuildContext context) {
    final repo = sl<MushafRepository>();
    final surah = repo.surahForPage(widget.page);

    return GestureDetector(
      // Toucher hors de la page (en-tête, marges) affiche aussi les commandes.
      behavior: HitTestBehavior.opaque,
      onTap: widget.onEmptyTap,
      child: ColoredBox(
        color: Colors.white,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              // En-tête discret : sourate à droite, juzʾ à gauche.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                child: Row(
                  children: [
                    Text(surah.name, style: _arabic),
                    const Spacer(),
                    Text('الجزء ${arabicDigits(juzOfPage(widget.page))}', style: _arabic),
                  ],
                ),
              ),
              Expanded(child: _page(context)),
              // Numéro de page.
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(arabicDigits(widget.page), style: _arabic),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final layout = sl<MushafRepository>().layout(widget.page);
    final highlights = context.watch<HighlightsProvider>().highlights;
    final playing = context.select<MushafAudioProvider, int?>((a) => a.currentSerial);
    const imgW = MushafAssetsConfig.imageWidth;
    const imgH = MushafAssetsConfig.imageHeight;

    return LayoutBuilder(builder: (context, constraints) {
      final scale = math.min(constraints.maxWidth / imgW, constraints.maxHeight / imgH);
      final w = imgW * scale;
      final h = imgH * scale;
      final dpr = MediaQuery.devicePixelRatioOf(context);

      return Center(
        child: SizedBox(
          width: w,
          height: h,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onEmptyTap,
            onDoubleTapDown: (d) => _doubleTapPoint = d.localPosition / scale,
            onDoubleTap: _onDoubleTap,
            onLongPressStart: (d) => _onLongPress(d.localPosition / scale),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File('${widget.pagesDir}/${MushafAssetsConfig.pageFileName(widget.page)}'),
                    fit: BoxFit.fill,
                    // Décodage à la taille affichée : économise la mémoire.
                    cacheWidth: (w * dpr).round(),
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
      );
    });
  }
}
