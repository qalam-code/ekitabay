import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../../core/widgets/lesson_validation_note.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/tajwid_audio_repository.dart';
import '../../data/tajwid_lessons.dart';
import '../../data/tajwid_rules.dart';
import '../tajwid_provider.dart';
import '../widgets/tajwid_text.dart';
import 'tajwid_home_page.dart' show tajwidRed;
import '../../../../core/resume/resume_service.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Une leçon : explication, points clés, exemples coraniques colorés et écoutables.
class TajwidLessonPage extends StatefulWidget {
  const TajwidLessonPage({super.key, required this.index});
  final int index;

  @override
  State<TajwidLessonPage> createState() => _TajwidLessonPageState();
}

class _TajwidLessonPageState extends State<TajwidLessonPage> {
  late final _audio = sl<MushafAudioProvider>();

  @override
  void dispose() {
    if (_audio.hasSession || _audio.isDownloading || _audio.clipId != null) _audio.stop();
    super.dispose();
  }

  void _go(int index) => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => TajwidLessonPage(index: index)));

  @override
  Widget build(BuildContext context) =>
      ResumeMarker(kind: 'tajwid_lesson', args: {'index': widget.index}, child: Builder(builder: _resumable));

  Widget _resumable(BuildContext context) {
    final lesson = tajwidLessons[widget.index];
    final p = context.watch<TajwidProvider>();
    final done = p.isDone(lesson.id);
    final last = tajwidLessons.length - 1;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF8E2F3C)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text('Leçon ${widget.index + 1} / ${last + 1}', style: _latin),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          PremiumHero(
            color: const Color(0xFF8E2F3C),
            medal: '${widget.index + 1}',
            kicker: done ? 'Leçon ${widget.index + 1} · validée' : 'Leçon ${widget.index + 1} sur ${last + 1}',
            title: lesson.title,
            arabic: lesson.arabic,
          ),
          OverlapCard(
            child: Text(lesson.intro, style: _latin.copyWith(fontSize: 15, height: 1.6, color: _ink)),
          ),
          Transform.translate(
            offset: const Offset(0, -26),
            child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LessonValidationNote(
            color: tajwidRed,
            text: 'Quand vous avez bien compris, validez la leçon avec le bouton '
                '« J\'ai compris cette leçon » en bas de page.',
          ),
          if (lesson.points.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final pt in lesson.points)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: EdgeInsets.only(top: 7, right: 10),
                    child: Icon(Icons.circle, size: 6, color: tajwidRed),
                  ),
                  Expanded(
                      child: Text(pt,
                          style: _latin.copyWith(fontSize: 14.5, height: 1.55, color: _ink))),
                ]),
              ),
          ],
          if (lesson.rules.isNotEmpty) ...[
            const SizedBox(height: 8),
            TajwidLegend(codes: lesson.rules),
          ],
          if (lesson.examples.isNotEmpty) ...[
            const SizedBox(height: 18),
            SectionTitle('EXEMPLES'),
            const SizedBox(height: 8),
            for (final e in lesson.examples) _ExampleCard(example: e, rules: lesson.rules),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: done ? const Color(0xFF2E8A5C) : tajwidRed,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => p.toggle(lesson.id),
            icon: Icon(done ? Icons.check_circle_rounded : Icons.check_rounded),
            label: Text(done ? 'Leçon comprise' : 'J\'ai compris cette leçon', style: _latin),
          ),
          const SizedBox(height: 8),
          Row(children: [
            if (widget.index > 0)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _go(widget.index - 1),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Précédente', style: _latin),
                ),
              ),
            if (widget.index > 0 && widget.index < last) const SizedBox(width: 10),
            if (widget.index < last)
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _go(widget.index + 1),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('Suivante', style: _latin),
                    SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, size: 18),
                  ]),
                ),
              ),
          ]),
            ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExampleCard extends StatefulWidget {
  const _ExampleCard({required this.example, required this.rules});
  final TajwidExample example;
  final List<String> rules;

  @override
  State<_ExampleCard> createState() => _ExampleCardState();
}

class _ExampleCardState extends State<_ExampleCard> {
  late final Future<String> _text =
      context.read<TajwidProvider>().repository.ayah(widget.example.surah, widget.example.ayah);

  /// Bouton en cours de préparation (téléchargement du verset) : « part », « ayah » ou null.
  String? _busy;

