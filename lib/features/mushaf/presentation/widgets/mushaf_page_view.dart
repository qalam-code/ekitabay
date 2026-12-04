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
    this.onZoomChanged,
  });

  final int page;
  final String pagesDir;

  /// Verset à mettre en évidence quelques secondes à l'ouverture.
  final int? focusSerial;

  /// Toucher simple (affiche ou masque les commandes du lecteur).
  final VoidCallback? onEmptyTap;

  /// Page agrandie (zoom à deux doigts) ou revenue à sa taille : le lecteur
  /// bloque le changement de page pendant le zoom.
  final ValueChanged<bool>? onZoomChanged;

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  int? _selected;
  Timer? _focusTimer;
  Offset? _doubleTapPoint;

  // --- zoom à deux doigts (géré à la main, sans gêner le glissement des pages) ---
  final Map<int, Offset> _pointers = {};
  double _zoom = 1;
  Offset _offset = Offset.zero; // translation du contenu (repère de la vue)
  double _pinchStartZoom = 1;
  double _pinchStartDistance = 1;
  Offset _pinchContentPoint = Offset.zero;
  Size _viewSize = Size.zero;

  /// Zone utile des images (texte), sans les marges blanches : la page est
  /// agrandie à cette zone. Coordonnées dans l'image 960 × 1500.
  static const _crop = Rect.fromLTRB(28, 22, 932, 1478);

  /// Al-Fātiḥa et le début d'al-Baqara (pages 1 et 2) : le texte est
  /// resserré au centre (x ≈ 129 à 831) ; on rogne les côtés pour l'agrandir.
  static const _cropOpening = Rect.fromLTRB(84, 22, 876, 1478);

  Rect get _pageCrop => widget.page <= 2 ? _cropOpening : _crop;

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
    if (_zoom > 1) widget.onZoomChanged?.call(false);
    super.dispose();
  }

  Offset _clampOffset(Offset o, double zoom) {
    final minX = _viewSize.width - _viewSize.width * zoom;
    final minY = _viewSize.height - _viewSize.height * zoom;
    return Offset(o.dx.clamp(minX, 0.0), o.dy.clamp(minY, 0.0));
  }

  void _setZoom(double zoom, Offset offset) {
    final wasZoomed = _zoom > 1;
    setState(() {
      _zoom = zoom;
      _offset = _clampOffset(offset, zoom);
    });
    final zoomed = _zoom > 1;
    if (zoomed != wasZoomed) widget.onZoomChanged?.call(zoomed);
  }

  void _pointerDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 2) _startPinch();
  }

  void _startPinch() {
    final pts = _pointers.values.toList();
    _pinchStartDistance = math.max(1, (pts[0] - pts[1]).distance);
    _pinchStartZoom = _zoom;
    final focal = (pts[0] + pts[1]) / 2;
    _pinchContentPoint = (focal - _offset) / _zoom;
    if (_zoom == 1) widget.onZoomChanged?.call(true); // bloque le glissement dès le pincement
  }

  void _pointerMove(PointerMoveEvent e) {
    final previous = _pointers[e.pointer];
    if (previous == null) return;
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length >= 2) {
      final pts = _pointers.values.take(2).toList();
      final d = (pts[0] - pts[1]).distance;
      final zoom = (_pinchStartZoom * d / _pinchStartDistance).clamp(1.0, 3.0);
      final focal = (pts[0] + pts[1]) / 2;
      _setZoom(zoom, focal - _pinchContentPoint * zoom);
    } else if (_zoom > 1) {
      _setZoom(_zoom, _offset + (e.localPosition - previous));
    }
  }

  void _pointerUp(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length == 2) _startPinch();
    if (_pointers.isEmpty && _zoom < 1.05) {
      _setZoom(1, Offset.zero);
      widget.onZoomChanged?.call(false);
    }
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

    final crop = _pageCrop;
    return LayoutBuilder(builder: (context, constraints) {
      // En paysage, la page prend toute la largeur et défile verticalement :
      // le texte est alors bien plus grand. En portrait, elle tient dans
      // l'écran (zone de texte agrandie au maximum, zoom à deux doigts).
      final landscape = constraints.maxWidth > constraints.maxHeight;
      final scale = landscape
          ? constraints.maxWidth / crop.width
          : math.min(constraints.maxWidth / crop.width, constraints.maxHeight / crop.height);
      final w = crop.width * scale;
      final h = crop.height * scale;
      final dpr = MediaQuery.devicePixelRatioOf(context);
      Offset toImage(Offset local) => local / scale + crop.topLeft;

      Widget content = SizedBox(
        width: w,
        height: h,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onEmptyTap,
          onDoubleTapDown: (d) => _doubleTapPoint = toImage(d.localPosition),
          onDoubleTap: _onDoubleTap,
          onLongPressStart: (d) => _onLongPress(toImage(d.localPosition)),
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              minHeight: 0,
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: -crop.topLeft * scale,
                child: SizedBox(
                  width: imgW * scale,
                  height: imgH * scale,
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(
                          File('${widget.pagesDir}/${MushafAssetsConfig.pageFileName(widget.page)}'),
                          fit: BoxFit.fill,
                          // Décodage à la taille affichée (×2 pour rester net au
                          // zoom), sans dépasser la résolution de l'image.
                          cacheWidth: math.min(imgW, (imgW * scale * dpr * (landscape ? 1 : 2)).round()),
                          filterQuality: FilterQuality.high,
                          isAntiAlias: true,
                          gaplessPlayback: true,
                          errorBuilder: (_, __, ___) => const Center(child: Text('Page introuvable')),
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

      if (landscape) {
        return SingleChildScrollView(child: Center(child: content));
      }

      _viewSize = Size(w, h);
      return Center(
        child: Listener(
          onPointerDown: _pointerDown,
          onPointerMove: _pointerMove,
          onPointerUp: _pointerUp,
          onPointerCancel: _pointerUp,
          child: ClipRect(
            child: SizedBox(
              width: w,
              height: h,
              child: Transform(
                transform: Matrix4.identity()
                  ..translate(_offset.dx, _offset.dy)
                  ..scale(_zoom, _zoom),
                child: content,
              ),
            ),
          ),
        ),
      );
    });
  }
}
