import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../providers/mushaf_audio_provider.dart';

/// Barre de lecture en bas du lecteur.
class MushafAudioBar extends StatelessWidget {
  const MushafAudioBar({super.key, required this.currentPage});

  /// Page affichée : la lecture démarre au premier verset qui commence sur cette page.
  final int currentPage;

  int _firstSerialOnPage(MushafRepository repo) {
    final ayahs = repo.layout(currentPage).ayahs;
    for (final a in ayahs) {
      if (repo.pageOf(a.serial) == currentPage) return a.serial;
    }
    return ayahs.isEmpty ? 1 : ayahs.first.serial;
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<MushafAudioProvider>();
    final repo = sl<MushafRepository>();
    const green = Color(0xFF006437);
    const latin = TextStyle(fontFamily: 'Roboto');

    final serial = audio.currentSerial;
    final ref = serial == null ? null : repo.refOf(serial);
    final title = ref == null
        ? 'Écouter cette page'
        : '${ref.surah.englishName} · verset ${ref.ayah}';
    final subtitle = audio.errorMessage ?? '${audio.reciterName} · ${audio.riwayaName}';

    return Material(
      elevation: 8,
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: latin.copyWith(fontWeight: FontWeight.w600)),
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: latin.copyWith(
                            fontSize: 12,
                            color: audio.errorMessage != null
                                ? Colors.red.shade700
                                : Colors.black54)),
                  ],
                ),
              ),
              // Sens arabe : « suivant » pointe vers la gauche.
              IconButton(
                tooltip: 'Verset suivant',
                onPressed: audio.hasSession ? audio.next : null,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              SizedBox(
                width: 48,
                height: 48,
                child: audio.isLoading
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: green),
                        tooltip: audio.isPlaying ? 'Pause' : 'Lecture',
                        onPressed: () {
                          if (audio.isPlaying) {
                            audio.pause();
                          } else if (audio.hasSession) {
                            audio.resume();
                          } else {
                            audio.playFrom(_firstSerialOnPage(repo));
                          }
                        },
                        icon: Icon(audio.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded),
                      ),
              ),
              IconButton(
                tooltip: 'Verset précédent',
                onPressed: audio.hasSession ? audio.previous : null,
                icon: const Icon(Icons.skip_next_rounded),
              ),
              IconButton(
                tooltip: 'Arrêter',
                onPressed: audio.hasSession ? audio.stop : null,
                icon: const Icon(Icons.stop_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
