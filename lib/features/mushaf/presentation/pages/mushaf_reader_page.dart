import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf_assets/data/mushaf_assets_repository.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../../mushaf_audio/presentation/widgets/mushaf_audio_bar.dart';
import '../../data/mushaf_repository.dart';
import '../widgets/mushaf_page_view.dart';
import 'highlights_page.dart';

/// Lecteur du Mushaf en plein écran : la page occupe tout l'écran (le titre de
/// la sourate et le numéro de page sont déjà imprimés sur la page).
/// Toucher hors d'un verset affiche ou masque les commandes flottantes.
class MushafReaderPage extends StatefulWidget {
  const MushafReaderPage({super.key, required this.initialPage, this.focusSerial});

  final int initialPage;
  final int? focusSerial;

  @override
  State<MushafReaderPage> createState() => _MushafReaderPageState();
}

class _MushafReaderPageState extends State<MushafReaderPage> {
  late final PageController _controller =
      PageController(initialPage: widget.initialPage - 1);
  late int _page = widget.initialPage;
  String? _pagesDir;
  final _audio = sl<MushafAudioProvider>();
  int? _followedSerial;
  bool _controlsVisible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    // Plein écran : barres système masquées (un glissement depuis le bord les rappelle).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _audio.addListener(_followAudio);
    sl<MushafAssetsRepository>().pagesDirectory().then((d) {
      if (mounted) setState(() => _pagesDir = d.path);
    });
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _audio.removeListener(_followAudio);
    // En quittant le lecteur, on arrête la récitation.
    if (_audio.hasSession) _audio.stop();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _controller.dispose();
    super.dispose();
  }

  /// Les commandes disparaissent seules après quelques secondes.
  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _controlsVisible = false);
    });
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

  @override
  Widget build(BuildContext context) {
    final surah = sl<MushafRepository>().surahForPage(_page);
    // La barre audio reste visible pendant une récitation.
    final audioActive = context.select<MushafAudioProvider, bool>((a) => a.hasSession);
    const latin = TextStyle(fontFamily: 'Roboto', color: Colors.white);
    const green = Color(0xFF006437);

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // La page occupe tout l'écran, sous les commandes flottantes.
          Positioned.fill(
            child: SafeArea(
              child: _pagesDir == null
                  ? const Center(child: CircularProgressIndicator())
                  : PageView.builder(
                      controller: _controller,
                      // Sens de lecture arabe : la page suivante est à gauche.
                      reverse: true,
                      itemCount: MushafRepository.pageCount,
                      onPageChanged: (i) => setState(() => _page = i + 1),
                      itemBuilder: (context, i) => MushafPageView(
                        page: i + 1,
                        pagesDir: _pagesDir!,
                        focusSerial: i + 1 == widget.initialPage ? widget.focusSerial : null,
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
                child: Material(
                  color: green.withValues(alpha: 0.92),
                  elevation: 4,
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: 52,
                      child: Row(
                        children: [
                          const BackButton(color: Colors.white),
                          Expanded(
                            child: Text('${surah.englishName} · page $_page',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: latin.copyWith(fontSize: 16)),
                          ),
                          IconButton(
                            tooltip: 'Aller à la page',
                            color: Colors.white,
                            icon: const Icon(Icons.find_in_page_outlined),
                            onPressed: _goToPage,
                          ),
                          IconButton(
                            tooltip: 'Mes surlignages',
                            color: Colors.white,
                            icon: const Icon(Icons.format_paint_outlined),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const HighlightsPage()),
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

          // Barre audio en bas : avec les commandes, ou en permanence pendant la récitation.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: !(_controlsVisible || audioActive),
              child: AnimatedOpacity(
                opacity: _controlsVisible || audioActive ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: MushafAudioBar(currentPage: _page),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
