import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/models/mushaf_models.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf/presentation/pages/mushaf_reader_page.dart';
import '../../data/audio_download_manager.dart';
import '../providers/mushaf_audio_provider.dart';

/// Navigateur de l'application : la pastille est posée au-dessus de lui.
final appNavigatorKey = GlobalKey<NavigatorState>();

const _green = Color(0xFF0B3D2A);
const _gold = Color(0xFFC9A55C);
const _cream = Color(0xFFF3E3B5);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Ouvre la sourate dans le lecteur du Coran.
void openSurahInReader(MushafSurah s) {
  appNavigatorKey.currentState?.push(MaterialPageRoute(
      builder: (_) => MushafReaderPage(
            initialPage: sl<MushafRepository>().pageOf(s.firstSerial),
            startSerial: s.firstSerial,
          )));
}

/// Pastille de téléchargement visible sur tous les écrans : progression de
/// la sourate en cours, sourates en attente, « prête », ou échec.
/// Cachée quand le lecteur attend lui-même la sourate (sa barre l'affiche).
class DownloadPill extends StatelessWidget {
  const DownloadPill({super.key});

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AudioDownloadManager>();
    final audio = context.watch<MushafAudioProvider>();
    final job = d.current;

    Widget? pill;
    if (job != null && !audio.isDownloading) {
      String mo(int b) => (b / (1024 * 1024)).toStringAsFixed(1);
      pill = _shell(
        key: const ValueKey('dl'),
        dark: true,
        onTap: () => openSurahInReader(job.surah),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.download_rounded, color: _cream, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: job.surah.englishName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (d.waiting > 0)
                      TextSpan(text: ' · +${d.waiting} en attente', style: TextStyle(color: _cream.withValues(alpha: 0.75))),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _latin.copyWith(fontSize: 13.5, color: _cream),
                ),
                Text(
                  job.total > 0
                      ? '${mo(job.received)} / ${mo(job.total)} Mo · ${job.reciter.name}'
                      : 'Préparation · ${job.reciter.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _latin.copyWith(fontSize: 12, color: _cream.withValues(alpha: 0.8)),
                ),
              ]),
            ),
            _round(Icons.close_rounded, d.cancelCurrent, _cream),
          ]),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: job.progress,
              minHeight: 4,
              color: _gold,
              backgroundColor: _cream.withValues(alpha: 0.22),
            ),
          ),
        ]),
      );
    } else if (d.justDone != null) {
      final s = d.justDone!;
      pill = _shell(
        key: ValueKey('ok${s.number}'),
        dark: false,
        onTap: () {
          d.dismiss();
          openSurahInReader(s);
        },
        child: Row(children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF1D9E75), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text('${s.englishName} prête',
                style: _latin.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, color: _green)),
          ),
          Text('Écouter', style: _latin.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF9A7B3C))),
        ]),
      );
    } else if (d.error != null) {
      pill = _shell(
        key: const ValueKey('err'),
        dark: false,
        onTap: d.retry,
        child: Row(children: [
          Icon(Icons.error_outline_rounded, color: Colors.red.shade700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(d.error!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _latin.copyWith(fontSize: 12.5, color: const Color(0xFF3A2A2A))),
          ),
          Text('Réessayer', style: _latin.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: _green)),
          _round(Icons.close_rounded, d.dismiss, _green),
        ]),
      );
    }

    return Positioned(
      left: 12,
      right: 12,
      bottom: 12 + MediaQuery.of(context).viewPadding.bottom,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a), child: c),
        ),
        child: pill ?? const SizedBox.shrink(key: ValueKey('none')),
      ),
    );
  }

  Widget _shell({required Key key, required bool dark, required VoidCallback onTap, required Widget child}) =>
      Material(
        key: key,
        color: dark ? _green : Colors.white,
        elevation: 6,
        shadowColor: Colors.black38,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _gold, width: 0.8),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.fromLTRB(14, 10, 6, 10), child: child),
        ),
      );

  // Pas d'IconButton : sa bulle d'aide demande un Overlay, absent ici.
  Widget _round(IconData icon, VoidCallback onTap, Color color) => InkResponse(
        onTap: onTap,
        radius: 22,
        child: Padding(padding: const EdgeInsets.all(8), child: Icon(icon, color: color, size: 20)),
      );
}
