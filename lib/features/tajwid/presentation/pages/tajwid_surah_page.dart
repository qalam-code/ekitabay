import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/juz.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/tajwid_audio_repository.dart';
import '../../data/tajwid_rules.dart';
import '../tajwid_provider.dart';
import '../widgets/tajwid_text.dart';
import 'tajwid_home_page.dart' show tajwidRed;
import '../../../../core/theme/palette.dart';

Color get _paper => P.bg;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Une sourate entière colorée selon le tajwid, chaque verset écoutable.
class TajwidSurahPage extends StatefulWidget {
  const TajwidSurahPage({super.key, required this.surahNumber});
  final int surahNumber;

  @override
  State<TajwidSurahPage> createState() => _TajwidSurahPageState();
}

class _TajwidSurahPageState extends State<TajwidSurahPage> {
  late final Future<List<String>> _texts =
      context.read<TajwidProvider>().repository.surah(widget.surahNumber);
  late final _audio = sl<MushafAudioProvider>();
  bool _legend = true;

  /// Verset en cours de téléchargement (spinner sur son bouton).
  int? _busyAyah;

  @override
  void dispose() {
    if (_audio.hasSession || _audio.isDownloading || _audio.clipId != null) _audio.stop();
    super.dispose();
  }

  String _id(int ayah) => 'tajwid:${widget.surahNumber}:$ayah';

  /// Écoute un verset : seul ce verset est téléchargé (une fois), pas la sourate.
  Future<void> _listen(int ayah) async {
    if (_audio.clipId == _id(ayah) && _audio.isPlaying) {
      await _audio.stop();
      return;
    }
    setState(() => _busyAyah = ayah);
    try {
      final verse = await sl<TajwidAudioRepository>().verse(widget.surahNumber, ayah);
      final surah = sl<MushafRepository>().surahs[widget.surahNumber - 1];
      await _audio.playClip(
        id: _id(ayah),
        path: verse.path,
        title: 'Tajwid · ${surah.englishName} ${surah.number}:$ayah',
        artist: TajwidAudioRepository.reciterName,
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
      if (mounted) setState(() => _busyAyah = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final surah = sl<MushafRepository>().surahs[widget.surahNumber - 1];
    final audio = context.watch<MushafAudioProvider>();

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF8E2F3C)),
        foregroundColor: Color(0xFF1E2A24),
        surfaceTintColor: Colors.transparent,
        title: Text('${surah.number}. ${surah.englishName}', style: _latin),
        actions: [
          IconButton(
            tooltip: 'Légende des couleurs',
            icon: Icon(_legend ? Icons.palette : Icons.palette_outlined),
            onPressed: () => setState(() => _legend = !_legend),
          ),
          if (audio.hasSession || audio.isDownloading || audio.clipId != null)
            IconButton(
              tooltip: 'Arrêter',
              icon: const Icon(Icons.stop_circle_outlined),
              onPressed: audio.stop,
            ),
        ],
      ),
      body: FutureBuilder<List<String>>(
        future: _texts,
        builder: (_, snap) {
          if (snap.hasError) {
            return Center(
              child: Text('Texte indisponible. Vérifiez votre connexion Internet.',
                  style: _latin.copyWith(color: Colors.red.shade700)),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final texts = snap.data!;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
            itemCount: texts.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_legend)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TajwidLegend(
                          codes: const ['n', 'p', 'o', 'm', 'g', 'f', 'c', 'w', 'i', 'a', 'u', 'q', 'h']),
                    ),
                  if (surah.number != 1 && surah.number != 9)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 22)),
                    ),
                ]);
              }
              final ayah = i;
              final playing = audio.clipId == _id(ayah) && audio.isPlaying;
              return InkWell(
                onLongPress: () => _listen(ayah),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 6, 4, 2),
                  decoration: BoxDecoration(
                    color: playing ? const Color(0xFFFBF1D6) : P.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: P.goldLine, width: 0.8),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TajwidText(
                      segments: parseTajwid(texts[ayah - 1],
                          stripBasmala: ayah == 1 && surah.number != 1 && surah.number != 9),
                      suffix: arabicDigits(ayah),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: playing ? 'Arrêter' : 'Écouter ce verset',
                        icon: _busyAyah == ayah
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: tajwidRed))
                            : Icon(
                                playing ? Icons.stop_circle_outlined : Icons.play_circle_outline_rounded,
                                color: tajwidRed),
                        onPressed: _busyAyah != null ? null : () => _listen(ayah),
                      ),
                    ),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
