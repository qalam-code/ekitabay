import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../providers/mushaf_audio_provider.dart';
import 'player_options_sheet.dart';
import '../../../../core/theme/palette.dart';

/// Barre de lecture en bas du lecteur.
class MushafAudioBar extends StatelessWidget {
  const MushafAudioBar({super.key, required this.currentPage, this.footer, this.startSerial});

  /// Verset de départ choisi (début de la sourate ouverte), s'il est sur cette page.
  final int? startSerial;

  /// Page affichée : la lecture démarre au premier verset qui commence sur cette page.
  final int currentPage;

  /// Sous les commandes, dans la même carte (progression dans le Coran).
  final Widget? footer;

  int _firstSerialOnPage(MushafRepository repo) {
    final start = startSerial;
    if (start != null && repo.layout(currentPage).ayahs.any((a) => a.serial == start)) return start;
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
    const latin = TextStyle(fontFamily: 'Roboto');

    final serial = audio.currentSerial;
    final ref = serial == null ? null : repo.refOf(serial);
    final title = audio.isDownloading
        ? 'Téléchargement…'
        : ref == null
        ? 'Écouter cette page'
        : '${ref.surah.englishName} · verset ${ref.ayah}';
    String repeatInfo() {
      if (!audio.hasRange) return '';
      final a = repo.refOf(audio.rangeStart!).ayah;
      final b = repo.refOf(audio.rangeEnd!).ayah;
      final total = audio.rangeRepeat == 0 ? '∞' : '${audio.rangeRepeat}';
      return a == b
          ? 'Verset $a · lecture ${audio.rangeCount}/$total'
          : 'Plage $a–$b · passage ${audio.rangeCount}/$total';
    }
    final verseRepeat = audio.settings.verseRepeat;
    String mo(int b) => (b / (1024 * 1024)).toStringAsFixed(1);
    final subtitle = audio.isDownloading
        ? (audio.downloadTotal > 0
            ? '${mo(audio.downloadReceived)} / ${mo(audio.downloadTotal)} Mo · ${audio.reciterName}'
            : '${mo(audio.downloadReceived)} Mo · ${audio.reciterName}')
        : audio.errorMessage ??
        audio.warningMessage ??
        (audio.hasRange
            ? repeatInfo()
            : verseRepeat != 1
                ? 'Verset ×${verseRepeat == 0 ? '∞' : verseRepeat} · ${audio.reciterName}'
                : '${audio.reciterName} · ${audio.riwayaName}');

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Material(
          elevation: 6,
          color: P.card,
          shadowColor: Colors.black38,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: P.goldLine, width: 0.8),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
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
                        // un message d'erreur peut tenir sur deux lignes
                        maxLines: audio.errorMessage != null ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: latin.copyWith(
                            fontSize: 12,
                            color: audio.errorMessage != null
                                ? Colors.red.shade700
                                : audio.warningMessage != null
                                    ? Colors.orange.shade800
                                    : P.muted)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Réglages du lecteur',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => showPlayerOptionsSheet(
                  context,
                  ref: repo.refOf(audio.currentSerial ?? _firstSerialOnPage(repo)),
                ),
              ),
              // Sens arabe : « suivant » pointe vers la gauche.
              // Pendant le téléchargement, ces deux boutons sont inactifs :
              // on les retire pour laisser la place au titre et aux Mo.
              if (!audio.isDownloading)
              IconButton(
                tooltip: 'Verset suivant',
                onPressed: audio.hasSession ? audio.next : null,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              _PlayButton(
                audio: audio,
                color: const Color(0xFFC9A55C),
                onPressed: () {
                  if (audio.isDownloading) {
                    audio.cancelDownload(); // annule le téléchargement
                  } else if (audio.isPlaying) {
                    audio.pause();
                  } else if (audio.hasSession) {
                    audio.resume();
                  } else {
                    audio.playFrom(_firstSerialOnPage(repo));
                  }
                },
              ),
              if (!audio.isDownloading)
              IconButton(
                tooltip: 'Verset précédent',
                onPressed: audio.hasSession ? audio.previous : null,
                icon: const Icon(Icons.skip_next_rounded),
              ),
              if (audio.hasRange)
                IconButton(
                  tooltip: 'Arrêter la répétition',
                  onPressed: audio.cancelRange,
                  icon: const Icon(Icons.repeat_on_rounded, color: Color(0xFF006437)),
                ),
              IconButton(
                tooltip: 'Arrêter',
                onPressed: audio.isDownloading
                    ? audio.cancelDownload
                    : audio.hasSession || audio.isLoading
                        ? audio.stop
                        : null,
                icon: const Icon(Icons.stop_rounded),
              ),
            ],
          ),
        ),
          if (footer != null) footer!,
          ]),
        ),
      ),
    );
  }
}

/// Bouton lecture entouré d'un anneau qui montre la progression du
/// téléchargement de la sourate (ou un anneau animé pendant le chargement).
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.audio,
    required this.color,
    required this.onPressed,
  });

  final MushafAudioProvider audio;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final downloading = audio.isDownloading;
    final busy = downloading || audio.isLoading;
    final double? progress = downloading && audio.downloadTotal > 0
        ? (audio.downloadReceived / audio.downloadTotal).clamp(0.0, 1.0)
        : null;

    final IconData icon = downloading
        ? Icons.close_rounded
        : audio.isPlaying
            ? Icons.pause_rounded
            : Icons.play_arrow_rounded;
    final String tooltip = downloading
        ? 'Annuler le téléchargement'
        : audio.isPlaying
            ? 'Pause'
            : 'Lecture';

    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (busy)
            SizedBox(
              width: 50,
              height: 50,
              child: TweenAnimationBuilder<double>(
                // anime en douceur entre deux paliers de progression
                tween: Tween(end: progress ?? 0),
                duration: const Duration(milliseconds: 250),
                builder: (_, value, __) => CircularProgressIndicator(
                  value: progress == null ? null : value,
                  strokeWidth: 3,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
              ),
            ),
          SizedBox(
            width: 40,
            height: 40,
            child: IconButton.filled(
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                backgroundColor: downloading ? color.withValues(alpha: 0.85) : color,
              ),
              tooltip: tooltip,
              onPressed: audio.isLoading && !downloading ? null : onPressed,
              icon: Icon(icon, size: downloading ? 20 : 24, color: const Color(0xFF0B3B26)),
            ),
          ),
        ],
      ),
    );
  }
}
