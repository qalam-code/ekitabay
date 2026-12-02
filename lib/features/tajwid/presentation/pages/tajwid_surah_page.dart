import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/juz.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/tajwid_rules.dart';
import '../tajwid_provider.dart';
import '../widgets/tajwid_text.dart';
import 'tajwid_home_page.dart' show tajwidRed;

const _paper = Color(0xFFFBF8F1);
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

  @override
  void dispose() {
    if (_audio.hasSession || _audio.isDownloading) _audio.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surah = sl<MushafRepository>().surahs[widget.surahNumber - 1];
    final audio = context.watch<MushafAudioProvider>();

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        title: Text('${surah.number}. ${surah.englishName}', style: _latin),
        actions: [
          IconButton(
            tooltip: 'Légende des couleurs',
            icon: Icon(_legend ? Icons.palette : Icons.palette_outlined),
            onPressed: () => setState(() => _legend = !_legend),
          ),
          if (audio.hasSession || audio.isDownloading)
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
              final serial = surah.firstSerial + ayah - 1;
              final playing = audio.hasSession && audio.currentSerial == serial;
              return InkWell(
                onLongPress: () => audio.playRange(serial, serial, repeat: 1),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 6, 4, 2),
                  decoration: BoxDecoration(
                    color: playing ? const Color(0xFFFBF1D6) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFECE6D8)),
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
                        tooltip: 'Écouter ce verset',
                        icon: Icon(
                            playing ? Icons.graphic_eq_rounded : Icons.play_circle_outline_rounded,
                            color: tajwidRed),
                        onPressed: () => audio.playRange(serial, serial, repeat: 1),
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
