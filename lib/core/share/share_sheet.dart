import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../injection_container.dart';
import 'share_card.dart';
import 'share_content.dart';
import 'video_share.dart';

const _green = Color(0xFF006437);
const _ink = Color(0xFF1E2A24);
const _muted = Color(0xFF5F5A50);
const _red = Color(0xFFC62828);
const _latin = TextStyle(fontFamily: 'Roboto');

enum _Mode { text, image, video }

/// Feuille de partage : texte, image (choix du modèle) ou vidéo (image + la
/// récitation, ou la voix de l'utilisateur). Signature eKitabay toujours ajoutée.
Future<void> showShareSheet(BuildContext context, ShareContent content) async {
  await precacheImage(const AssetImage('assets/branding/ekitabay_logo_1024.png'), context);
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFFBF8F1),
    showDragHandle: true,
    builder: (_) => _ShareSheet(content: content),
  );
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.content});
  final ShareContent content;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _cardKey = GlobalKey();
  _Mode _mode = _Mode.image;
  late ShareTemplate _template = ShareTemplate.forContent(widget.content).first;
  late bool _withTranslation = widget.content.translation.isNotEmpty;
  bool _fits = true;
  String? _busy; // étape en cours (texte affiché sur le bouton)

  // Écran de la vidéo en cours de capture (arabe seul, puis traduction seule).
  ShareContent? _slide;
  bool _slideTr = true;

  // --- vidéo ---
  late bool _reciterVoice = widget.content.serial != null; // sinon : ma voix
  final _voice = VoiceRecorder();
  File? _voiceFile;

  ShareContent get c => widget.content;

  @override
  void dispose() {
    _voice.cancel();
    if (_playing) sl<MushafAudioProvider>().stop();
    super.dispose();
  }

  String get _slug => c.refShort.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').toLowerCase();

  Future<File> _capture({String suffix = ''}) async {
    final boundary = _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1 / ShareCard.u);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ekitabay-$_slug$suffix.png');
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    return file;
  }

  /// La vidéo avec traduction montre deux écrans, chacun en grand : le verset
  /// arabe pendant la récitation, puis la traduction. Réduit par le statut
  /// WhatsApp (640 px de haut), un texte en grand reste lisible.
  bool get _twoSlides => _withTranslation && c.translation.isNotEmpty && c.arabic.isNotEmpty;

  ShareContent _part({required bool arabic}) => ShareContent(
        kind: c.kind,
        label: c.label,
        arabic: arabic ? c.arabic : '',
        translation: arabic ? '' : c.translation,
        refShort: c.refShort,
        refLong: c.refLong,
        serial: c.serial,
        surahNumber: c.surahNumber,
        ayah: c.ayah,
        surahName: c.surahName,
        surahArabic: c.surahArabic,
      );

  /// Dessine [content] dans la carte, puis la capture.
  Future<File> _captureSlide(ShareContent content, bool translation, String suffix) async {
    setState(() {
      _slide = content;
      _slideTr = translation;
    });
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    return _capture(suffix: suffix);
  }

  Future<void> _share() async {
    if (_mode == _Mode.text) {
      await SharePlus.instance.share(ShareParams(text: c.asText(withTranslation: _withTranslation), subject: c.refShort));
      if (mounted) Navigator.pop(context);
      return;
    }
    try {
      setState(() => _busy = 'Création de l\'image…');
      final image = await _capture();
      File file = image;
      var mime = 'image/png';
      if (_mode == _Mode.video) {
        String audio;
        var start = 0, end = 0;
        if (_reciterVoice) {
          setState(() => _busy = 'Préparation de la récitation…');
          final (path, s, e) = await verseAudio(c.serial!, onProgress: (r, t) {
            if (mounted && t > 0) setState(() => _busy = 'Téléchargement de la sourate… ${(r * 100 / t).round()} %');
          });
          audio = path;
          start = s;
          end = e;
        } else {
          audio = _voiceFile!.path;
        }
        setState(() => _busy = 'Création de la vidéo…');
        final images = <String>[image.path];
        var tailMs = 0;
        if (_twoSlides) {
          try {
            images
              ..clear()
              ..add((await _captureSlide(_part(arabic: true), false, '-ar')).path)
              ..add((await _captureSlide(_part(arabic: false), true, '-tr')).path);
          } finally {
            if (mounted) setState(() => _slide = null);
          }
          // Temps de lecture de la traduction : environ 0,4 s par mot.
          final words = c.translation.trim().split(RegExp(r'\s+')).length;
          tailMs = (words * 400).clamp(4000, 15000);
        }
        file = await VideoMaker.make(
            imagePaths: images, audioPath: audio, startMs: start, endMs: end, tailMs: tailMs, name: 'ekitabay-$_slug');
        mime = 'video/mp4';
      }
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: mime)],
        text: 'Partagé avec eKitabay · $kAppTagline\n$kAppLink',
        subject: c.refShort,
      ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Partage : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                _mode == _Mode.video ? 'Création de la vidéo impossible : $e' : 'Création de l\'image impossible.',
                style: _latin)));
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  // --- enregistrement de la voix ---

  Future<void> _toggleRecord() async {
    if (_voice.isRecording) {
      final f = await _voice.stop();
      setState(() => _voiceFile = f);
      if (f == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enregistrement trop court.', style: _latin)));
      }
      return;
    }
    await sl<MushafAudioProvider>().stop(); // pas de récitateur entendu par le micro
    final ok = await _voice.start(() {
      if (mounted) setState(() {});
    });
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('L\'accès au micro est nécessaire pour enregistrer votre voix.', style: _latin)));
    }
    setState(() => _voiceFile = null);
  }

  bool get _playing => sl<MushafAudioProvider>().clipId == 'ma-voix';

  /// Écoute de la récitation enregistrée (lecteur audio de l'application).
  Future<void> _togglePlay() async {
    final f = _voiceFile;
    if (f == null) return;
    final audio = sl<MushafAudioProvider>();
    if (_playing) {
      await audio.stop();
    } else {
      await audio.playClip(id: 'ma-voix', path: f.path, title: 'Ma récitation', artist: 'eKitabay');
    }
    if (mounted) setState(() {});
  }

  String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Widget _videoAudio() {
    final hasVerse = c.serial != null;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Son de la vidéo', style: _latin.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: _ink)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          if (hasVerse)
            ChoiceChip(
              avatar: Icon(Icons.record_voice_over_outlined, size: 18, color: _reciterVoice ? Colors.white : _green),
              label: Text(sl<MushafAudioProvider>().reciterName,
                  style: _latin.copyWith(fontSize: 13, color: _reciterVoice ? Colors.white : _ink)),
              selected: _reciterVoice,
              selectedColor: _green,
              showCheckmark: false,
              onSelected: (_) => setState(() => _reciterVoice = true),
            ),
          ChoiceChip(
            avatar: Icon(Icons.mic_rounded, size: 18, color: !_reciterVoice ? Colors.white : _green),
            label: Text('Ma voix', style: _latin.copyWith(fontSize: 13, color: !_reciterVoice ? Colors.white : _ink)),
            selected: !_reciterVoice,
            selectedColor: _green,
            showCheckmark: false,
            onSelected: (_) => setState(() => _reciterVoice = false),
          ),
        ]),
        if (!_reciterVoice) ...[
          const SizedBox(height: 10),
          Row(children: [
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: _voice.isRecording ? _red : _green, minimumSize: const Size(48, 48)),
              tooltip: _voice.isRecording ? 'Arrêter' : 'Enregistrer ma récitation',
              onPressed: _busy != null ? null : _toggleRecord,
              icon: Icon(_voice.isRecording ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _voice.isRecording
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Enregistrement… ${_fmt(_voice.duration)}', style: _latin.copyWith(fontSize: 13, color: _red)),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(value: math.min(1, _voice.level * 1.5), color: _red, minHeight: 5),
                    ])
                  : Text(
                      _voiceFile == null
                          ? 'Touchez le micro, récitez, puis touchez pour arrêter.'
                          : 'Votre récitation est prête. Écoutez-la ou recommencez.',
                      style: _latin.copyWith(fontSize: 12.5, color: _muted, height: 1.35)),
            ),
            if (_voiceFile != null && !_voice.isRecording)
              ListenableBuilder(
                listenable: sl<MushafAudioProvider>(),
                builder: (_, __) => IconButton(
                  tooltip: _playing ? 'Arrêter l\'écoute' : 'Écouter',
                  onPressed: _togglePlay,
                  icon: Icon(_playing ? Icons.stop_circle_outlined : Icons.play_circle_outline_rounded,
                      color: _green, size: 30),
                ),
              ),
          ]),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('La récitation du verset est ajoutée sous l\'image.',
                style: _latin.copyWith(fontSize: 12.5, color: _muted)),
          ),
      ]),
    );
  }

  bool get _canShare =>
      _busy == null && !(_mode == _Mode.video && !_reciterVoice && (_voiceFile == null || _voice.isRecording));

  @override
  Widget build(BuildContext context) {
    final templates = ShareTemplate.forContent(c);
    final screenH = MediaQuery.sizeOf(context).height;
    final visual = _mode != _Mode.text;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Partager · ${c.refShort}', style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 12),
          SegmentedButton<_Mode>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(selectedBackgroundColor: _green, selectedForegroundColor: Colors.white),
            segments: [
              const ButtonSegment(value: _Mode.text, icon: Icon(Icons.notes_rounded), label: Text('Texte', style: _latin)),
              const ButtonSegment(value: _Mode.image, icon: Icon(Icons.image_outlined), label: Text('Image', style: _latin)),
              if (VideoMaker.supported)
                const ButtonSegment(value: _Mode.video, icon: Icon(Icons.movie_outlined), label: Text('Vidéo', style: _latin)),
            ],
            selected: {_mode},
            onSelectionChanged: _busy != null ? null : (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 14),
          if (visual) ...[
            SizedBox(
              height: math.min(screenH * (_mode == _Mode.video ? 0.32 : 0.42), 380),
              child: FittedBox(
                child: DecoratedBox(
                  decoration: BoxDecoration(boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 3)),
                  ]),
                  child: RepaintBoundary(
                    key: _cardKey,
                    child: ShareCard(
                      content: _slide ?? c,
                      template: _template,
                      withTranslation: _slide != null ? _slideTr : _withTranslation,
                      onFit: (f) {
                        if (mounted && _slide == null && f != _fits) setState(() => _fits = f);
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final t in templates)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(t.label, style: _latin.copyWith(color: t == _template ? Colors.white : _ink, fontSize: 13)),
                      selected: t == _template,
                      selectedColor: _green,
                      showCheckmark: false,
                      onSelected: (_) => setState(() {
                        _template = t;
                        _fits = true;
                      }),
                    ),
                  ),
              ]),
            ),
            if (!_fits)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Texte très long : il a été réduit au maximum. Pour une image plus lisible, '
                  'choisissez « Statut (9:16) » ou retirez la traduction.',
                  style: _latin.copyWith(fontSize: 12.5, color: const Color(0xFF9A5B12), height: 1.35),
                ),
              ),
            if (_mode == _Mode.video) _videoAudio(),
            if (_mode == _Mode.video && _twoSlides)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'La vidéo montre le verset en arabe pendant la récitation, puis la traduction, '
                  'chacun en grand : lisible même dans un statut WhatsApp.',
                  style: _latin.copyWith(fontSize: 12, color: _muted, height: 1.35),
                ),
              ),
          ] else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Text(c.asText(withTranslation: _withTranslation),
                  maxLines: 14, overflow: TextOverflow.ellipsis, style: _latin.copyWith(fontSize: 13.5, color: _ink, height: 1.4)),
            ),
          if (c.translation.isNotEmpty)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _withTranslation,
              activeColor: _green,
              title: const Text('Avec la traduction', style: _latin),
              onChanged: (v) => setState(() {
                _withTranslation = v;
                _fits = true;
              }),
            ),
          Row(children: [
            const Icon(Icons.verified_outlined, size: 18, color: _muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text('La signature eKitabay (nom, logo et lien) est ajoutée.',
                  style: _latin.copyWith(fontSize: 12, color: _muted)),
            ),
          ]),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _green, minimumSize: const Size.fromHeight(50)),
            onPressed: _canShare ? _share : null,
            icon: _busy != null
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.share_rounded),
            label: Text(
              _busy ??
                  switch (_mode) {
                    _Mode.text => 'Partager le texte',
                    _Mode.image => 'Partager l\'image',
                    _Mode.video => 'Créer et partager la vidéo',
                  },
              style: _latin,
            ),
          ),
        ]),
      ),
    );
  }
}
