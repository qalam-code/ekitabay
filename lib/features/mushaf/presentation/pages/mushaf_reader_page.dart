import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../injection_container.dart';
import '../../../bookmarks/bookmarks_provider.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../../mushaf_audio/presentation/widgets/mushaf_audio_bar.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../translation/presentation/providers/translation_provider.dart';
import '../../../translation/presentation/widgets/translation_page_view.dart';
import '../../data/juz.dart';
import '../../data/mushaf_edition.dart';
import '../../data/mushaf_repository.dart';
import '../widgets/mushaf_text_page_view.dart';
import '../../../../core/resume/resume_service.dart';
import '../../../../core/theme/palette.dart';

/// Lecteur du Mushaf en plein écran : la page occupe tout l'écran (le titre de
/// la sourate et le numéro de page sont déjà imprimés sur la page).
/// Toucher hors d'un verset affiche ou masque les commandes flottantes.
class MushafReaderPage extends StatefulWidget {
  const MushafReaderPage({super.key, required this.initialPage, this.focusSerial, this.startSerial});

  final int initialPage;
  final int? focusSerial;

  /// Début de la lecture (sourate choisie) : l'écoute et la traduction
  /// partent de ce verset, même s'il est au milieu de la page.
  final int? startSerial;

  @override
  State<MushafReaderPage> createState() => _MushafReaderPageState();
}

class _MushafReaderPageState extends State<MushafReaderPage> {
  /// Page d'ouverture : celle du verset visé dans l'édition affichée (V1 ou
  /// V2 n'ont pas toujours le même découpage), sinon la page demandée.
  late final int _initial = () {
    final serial = widget.focusSerial ?? widget.startSerial;
    return serial != null ? sl<MushafRepository>().pageOf(serial) : widget.initialPage;
  }();
  late final PageController _controller = PageController(initialPage: _initial - 1);
  late int _page = _initial;
  final _audio = sl<MushafAudioProvider>();
  final _editions = sl<MushafEdition>();

