import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/adhkar_repository.dart';
import '../adhkar_provider.dart';
import '../../../../core/share/share_builders.dart';
import '../../../../core/share/share_content.dart';
import '../../../../core/share/share_sheet.dart';
import '../../../../core/resume/resume_service.dart';
import '../../../../injection_container.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../../../core/theme/palette.dart';

Color get _brown => P.tone(const Color(0xFF7A4E12));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Un chapitre : une invocation par écran, avec un grand compteur.
/// Toucher le compteur compte une récitation ; une fois le nombre atteint,
/// on passe à l'invocation suivante.
class AdhkarCategoryPage extends StatefulWidget {
  const AdhkarCategoryPage({super.key, required this.categoryId});
  final int categoryId;

  @override
  State<AdhkarCategoryPage> createState() => _AdhkarCategoryPageState();
}

class _AdhkarCategoryPageState extends State<AdhkarCategoryPage> {
  final _controller = PageController();
  final Map<int, int> _done = {}; // index → récitations faites
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    // L'audio d'une invocation s'arrête en quittant le chapitre.
    final audio = sl<MushafAudioProvider>();
    if (audio.clipId?.startsWith('dhikr-') ?? false) audio.stop();
    super.dispose();
  }

  void _count(AdhkarCategory c) {
    final item = c.items[_index];
    final n = (_done[_index] ?? 0);
    if (n >= item.count) return;
    setState(() => _done[_index] = n + 1);
    if (n + 1 >= item.count) {
      HapticFeedback.mediumImpact();
      if (_index < c.items.length - 1) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted) {
            _controller.nextPage(
                duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
          }
        });
      }
    } else {
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) =>
      ResumeMarker(kind: 'adhkar_category', args: {'id': widget.categoryId}, child: Builder(builder: _resumable));

  Widget _resumable(BuildContext context) {
    final p = context.watch<AdhkarProvider>();
    final c = p.byId(widget.categoryId);
    if (c == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (c.items.isEmpty) {
      return Scaffold(
        appBar: AppBar(flexibleSpace: const StarPattern(), backgroundColor: P.moduleBar(const Color(0xFF7A4E12)), foregroundColor: P.onBar, title: Text(c.title, style: _latin)),
        body: const Center(child: Text('Ce chapitre est vide.', style: _latin)),
      );
    }

    final total = c.items.fold<int>(0, (s, d) => s + d.count);
    final done = [for (var i = 0; i < c.items.length; i++) (_done[i] ?? 0)].fold<int>(0, (a, b) => a + b);
    final finished = done >= total;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF7A4E12)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _latin),
        actions: [
          IconButton(
            tooltip: p.isFavorite(c.id) ? 'Retirer des favoris' : 'Ajouter aux favoris',
            icon: Icon(p.isFavorite(c.id) ? Icons.star_rounded : Icons.star_border_rounded),
            onPressed: () => p.toggleFavorite(c.id),
          ),
          PopupMenuButton<String>(
            tooltip: 'Affichage',
            icon: const Icon(Icons.translate_rounded),
            onSelected: (v) => v == 'tr'
                ? p.setDisplay(translit: !p.showTranslit)
                : p.setDisplay(french: !p.showFrench),
            itemBuilder: (_) => [
              CheckedPopupMenuItem(value: 'tr', checked: p.showTranslit, child: const Text('Phonétique', style: _latin)),
              CheckedPopupMenuItem(value: 'fr', checked: p.showFrench, child: const Text('Traduction', style: _latin)),
            ],
          ),
          IconButton(
            tooltip: 'Recommencer',
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: () {
              setState(_done.clear);
              _controller.jumpToPage(0);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    minHeight: 6,
                    color: _brown,
                    backgroundColor: P.line,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  finished
                      ? 'Terminé, bārak Allāhu fīk.'
                      : 'Invocation ${_index + 1} / ${c.items.length}',
                  style: _latin.copyWith(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              reverse: true, // sens arabe
              itemCount: c.items.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => _DhikrView(dhikr: c.items[i], title: c.title),
            ),
          ),
          _Counter(
            done: _done[_index] ?? 0,
            count: c.items[_index].count,
            onTap: () => _count(c),
          ),
        ],
      ),
    );
  }
}

