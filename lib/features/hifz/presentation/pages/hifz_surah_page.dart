import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../hadith/presentation/widgets/masked_text.dart';
import '../../../mushaf/data/juz.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../hifz_provider.dart';
import 'hifz_quiz_page.dart';
import 'hifz_recite_page.dart';
import '../../../../core/resume/resume_service.dart';
import '../../../../core/theme/palette.dart';

Color get _violet => P.tone(const Color(0xFF4B3B8F));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');
TextStyle get _quran => TextStyle(fontFamily: 'UthmanicHafs', fontSize: 25, height: 1.9, color: P.arabic);

/// Apprendre une sourate : masquage progressif des mots, écoute répétée
/// de chaque verset (récitateur choisi dans les paramètres) et statut par verset.
class HifzSurahPage extends StatefulWidget {
  const HifzSurahPage({super.key, required this.surahNumber});
  final int surahNumber;

  @override
  State<HifzSurahPage> createState() => _HifzSurahPageState();
}

class _HifzSurahPageState extends State<HifzSurahPage> {
  int _level = 0;
  int _repeat = 3;
  late final _audio = sl<MushafAudioProvider>();

  @override
  void dispose() {
    // En quittant la page, on arrête l'écoute lancée ici.
    if (_audio.hasSession || _audio.isDownloading) _audio.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ResumeMarker(kind: 'hifz_surah', args: {'surah': widget.surahNumber}, child: Builder(builder: _resumable));

  Widget _resumable(BuildContext context) {
    final h = context.watch<HifzProvider>();
    final audio = context.watch<MushafAudioProvider>();
    final surah = sl<MushafRepository>().surahs[widget.surahNumber - 1];
    final serials = [for (var i = 0; i < surah.ayahCount; i++) surah.firstSerial + i];

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF4B3B8F)),
        foregroundColor: P.onBar, // titre, retour et menu ⋮ lisibles sur fond clair
        surfaceTintColor: Colors.transparent,
        title: Text('${surah.number}. ${surah.englishName}', style: _latin.copyWith(color: P.onBar)),
        actions: [
          if (h.isReady && surah.ayahCount >= 3)
            IconButton(
              tooltip: 'Quiz de mémorisation',
              icon: const Icon(Icons.quiz_outlined),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => HifzQuizPage(surah: surah))),
            ),
          if (audio.hasSession || audio.isDownloading)
            IconButton(
              tooltip: 'Arrêter l\'écoute',
              icon: const Icon(Icons.stop_circle_outlined),
              onPressed: audio.stop,
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'all':
                  _audio.playRange(serials.first, serials.last, repeat: 1);
                case 'quiz':
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => HifzQuizPage(surah: surah)));
                case 'level':
                  pickValidationLevel(context);
                case 'latin':
                  h.setLatin(!h.showLatin).then((ok) {
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Téléchargement de la translittération impossible. Vérifiez la connexion.',
                              style: _latin)));
                    }
                  });
                case 'group':
                  pickAyahRange(context, surah).then((r) {
                    if (r == null || !context.mounted) return;
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => HifzRecitePage(surah: surah, ayah: r.$1, lastAyah: r.$2)));
                  });
                case 'done':
                  h.setStatuses(serials, HifzStatus.memorized);
                case 'reset':
                  h.setStatuses(serials, HifzStatus.fresh);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'all', child: Text('Écouter toute la sourate', style: _latin)),
              const PopupMenuItem(value: 'group', child: Text('Réciter un groupe de versets (IA)', style: _latin)),
              if (h.isReady && surah.ayahCount >= 3)
                const PopupMenuItem(value: 'quiz', child: Text('Quiz de mémorisation', style: _latin)),
              const PopupMenuItem(value: 'level', child: Text('Niveau de validation…', style: _latin)),
              PopupMenuItem(
                value: 'latin',
                child: Text(h.showLatin ? 'Afficher le texte arabe' : 'Afficher la translittération',
                    style: _latin),
              ),
              // Avec la validation par récitation, pas de « tout cocher » sans réciter.
              if (h.validationLevel == 0)
                const PopupMenuItem(value: 'done', child: Text('Tout marquer « mémorisé »', style: _latin)),
              const PopupMenuItem(value: 'reset', child: Text('Remettre à zéro', style: _latin)),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Row(children: [
              Text('Masquer', style: _latin.copyWith(fontSize: 13, color: _muted)),
              const SizedBox(width: 8),
              Expanded(
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('0', style: _latin)),
                    ButtonSegment(value: 1, label: Text('⅓', style: _latin)),
                    ButtonSegment(value: 2, label: Text('⅔', style: _latin)),
                    ButtonSegment(value: 3, label: Text('Tout', style: _latin)),
                  ],
                  selected: {_level},
                  onSelectionChanged: (s) => setState(() => _level = s.first),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(children: [
              // Le texte prend la place qui reste (retour à la ligne sur petit écran).
              Expanded(
                child: Text('Écouter chaque verset',
                    style: _latin.copyWith(fontSize: 13, color: _muted)),
              ),
              for (final n in const [1, 3, 5, 10])
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: ChoiceChip(
                    label: Text('×$n', style: _latin),
                    selected: _repeat == n,
                    onSelected: (_) => setState(() => _repeat = n),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                ),
            ]),
          ),
          if (audio.isDownloading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: LinearProgressIndicator(
                value: audio.downloadTotal > 0 ? audio.downloadReceived / audio.downloadTotal : null,
                color: _violet,
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
              itemCount: serials.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Récitez à voix haute, touchez un mot masqué pour le vérifier, '
                      'puis augmentez le masquage. Page ${sl<MushafRepository>().startPageOf(surah)} · Juz ${juzOfPage(sl<MushafRepository>().startPageOf(surah))}.',
                      style: _latin.copyWith(fontSize: 12, color: _muted),
                    ),
                  );
                }
                final serial = serials[i - 1];
                return _AyahCard(
                  ayah: i,
                  serial: serial,
                  level: _level,
                  playing: audio.currentSerial == serial && audio.hasSession,
                  onListen: () => _audio.playRange(serial, serial, repeat: _repeat),
                  onRecite: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => HifzRecitePage(surah: surah, ayah: i)),
                  ),
                  // « Mémorisé » se valide en récitant (selon le niveau choisi).
                  onValidate: h.validationLevel == 0 ? null : () => askValidation(context, surah, i),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AyahCard extends StatelessWidget {
  const _AyahCard({
    required this.ayah,
    required this.serial,
    required this.level,
    required this.playing,
    required this.onListen,
    required this.onRecite,
    this.onValidate,
  });

  final int ayah;
  final int serial;
  final int level;
  final bool playing;
  final VoidCallback onListen;

  /// Réciter ce verset de mémoire, vérifié par la reconnaissance vocale.
  final VoidCallback onRecite;

  /// Si non nul, « Mémorisé » ouvre la récitation de validation au lieu de
  /// cocher directement.
  final VoidCallback? onValidate;

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HifzProvider>();
    final status = h.statusOf(serial);

    Widget statusButton(HifzStatus s, IconData icon, String tip, Color color) {
      final on = status == s;
      return IconButton(
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, color: on ? color : P.muted.withValues(alpha: 0.5)),
        onPressed: () {
          if (s == HifzStatus.memorized && status != HifzStatus.memorized && onValidate != null) {
            onValidate!();
          } else {
            h.setStatus(serial, s);
          }
        },
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 4),
      decoration: BoxDecoration(
        color: playing ? const Color(0xFFFBF1D6) : P.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: status == HifzStatus.memorized
                ? const Color(0xFFB9DFC6)
                : P.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            // Translittération : le numéro reste hors du texte masquable.
            child: h.showLatin
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      margin: const EdgeInsets.only(top: 3),
                      constraints: const BoxConstraints(minWidth: 30),
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: _violet, width: 1.4),
                      ),
                      child: Text('$ayah',
                          style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: _violet)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: MaskedText(
                        text: h.latinOf(serial),
                        level: level,
                        textDirection: TextDirection.ltr,
                        style: _latin.copyWith(
                            fontSize: 17, height: 1.6, fontStyle: FontStyle.italic, color: P.arabic),
                      ),
                    ),
                  ])
                : MaskedText(
                    text: '${h.arabicOf(serial)} ${arabicDigits(ayah)}',
                    level: level,
                    style: _quran,
                  ),
          ),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFEDEAF7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Verset $ayah',
                  style: _latin.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: _violet)),
            ),
            IconButton(
              tooltip: 'Écouter ce verset',
              icon: Icon(playing ? Icons.graphic_eq_rounded : Icons.play_circle_outline_rounded,
                  color: _violet),
              onPressed: onListen,
            ),
            IconButton(
              tooltip: 'Réciter de mémoire (vérification vocale)',
              icon: Icon(Icons.mic_none_rounded, color: _violet),
              onPressed: onRecite,
            ),
            const Spacer(),
            statusButton(HifzStatus.fresh, Icons.circle_outlined, 'À apprendre', _ink),
            statusButton(HifzStatus.learning, Icons.timelapse_rounded, 'En cours',
                const Color(0xFFB88A2E)),
            statusButton(HifzStatus.memorized, Icons.check_circle_rounded, 'Mémorisé',
                const Color(0xFF2E8A5C)),
          ]),
        ],
      ),
    );
  }
}
