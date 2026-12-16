import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/errors/user_message.dart';
import '../../core/share/share_builders.dart';
import '../../core/share/share_sheet.dart';
import '../../core/theme/palette.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../injection_container.dart';
import '../mushaf/data/mushaf_repository.dart';
import '../mushaf/data/quranenc_repository.dart';
import '../mushaf/presentation/pages/mushaf_reader_page.dart';
import '../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../tafsir/presentation/pages/tafsir_page.dart';
import '../tafsir/presentation/tafsir_provider.dart';
import '../translation/presentation/providers/translation_provider.dart';

const _green = Color(0xFF006437);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Le verset du jour en page, comme le hadith du jour : texte arabe,
/// traduction, écoute, explication abrégée (QuranEnc), tafsir complet
/// et partage.
class VerseOfDayPage extends StatefulWidget {
  const VerseOfDayPage({super.key, required this.serial});
  final int serial;

  @override
  State<VerseOfDayPage> createState() => _VerseOfDayPageState();
}

class _VerseOfDayPageState extends State<VerseOfDayPage> {
  late final _audio = sl<MushafAudioProvider>();
  late final _ref = sl<MushafRepository>().refOf(widget.serial);
  late Future<MukhtasarVerse?> _explanation = _load();
  bool _startedHere = false;

  Future<MukhtasarVerse?> _load() async {
    final list = await QuranEncRepository.instance.surah(_ref.surah.number);
    for (final v in list) {
      if (v.ayah == _ref.ayah) return v;
    }
    return null;
  }

  @override
  void dispose() {
    // On arrête l'écoute lancée depuis cette page en la quittant.
    if (_startedHere && _audio.currentSerial == widget.serial) _audio.stop();
    super.dispose();
  }

  void _listen() {
    _startedHere = true;
    _audio.playRange(widget.serial, widget.serial, repeat: 1);
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<TranslationProvider>();
    final audio = context.watch<MushafAudioProvider>();
    final arabic = tr.hasArabic ? tr.arabicOf(widget.serial) : '';
    final french = tr.showTranslation ? tr.translationOf(widget.serial) : '';
    final s = _ref.surah;
    final mine = audio.currentSerial == widget.serial;
    final playing = mine && audio.isPlaying;
    final busy = (mine && audio.isLoading) || audio.isDownloading;
    final body = _latin.copyWith(fontSize: 15.5, height: 1.6, color: P.ink);

    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(title, padding: const EdgeInsets.only(bottom: 10)),
            child,
          ]),
        );

    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Verset du jour', color: _green, actions: [
        IconButton(
          tooltip: 'Partager',
          icon: const Icon(Icons.share_rounded),
          onPressed: () => showShareSheet(
              context, verseShareContent(_ref, arabic: arabic, translation: french, label: 'Verset du jour')),
        ),
      ]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          PremiumHero(
            color: _green,
            medal: '${_ref.ayah}',
            kicker: 'Verset du jour',
            title: 'Sourate ${s.englishName} · ${s.number}:${_ref.ayah}',
            arabic: s.name,
            overlap: 36,
          ),
          OverlapCard(
            overlap: 36,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (arabic.isNotEmpty) ...[
                SelectableText(arabic,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 26, height: 2.0, color: P.arabic)),
                const SizedBox(height: 10),
                const Center(child: Ornament()),
                const SizedBox(height: 10),
              ],
              if (french.isNotEmpty) SelectableText(french, textAlign: TextAlign.center, style: body),
              if (arabic.isEmpty && french.isEmpty)
                Text('Téléchargez le texte arabe ou une traduction dans les paramètres pour lire le verset ici.',
                    textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 13.5, color: P.muted)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: GoldButton(
                    icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    label: busy
                        ? 'Chargement…'
                        : playing
                            ? 'Pause'
                            : 'Écouter',
                    arrow: false,
                    onTap: busy
                        ? null
                        : playing
                            ? audio.pause
                            : _listen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => MushafReaderPage(
                                initialPage: sl<MushafRepository>().pageOf(widget.serial),
                                focusSerial: widget.serial))),
                    icon: const Icon(Icons.menu_book_rounded),
                    label: const Text('Mushaf', style: _latin),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Text('Récitation : ${audio.reciterName}',
                  textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 12, color: P.muted)),
            ]),
          ),
          Transform.translate(
            offset: const Offset(0, -20),
            child: section(
              'EXPLICATION ABRÉGÉE',
              FutureBuilder<MukhtasarVerse?>(
                future: _explanation,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                        padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
                  }
                  if (snap.hasError) {
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(userMessage(snap.error!), style: _latin.copyWith(fontSize: 13.5, color: P.muted)),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _explanation = _load()),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Réessayer', style: _latin),
                      ),
                    ]);
                  }
                  final v = snap.data;
                  if (v == null || v.explanation.isEmpty) {
                    return Text('Pas d\'explication disponible pour ce verset.',
                        style: _latin.copyWith(fontSize: 13.5, color: P.muted));
                  }
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SelectableText(v.explanation, style: body),
                    if (v.footnotes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SelectableText(v.footnotes, style: _latin.copyWith(fontSize: 13, height: 1.5, color: P.muted)),
                    ],
                    const SizedBox(height: 8),
                    Text('Source : ${QuranEncRepository.sourceLabel}. Contenu repris sans modification.',
                        style: _latin.copyWith(fontSize: 11.5, color: P.muted)),
                  ]);
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => TafsirPage(serial: widget.serial))),
              icon: const Icon(Icons.auto_stories_rounded),
              label: Text('Tafsir complet · ${context.watch<TafsirProvider>().edition.name}',
                  style: _latin, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    );
  }
}