class _DhikrView extends StatelessWidget {
  const _DhikrView({required this.dhikr, required this.title});
  final Dhikr dhikr;
  final String title;

  String get _clipId => 'dhikr-${dhikr.number ?? dhikr.text.hashCode}';

  Future<void> _listen(BuildContext context, MushafAudioProvider audio) async {
    if (audio.clipId == _clipId && audio.isPlaying) {
      await audio.stop();
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await context.read<AdhkarProvider>().repository.audioFile(dhikr);
      await audio.playClip(id: _clipId, path: file.path, title: title, artist: 'Ḥiṣn al-Muslim');
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Audio indisponible. Vérifiez votre connexion Internet.', style: _latin)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdhkarProvider>();
    final audio = context.watch<MushafAudioProvider>();
    final playing = audio.clipId == _clipId && audio.isPlaying;
    final showTr = p.showTranslit && dhikr.translit.isNotEmpty;
    final showFr = p.showFrench && dhikr.french.isNotEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        if (dhikr.note.isNotEmpty && p.showFrench)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(dhikr.note,
                style: _latin.copyWith(fontSize: 13.5, fontStyle: FontStyle.italic, color: _brown)),
          ),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: P.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: P.goldLine, width: 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('۞', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: P.gold)),
              SelectableText(
                dhikr.text,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 23, height: 1.95, color: P.arabic),
              ),
              if (showTr) ...[
                Divider(height: 24, color: P.gold.withValues(alpha: 0.6)),
                SelectableText(dhikr.translit,
                    style: _latin.copyWith(
                        fontSize: 15.5, height: 1.5, fontStyle: FontStyle.italic, color: _brown)),
              ],
              if (showFr) ...[
                SizedBox(height: showTr ? 12 : 0),
                if (!showTr) Divider(height: 24, color: P.gold.withValues(alpha: 0.6)),
                SelectableText(dhikr.french, style: _latin.copyWith(fontSize: 15.5, height: 1.5, color: _ink)),
              ],
              if ((showTr || showFr) && dhikr.source.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('Source : ${dhikr.source}', style: _latin.copyWith(fontSize: 11.5, color: _muted)),
              ],
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          children: [
            if (dhikr.audio != null)
              TextButton.icon(
                onPressed: () => _listen(context, audio),
                icon: Icon(playing ? Icons.stop_rounded : Icons.volume_up_rounded, size: 18),
                label: Text(playing ? 'Arrêter' : 'Écouter', style: _latin),
              ),
            TextButton.icon(
              onPressed: () async {
                final fr = dhikr.french.isNotEmpty ? '\n\n${dhikr.french}' : '';
                await Clipboard.setData(
                    ClipboardData(text: withSignature('${dhikr.text}$fr\n\n— Ḥiṣn al-Muslim, $title')));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Invocation copiée', style: _latin)));
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copier', style: _latin),
            ),
            TextButton.icon(
              onPressed: () => showShareSheet(
                  context, dhikrShareContent(dhikr.text, title, translation: dhikr.french)),
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('Partager', style: _latin),
            ),
          ],
        ),
        if (dhikr.french.isNotEmpty || dhikr.translit.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(AdhkarRepository.frenchCredit,
                style: _latin.copyWith(fontSize: 10.5, color: _muted)),
          ),
      ],
    );
  }
}

/// Grand bouton de comptage, facile à toucher sans regarder.
class _Counter extends StatelessWidget {
  const _Counter({required this.done, required this.count, required this.onTap});
  final int done;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final complete = done >= count;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Material(
          color: complete ? const Color(0xFF2E8A5C) : P.moduleBar(const Color(0xFF7A4E12)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: P.gold, width: 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: SizedBox(
              height: 92,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(complete ? Icons.check_rounded : Icons.touch_app_rounded,
                      color: Colors.white, size: 30),
                  const SizedBox(width: 14),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$done / $count',
                          style: _latin.copyWith(
                              fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
                      Text(complete ? 'Fait' : 'Toucher pour compter',
                          style: _latin.copyWith(fontSize: 13, color: Colors.white70)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