  String _id(bool whole) {
    final e = widget.example;
    return whole || !e.isExcerpt
        ? 'tajwid:${e.surah}:${e.ayah}'
        : 'tajwid:${e.surah}:${e.ayah}:${e.from}-${e.to}';
  }

  /// Écoute l'extrait (ou le verset entier) : seul le verset est téléchargé,
  /// une fois, puis gardé sur l'appareil.
  Future<void> _listen({required bool whole, int times = 1}) async {
    final e = widget.example;
    final audio = context.read<MushafAudioProvider>();
    final id = _id(whole);
    if (audio.clipId == id && audio.isPlaying) {
      await audio.stop();
      return;
    }
    setState(() => _busy = whole ? 'ayah' : 'part');
    try {
      final verse = await sl<TajwidAudioRepository>().verse(e.surah, e.ayah);
      final range = whole || !e.isExcerpt ? null : verse.clip(e.from!, e.to!);
      final surah = sl<MushafRepository>().surahs[e.surah - 1];
      await audio.playClip(
        id: id,
        path: verse.path,
        title: 'Tajwid · ${surah.englishName} ${e.surah}:${e.ayah}',
        artist: TajwidAudioRepository.reciterName,
        start: range?.$1,
        end: range?.$2,
        times: times,
      );
    } catch (err) {
      if (!mounted) return;
      final s = '$err';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(
            s.contains('CERT') || s.contains('Handshake')
                ? 'Connexion refusée : ce réseau intercepte les échanges sécurisés. '
                    'Essayez un autre Wi-Fi ou les données mobiles.'
                : 'Impossible de télécharger ce verset. Vérifiez votre connexion Internet.',
            style: _latin,
          ),
        ));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.example;
    final surah = sl<MushafRepository>().surahs[e.surah - 1];
    final audio = context.watch<MushafAudioProvider>();
    final playingPart = audio.clipId == _id(false) && audio.isPlaying;
    final playingAyah = e.isExcerpt && audio.clipId == _id(true) && audio.isPlaying;
    final playing = playingPart || playingAyah;

    Widget icon(bool busy, bool active) => busy
        ? SizedBox(
            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: tajwidRed))
        : Icon(active ? Icons.stop_circle_outlined : Icons.play_circle_outline_rounded,
            color: tajwidRed);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      decoration: BoxDecoration(
        color: playing ? const Color(0xFFFBF1D6) : P.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: P.goldLine, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FutureBuilder<String>(
            future: _text,
            builder: (_, snap) {
              if (snap.hasError) {
                return Text('Texte indisponible (connexion Internet ?)',
                    style: _latin.copyWith(color: Colors.red.shade700));
              }
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                );
              }
              var segments = parseTajwid(snap.data!,
                  stripBasmala: e.ayah == 1 && e.surah != 1 && e.surah != 9);
              if (e.isExcerpt) segments = sliceTajwidWords(segments, e.from!, e.to!);
              return Row(children: [
                if (e.isExcerpt)
                  Text('…', style: _latin.copyWith(fontSize: 20, color: _muted)),
                Expanded(
                  child: TajwidText(
                    segments: segments,
                    only: widget.rules.toSet(),
                    fontSize: 25,
                  ),
                ),
                if (e.isExcerpt)
                  Text('…', style: _latin.copyWith(fontSize: 20, color: _muted)),
              ]);
            },
          ),
          const SizedBox(height: 4),
          Text(e.note, style: _latin.copyWith(fontSize: 13.5, color: _ink, height: 1.4)),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${surah.englishName} ${e.surah}:${e.ayah}'
                '${e.isExcerpt ? ' · extrait' : ''}',
                style: _latin.copyWith(fontSize: 12, color: _muted),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: _busy != null ? null : () => _listen(whole: false),
                icon: icon(_busy == 'part', playingPart),
                label: Text(playingPart ? 'Arrêter' : 'Écouter',
                    style: _latin.copyWith(color: tajwidRed)),
              ),
              TextButton(
                onPressed: _busy != null ? null : () => _listen(whole: false, times: 3),
                child: Text('×3', style: _latin.copyWith(color: tajwidRed)),
              ),
              if (e.isExcerpt)
                TextButton.icon(
                  onPressed: _busy != null ? null : () => _listen(whole: true),
                  icon: icon(_busy == 'ayah', playingAyah),
                  label: Text('Verset entier', style: _latin.copyWith(color: tajwidRed)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