  /// Édition changée depuis les réglages (ouverts depuis le lecteur) : les
  /// pages sont redessinées dans la nouvelle édition.
  void _onEdition() {
    if (!mounted) return;
    final keep = _page;
    setState(() {});
    // Les nouvelles pages repartiraient de la page d'ouverture : on reste
    // sur la page affichée.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.hasClients) _controller.jumpToPage(keep - 1);
    });
  }
  int? _followedSerial;
  bool _controlsVisible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    // Plein écran : barres système masquées (un glissement depuis le bord les rappelle).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _audio.addListener(_followAudio);
    _editions.addListener(_onEdition);
    _audio.addListener(_hideWhenPlaying);
    // Pendant la lecture, l'écran ne s'éteint pas.
    WakelockPlus.enable();
    // Après la première image : prévenir pendant la construction de la page
    // ferait reconstruire d'autres écrans au mauvais moment.
    WidgetsBinding.instance.addPostFrameCallback((_) => sl<BookmarksProvider>().setLastPage(_initial));
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _audio.removeListener(_followAudio);
    _editions.removeListener(_onEdition);
    _audio.removeListener(_hideWhenPlaying);
    WakelockPlus.disable();
    // En quittant le lecteur, on arrête la récitation. Un téléchargement en
    // cours continue (pastille globale) : le lecteur ne l'attend simplement plus.
    if (_audio.hasSession || _audio.isDownloading || _audio.isLoading) _audio.stop();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _controller.dispose();
    super.dispose();
  }

  /// Les commandes disparaissent seules après quelques secondes.
  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      // Pendant le téléchargement de la sourate, la barre reste ouverte :
      // elle se fermera seule quand la récitation démarrera.
      if (_audio.isDownloading || _audio.isLoading) return;
      if (mounted) setState(() => _controlsVisible = false);
    });
  }

  /// La récitation démarre : les commandes et la barre du lecteur se cachent
  /// peu après (toucher la page les fait revenir). Pendant le téléchargement,
  /// elles restent ouvertes.
  bool _wasPlaying = false;
  void _hideWhenPlaying() {
    final playing = _audio.isPlaying;
    // Téléchargement en cours : la barre reste visible (progression).
    if (_audio.isDownloading) {
      _hideTimer?.cancel();
      if (!_controlsVisible && mounted) setState(() => _controlsVisible = true);
      _wasPlaying = playing;
      return;
    }
    if (playing && !_wasPlaying && _controlsVisible) {
      _hideTimer?.cancel();
      _hideTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) setState(() => _controlsVisible = false);
      });
    }
    _wasPlaying = playing;
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleHide();
  }

  /// Pendant la récitation, tourne la page quand le verset lu change de page.
  void _followAudio() {
    final serial = _audio.currentSerial;
    if (serial == null || serial == _followedSerial || !_controller.hasClients) return;
    _followedSerial = serial;
    final page = sl<MushafRepository>().pageOf(serial);
    final visible = sl<MushafRepository>().layout(_page).ayahs.any((a) => a.serial == serial);
    if (!visible) {
      _controller.animateToPage(page - 1,
          duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
    }
  }

  Future<void> _goToPage() async {
    _hideTimer?.cancel();
    final input = TextEditingController();
    final page = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Aller à la page', style: TextStyle(fontFamily: 'Roboto')),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(hintText: '1 – 604'),
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler', style: TextStyle(fontFamily: 'Roboto'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(input.text)),
              child: const Text('OK', style: TextStyle(fontFamily: 'Roboto'))),
        ],
      ),
    );
    if (page != null && page >= 1 && page <= MushafRepository.pageCount) {
      _controller.jumpToPage(page - 1);
    }
    _scheduleHide();
  }

  /// Bascule entre les pages du Mushaf et la lecture avec traduction.
  /// La première fois, la traduction est choisie et téléchargée.
  Future<void> _toggleMode() async {
    _hideTimer?.cancel();
    final tr = context.read<TranslationProvider>();
    if (tr.mode == ReadingMode.translation) {
      await tr.setMode(ReadingMode.mushaf);
    } else if (!await tr.setMode(ReadingMode.translation) && mounted) {
      // Texte arabe indisponible (hors ligne au premier usage).
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr.errorMessage ?? 'Texte arabe indisponible pour le moment.',
              style: const TextStyle(fontFamily: 'Roboto'))));
    }
    _scheduleHide();
  }

  @override
  Widget build(BuildContext context) =>
      ResumeMarker(kind: 'mushaf', args: {'page': _initial}, child: Builder(builder: _resumable));

  Widget _resumable(BuildContext context) {
    final surah = sl<MushafRepository>().surahForPage(_page);
    final mode = context.select<TranslationProvider, ReadingMode>((t) => t.mode);
    final bookmarked = context.select<BookmarksProvider, bool>((b) => b.isBookmarked(_page));
    // La barre audio reste visible pendant une récitation.
    // … et aussi pendant le téléchargement ou le chargement de la sourate.
    const latin = TextStyle(fontFamily: 'Roboto', color: Colors.white);
    const green = Color(0xFF006437);

    return Scaffold(
      // même fond que la page en texte, pour que la feuille se détache
      backgroundColor: P.dark ? const Color(0xFF0B120F) : const Color(0xFFEFE7D4),
      body: Stack(
        children: [
          // La page occupe tout l'écran, sous les commandes flottantes.
          Positioned.fill(
            child: SafeArea(
              child: PageView.builder(
                      // Nouvelle édition : nouvelles pages (polices et découpage).
                      key: ValueKey(_editions.current),
                      controller: _controller,
                      // La page voisine est préparée à l'avance : pas d'attente en tournant.
                      allowImplicitScrolling: true,
                      // Un court glissement suffit pour tourner la page.
                      physics: const _EasyPageTurnPhysics(),
                      // Sens de lecture arabe : la page suivante est à gauche.
                      reverse: true,
                      itemCount: MushafRepository.pageCount,
                      onPageChanged: (i) {
                        setState(() => _page = i + 1);
                        sl<BookmarksProvider>().setLastPage(i + 1);
                      },
                      itemBuilder: (context, i) => mode == ReadingMode.translation
                          ? TranslationPageView(
                              page: i + 1,
                              onEmptyTap: _toggleControls,
                              startSerial: i + 1 == _initial ? widget.startSerial : null,
                            )
                          : MushafTextPageView(
                              page: i + 1,
                              focusSerial: i + 1 == _initial ? widget.focusSerial : null,
                              onEmptyTap: _toggleControls,
                            ),
                    ),
            ),
          ),

          // Commandes du haut : retour, sourate et page, aller à, surlignages.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_controlsVisible,
              child: AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: SafeArea(
                  bottom: false,
                  minimum: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                  child: Material(
                    color: green.withValues(alpha: 0.94),
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: const Color(0xFFE8D3A6).withValues(alpha: 0.55), width: 0.8),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SizedBox(
                      height: 54,
                      child: Stack(children: [
                        const Positioned.fill(child: StarPattern()),
                        Row(
                        children: [
                          const BackButton(color: Colors.white),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(surah.englishName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: latin.copyWith(
                                        fontSize: 15, fontWeight: FontWeight.w600)),
                                Text('Page $_page · Juz ${juzOfPage(_page)}',
                                    style: latin.copyWith(fontSize: 12, color: Colors.white70)),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: mode == ReadingMode.translation
                                ? 'Pages du Mushaf'
                                : 'Lecture avec traduction',
                            color: Colors.white,
                            icon: Icon(mode == ReadingMode.translation
                                ? Icons.menu_book_rounded
                                : Icons.translate_rounded),
                            onPressed: _toggleMode,
                          ),

                          IconButton(
                            tooltip: bookmarked ? 'Retirer le marque-page' : 'Poser un marque-page',
                            color: Colors.white,
                            icon: Icon(bookmarked ? Icons.bookmark : Icons.bookmark_add_outlined),
                            onPressed: () async {
                              _scheduleHide();
                              final added = await context.read<BookmarksProvider>().toggle(_page);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(SnackBar(
                                  duration: const Duration(seconds: 2),
                                  content: Text(
                                      added
                                          ? 'Marque-page posé sur la page $_page'
                                          : 'Marque-page retiré',
                                      style: const TextStyle(fontFamily: 'Roboto')),
                                ));
                            },
                          ),
                          IconButton(
                            tooltip: 'Aller à la page',
                            color: Colors.white,
                            icon: const Icon(Icons.find_in_page_outlined),
                            onPressed: _goToPage,
                          ),
                          IconButton(
                            tooltip: 'Paramètres',
                            color: Colors.white,
                            icon: const Icon(Icons.settings_outlined),
                            onPressed: () {
                              _hideTimer?.cancel();
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const SettingsPage()),
                              );
                            },
                          ),
                        ],
                      ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Barre audio en bas, avec les commandes (cachée pendant la récitation).
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: !_controlsVisible,
              child: AnimatedOpacity(
                opacity: _controlsVisible ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                // Une seule carte : commandes du lecteur, puis la progression
                // dans le Coran juste en dessous.
                child: MushafAudioBar(
                  currentPage: _page,
                  startSerial: widget.startSerial != null &&
                          sl<MushafRepository>().pageOf(widget.startSerial!) == _page
                      ? widget.startSerial
                      : null,
                  footer: _PageSlider(
                    page: _page,
                    onDragStart: () => _hideTimer?.cancel(),
                    onPicked: (p) {
                      _controller.jumpToPage(p - 1);
                      _scheduleHide();
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Curseur de pages (sens arabe : la page 1 à droite), avec un repère au
/// début de chaque juzʾ. La page n'est ouverte qu'au relâchement.
class _PageSlider extends StatefulWidget {
  const _PageSlider({required this.page, required this.onPicked, this.onDragStart});

  final int page;
  final ValueChanged<int> onPicked;
  final VoidCallback? onDragStart;

  @override
  State<_PageSlider> createState() => _PageSliderState();
}

class _PageSliderState extends State<_PageSlider> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF006437);
    const last = MushafRepository.pageCount;
    final value = _dragging ?? widget.page.toDouble();
    final shown = value.round();
    final surah = sl<MushafRepository>().surahForPage(shown);

    final gold = P.gold;
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: P.line))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Page $shown · ${surah.englishName} · Juz ${juzOfPage(shown)}',
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 12,
                fontWeight: _dragging == null ? FontWeight.w400 : FontWeight.w700,
                color: _dragging == null ? P.muted : P.tone(green),
              ),
            ),
            Directionality(
              textDirection: TextDirection.rtl,
              child: SizedBox(
                height: 36,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // repères de juzʾ
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: CustomPaint(painter: _JuzTicksPainter()),
                      ),
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        activeTrackColor: gold,
                        inactiveTrackColor: P.line,
                        thumbColor: gold,
                        overlayColor: gold.withValues(alpha: 0.15),
                      ),
                      child: Slider(
                        min: 1,
                        max: last.toDouble(),
                        value: value.clamp(1.0, last.toDouble()),
                        onChangeStart: (_) => widget.onDragStart?.call(),
                        onChanged: (v) => setState(() => _dragging = v),
                        onChangeEnd: (v) {
                          setState(() => _dragging = null);
                          widget.onPicked(v.round());
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JuzTicksPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFC9C1AE)
      ..strokeWidth = 2;
    const last = MushafRepository.pageCount;
    for (final p in juzStartPages.skip(1)) {
      // RTL : page 1 à droite
      final x = size.width - (p - 1) / (last - 1) * size.width;
      canvas.drawLine(Offset(x, size.height / 2 - 7), Offset(x, size.height / 2 - 3), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}


/// Tourner la page comme un livre : un glissement d'environ un cinquième de
/// l'écran, ou un geste vif même court, suffit (au lieu de la moitié).
class _EasyPageTurnPhysics extends PageScrollPhysics {
  const _EasyPageTurnPhysics({super.parent});

  @override
  _EasyPageTurnPhysics applyTo(ScrollPhysics? ancestor) =>
      _EasyPageTurnPhysics(parent: buildParent(ancestor));

  // un geste vif, même court, tourne la page
  @override
  double get minFlingVelocity => 80;

  @override
  double get minFlingDistance => 8;

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final viewport = position.viewportDimension;
    if (viewport <= 0) return super.createBallisticSimulation(position, velocity);
    final page = position.pixels / viewport;
    final f = page - page.floorToDouble(); // part de la page voisine déjà visible
    double target;
    if (velocity > minFlingVelocity) {
      target = page.ceilToDouble();
    } else if (velocity < -minFlingVelocity) {
      target = page.floorToDouble();
    } else if (f > 0.2 && f < 0.8 && velocity.abs() > 1) {
      // glissement d'un cinquième, puis le doigt se lève : sens du geste
      target = velocity > 0 ? page.ceilToDouble() : page.floorToDouble();
    } else {
      target = page.roundToDouble();
    }
    target = target.clamp(position.minScrollExtent / viewport, position.maxScrollExtent / viewport);
    final targetPixels = target * viewport;
    if ((targetPixels - position.pixels).abs() < toleranceFor(position).distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, targetPixels, velocity,
        tolerance: toleranceFor(position));
  }
}
