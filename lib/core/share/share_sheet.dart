import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../features/mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../injection_container.dart';
import 'share_card.dart';
import 'share_content.dart';
import 'video_share.dart';
import '../../core/theme/palette.dart';

Color get _green => P.tone(const Color(0xFF006437));
Color get _ink => P.ink;
Color get _muted => P.muted;
Color get _red => P.tone(const Color(0xFFC62828));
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
    backgroundColor: P.bg,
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
  static const _system = MethodChannel('ekitabay/system');
  final _cardKey = GlobalKey();
  _Mode _mode = _Mode.image;
  late ShareTemplate _template = ShareTemplate.forContent(widget.content).first;
  /// Une seule langue par partage, la traduction par défaut : plus lisible
  /// en statut WhatsApp. false : le texte arabe seul.
  late bool _withTranslation = widget.content.translation.isNotEmpty;
  bool get _withArabic => !_withTranslation;
  bool _fits = true;
  String? _busy; // étape en cours (texte affiché sur le bouton)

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

  Future<File> _capture() async {
    final boundary = _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // Vidéo : 1080 px de large. Image : au plus 1 600 px sur le grand côté
    // (900 × 1600 pour le format Statut), la taille que vise WhatsApp : il
    // n'a plus à la réduire, le texte reste net.
    final longSide = math.max(_template.width, _template.height);
    final ratio = _mode == _Mode.video
        ? 1 / ShareCard.u
        : math.min(1.0, 1600 / longSide) / ShareCard.u;
    final image = await boundary.toImage(pixelRatio: ratio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/ekitabay-$_slug.png');
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    return file;
  }

  Future<void> _share() async {
    if (_mode == _Mode.text) {
      await SharePlus.instance.share(ShareParams(text: c.asText(withTranslation: _withTranslation, withArabic: _withArabic), subject: c.refShort));
      if (mounted) Navigator.pop(context);
      return;
    }
    try {
      setState(() => _busy = 'Création de l\'image…');
      final image = await _capture();
      File file = image;
      var mime = 'image/png';
      if (_mode == _Mode.image && Platform.isAndroid) {
        // JPEG de haute qualité : recompressé bien moins fort par WhatsApp.
        try {
          final jpg = '${image.path.substring(0, image.path.length - 4)}.jpg';
          await _system.invokeMethod<String>('toJpeg', {'src': image.path, 'out': jpg, 'quality': 92});
          file = File(jpg);
          mime = 'image/jpeg';
        } catch (_) {/* on garde le PNG */}
      }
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
        file = await VideoMaker.make(imagePath: image.path, audioPath: audio, startMs: start, endMs: end, name: 'ekitabay-$_slug');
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
      decoration: BoxDecoration(color: P.card, borderRadius: BorderRadius.circular(14)),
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
                      content: c,
                      template: _template,
                      withTranslation: _withTranslation,
                      withArabic: _withArabic,
                      onFit: (f) {
                        if (mounted && f != _fits) setState(() => _fits = f);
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
          ] else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: P.card, borderRadius: BorderRadius.circular(14)),
              child: Text(c.asText(withTranslation: _withTranslation, withArabic: _withArabic),
                  maxLines: 14, overflow: TextOverflow.ellipsis, style: _latin.copyWith(fontSize: 13.5, color: _ink, height: 1.4)),
            ),
          if (c.translation.isNotEmpty && c.arabic.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Texte partagé', style: _latin.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: _ink)),
            const SizedBox(height: 6),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(selectedBackgroundColor: _green, selectedForegroundColor: Colors.white),
              segments: const [
                ButtonSegment(value: true, icon: Icon(Icons.translate_rounded), label: Text('Traduction', style: _latin)),
                ButtonSegment(value: false, label: Text('Arabe', style: _latin)),
              ],
              selected: {_withTranslation},
              onSelectionChanged: (s) => setState(() {
                _withTranslation = s.first;
                _fits = true;
              }),
            ),
            const SizedBox(height: 10),
          ],
          Row(children: [
            Icon(Icons.verified_outlined, size: 18, color: _muted),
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
