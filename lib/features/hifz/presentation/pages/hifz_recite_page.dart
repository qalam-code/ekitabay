import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:whisper_cpp_flutter_plus/whisper_cpp_flutter_plus.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/juz.dart';
import '../../../mushaf/data/models/mushaf_models.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/recitation_matcher.dart';
import '../../data/recitation_model_repository.dart';
import '../hifz_provider.dart';

const _violet = Color(0xFF4B3B8F);
const _paper = Color(0xFFFBF8F1);
const _ink = Color(0xFF1E2A24);
const _muted = Color(0xFF5B6660);
const _line = Color(0xFFECE6D8);
const _latin = TextStyle(fontFamily: 'Roboto');
const _good = Color(0xFF2E8A5C);
const _close = Color(0xFFC08A1E);
const _bad = Color(0xFFC62828);

enum _Phase { checking, needModel, downloading, loading, ready, listening, analysing, result, error }

/// Réciter de mémoire : l'application écoute la récitation d'un verset,
/// la reconnaît (IA Tarteel, sur le téléphone, hors ligne) et la compare au
/// texte mot par mot. Les mots restent masqués et apparaissent quand ils
/// sont récités ; à la fin, chaque mot est juste, approximatif ou à revoir.
class HifzRecitePage extends StatefulWidget {
  const HifzRecitePage({super.key, required this.surah, required this.ayah});

  final MushafSurah surah;
  final int ayah;

  @override
  State<HifzRecitePage> createState() => _HifzRecitePageState();
}

class _HifzRecitePageState extends State<HifzRecitePage> {
  final _models = sl<RecitationModelRepository>();

  _Phase _phase = _Phase.checking;
  String? _message;
  late int _ayah = widget.ayah;
  late RecitationMatcher _matcher;
  List<WordVerdict> _verdicts = const [];
  bool _showText = false;

  // téléchargement du modèle
  int _received = 0;
  int _total = 0;
  bool _cancelDownload = false;

  WhisperEngine? _engine;
  WhisperTask? _job;
  // aperçu pendant la récitation (analyse rapide répétée)
  WhisperTask? _preview;
  bool _previewBusy = false;
  int _pcmSamples = 0;
  int _previewedSamples = 0;
  int _previewMs = 0; // durée de la dernière analyse rapide
  int _anchor = 0; // début (en échantillons) de la fenêtre analysée en direct
  int _anchorWord = 0; // mot du verset prononcé au début de cette fenêtre
  bool _stopping = false;

  // micro et diagnostic : niveau sonore, texte entendu, durée analysée
  WhisperRecorder? _recorder;
  StreamSubscription<RecordingChunk>? _levelSub;
  double _level = 0;
  double _peak = 0;
  DateTime? _startedAt;
  String _heard = '';
  Duration _analysed = Duration.zero;

  // enregistrement complet du verset, analysé en une fois à la fin
  final List<Float32List> _pcm = [];
  int _pcmRate = 16000;
  DateTime? _lastVoice;
  bool _spoke = false;
  int _progress = 0;

  int get _serial => widget.surah.firstSerial + _ayah - 1;

  @override
  void initState() {
    super.initState();
    _prepareVerse();
    _boot();
  }

  @override
  void dispose() {
    _cancelDownload = true;
    unawaited(_shutdown());
    super.dispose();
  }

  Future<void> _shutdown() async {
    await _levelSub?.cancel();
    _levelSub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}
    _recorder = null;
    try {
      _preview?.cancel();
    } catch (_) {}
    _preview = null;
    final job = _job;
    _job = null;
    if (job != null) {
      try {
        job.cancel();
      } catch (_) {}
    }
    try {
      _engine?.dispose();
    } catch (_) {}
    _engine = null;
  }

  /// Texte du verset (sans la basmala placée devant le 1er verset des sourates).
  void _prepareVerse() {
    var text = context.read<HifzProvider>().arabicOf(_serial);
    if (_ayah == 1 && widget.surah.number != 1 && text.startsWith('بِسْمِ')) {
      final words = text.split(' ');
      if (words.length > 4) text = words.skip(4).join(' ');
    }
    _matcher = RecitationMatcher(text);
    _verdicts = List.filled(_matcher.words.length, WordVerdict.pending);
  }

  Future<void> _boot() async {
    final installed = await _models.installed();
    if (!mounted) return;
    if (installed == null) {
      setState(() => _phase = _Phase.needModel);
      return;
    }
    await _loadEngine(installed.$2);
  }

  Future<void> _loadEngine(String path) async {
    setState(() => _phase = _Phase.loading);
    try {
      _engine = await WhisperEngine.load(path);
      if (!mounted) {
        _engine?.dispose();
        return;
      }
      setState(() => _phase = _Phase.ready);
    } catch (e) {
      debugPrint('Récitation : $e');
      if (!mounted) return;
      final size = await File(path).length().catchError((_) => 0);
      setState(() {
        _phase = _Phase.error;
        _message = 'Le modèle de reconnaissance n\'a pas pu être chargé. '
            'Supprimez-le (menu ⋮) puis téléchargez-le à nouveau.\n\n'
            'Détail technique : $e\n'
            'Fichier : ${(size / 1e6).toStringAsFixed(1)} Mo';
      });
    }
  }

  Future<void> _download(RecitationModel model) async {
    _cancelDownload = false;
    setState(() {
      _phase = _Phase.downloading;
      _received = 0;
      _total = model.sizeMb * 1000000;
    });
    try {
      final path = await _models.download(
        model,
        onProgress: (r, t) {
          if (mounted) {
            setState(() {
              _received = r;
              _total = t;
            });
          }
        },
        isCancelled: () => _cancelDownload,
      );
      if (mounted) await _loadEngine(path);
    } on RecitationModelCancelled {
      if (mounted) setState(() => _phase = _Phase.needModel);
    } catch (e) {
      if (!mounted) return;
      final s = '$e';
      setState(() {
        _phase = _Phase.needModel;
        _message = s.contains('CERT') || s.contains('Handshake')
            ? 'Connexion refusée : ce réseau intercepte les échanges sécurisés. '
                'Essayez un autre Wi-Fi ou les données mobiles.'
            : 'Téléchargement interrompu. Vérifiez votre connexion puis réessayez.';
      });
    }
  }

  Future<void> _start() async {
    final engine = _engine;
    if (engine == null) return;
    // La récitation d'un récitateur ne doit pas être entendue par le micro.
    await sl<MushafAudioProvider>().stop();
    HapticFeedback.mediumImpact();
    setState(() {
      _message = null;
      _stopping = false;
      _heard = '';
      _analysed = Duration.zero;
      _level = 0;
      _peak = 0;
      _progress = 0;
      _spoke = false;
      _lastVoice = null;
      _pcm.clear();
      _pcmSamples = 0;
      _previewedSamples = 0;
      _previewMs = 0;
      _anchor = 0;
      _anchorWord = 0;
      _verdicts = List.filled(_matcher.words.length, WordVerdict.pending);
      _phase = _Phase.listening;
    });
    final recorder = WhisperRecorder();
    try {
      if (!await recorder.requestPermission()) {
        throw const WhisperException('permission');
      }
      final audio = await recorder.start(sampleRate: 16000);
      _recorder = recorder;
      _startedAt = DateTime.now();
      _levelSub = audio.listen((chunk) {
        final x = chunk.samples;
        if (x.isEmpty || !mounted || _phase != _Phase.listening) return;
        _pcm.add(Float32List.fromList(x));
        _pcmSamples += x.length;
        _pcmRate = chunk.sampleRate;
        _maybePreview();
        var sum = 0.0;
        for (final v in x) {
          sum += v * v;
        }
        final level = (math.sqrt(sum / x.length) * 12).clamp(0.0, 1.0);
        final now = DateTime.now();
        // Voix : au-dessus du bruit de fond, relatif au plus fort entendu.
        if (level > math.max(0.06, _peak * 0.25)) {
          _lastVoice = now;
          if (level > 0.08) _spoke = true;
        }
        setState(() {
          _level = level;
          if (level > _peak) _peak = level;
          _analysed = now.difference(_startedAt!);
        });
        // Fin du verset : 2 s de silence après avoir récité, ou 90 s au plus.
        final silent = _spoke && _lastVoice != null && now.difference(_lastVoice!).inMilliseconds > 2000;
        if (silent || _analysed.inSeconds >= 90) unawaited(_stop());
      });
    } catch (e) {
      debugPrint('Récitation : $e');
      try {
        await recorder.stop();
      } catch (_) {}
      _recorder = null;
      await _levelSub?.cancel();
      _levelSub = null;
      if (!mounted) return;
      setState(() {
        _phase = _Phase.ready;
        _message = '$e'.contains('permission')
            ? 'L\'accès au micro est nécessaire pour écouter votre récitation. '
                'Autorisez-le dans les réglages du téléphone (Applications › eKitabay › Autorisations).'
            : 'Impossible de démarrer l\'écoute : $e';
      });
    }
  }

  /// Pendant la récitation : dès que l'IA est libre et qu'au moins 1,5 s
  /// nouvelle a été enregistrée, analyse rapide de tout ce qui a été récité
  /// pour dévoiler les mots reconnus. Le verdict final vient de l'analyse
  /// soignée, à la fin.
  void _maybePreview() {
    final engine = _engine;
    if (engine == null || _previewBusy || _stopping || _phase != _Phase.listening) return;
    if (_pcmRate != 16000 || _pcmSamples < 16000) return;
    if (_pcmSamples - _previewedSamples < 8000) return;
    _previewBusy = true;
    _previewedSamples = _pcmSamples;
    unawaited(_runPreview(engine));
  }

  Future<void> _runPreview(WhisperEngine engine) async {
    final t0 = DateTime.now();
    try {
      // La fenêtre analysée commence exactement au début du dernier mot
      // dévoilé (instant donné par l'IA elle-même), pas avant : l'analyse
      // reste courte et ne coupe jamais un mot. Tant qu'aucun repère n'est
      // connu, tout l'enregistrement est analysé.
      final total = _pcmSamples;
      final from = _anchor;
      final start = _anchorWord;
      final samples = _recording(from);
      final ctx = math.min(1500, (samples.length / 320).ceil() + 64);
      final prompt = start > 0
          ? _plain(_matcher.words.sublist(math.max(0, start - 8), start).join(' '))
          : _previousVerse();

      final job = engine.transcribe(
        samples,
        options: TranscribeOptions(
          language: 'ar',
          threads: 4,
          strategy: WhisperSamplingStrategy.greedy,
          greedyBestOf: 1,
          temperature: 0,
          temperatureIncrement: 0, // pas de nouvelles tentatives : vitesse
          audioContext: ctx, // fenêtre limitée à la durée analysée
          noContext: true,
          suppressNonSpeechTokens: true,
          noTimestamps: false,
          tokenTimestamps: true, // instant de chaque mot, pour le repère
          initialPrompt: prompt.isEmpty ? null : prompt,
        ),
      );
      _preview = job;
      final result = await job.result;
      final heard = result.text.trim();
      _previewMs = DateTime.now().difference(t0).inMilliseconds;
      if (!mounted || _stopping || _phase != _Phase.listening || heard.isEmpty) return;

      final sub = RecitationMatcher(_matcher.words.sublist(start).join(' '));
      final now = sub.match(heard, finished: false);
      final next = List<WordVerdict>.from(_verdicts);
      for (var k = 0; k < now.length && start + k < next.length; k++) {
        if (next[start + k] == WordVerdict.pending &&
            (now[k] == WordVerdict.correct || now[k] == WordVerdict.close)) {
          next[start + k] = WordVerdict.correct;
        }
      }
      // Pas de trou : un mot caché entre deux mots reconnus a forcément été
      // récité (l'IA l'a seulement mal saisi) ; le verdict final tranchera.
      var last = -1;
      for (var k = 0; k < next.length; k++) {
        if (next[k] != WordVerdict.pending) last = k;
      }
      for (var k = 0; k < last; k++) {
        if (next[k] == WordVerdict.pending) next[k] = WordVerdict.correct;
      }

      // Nouveau repère : début du dernier mot reconnu dans cette fenêtre.
      if (last > start) {
        final h = sub.heardIndex[last - start];
        final starts = _wordStarts(result);
        final words = heard.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
        if (h >= 0 && starts.length == words && h < starts.length) {
          final at = from + starts[h] * 16 - 4000; // ms → échantillons, −0,25 s
          if (at > _anchor && at < total) {
            _anchor = at;
            _anchorWord = last;
          }
        }
      }
      setState(() {
        _heard = heard;
        _verdicts = next;
      });
      if (_verdicts.every((v) => v == WordVerdict.correct)) unawaited(_stop());
    } catch (e) {
      debugPrint('Aperçu récitation : $e');
    } finally {
      _preview = null;
      _previewBusy = false;
      // L'audio arrivé pendant l'analyse peut être analysé tout de suite.
      _maybePreview();
    }
  }

  /// Début (en ms dans la fenêtre) de chaque mot du texte reconnu, d'après
  /// les instants des jetons : un jeton qui commence par une espace ouvre
  /// un nouveau mot.
  static List<int> _wordStarts(WhisperResult r) {
    final out = <int>[];
    for (final seg in r.segments) {
      var first = true;
      for (final t in seg.tokens) {
        final txt = t.text;
        if (txt.isEmpty || txt.startsWith('[') || txt.startsWith('<|')) continue;
        if (txt.trim().isEmpty) continue;
        if (first || txt.startsWith(' ')) out.add(t.start.inMilliseconds);
        first = false;
      }
    }
    return out;
  }

  static String _plain(String t) => t
      .replaceAll(RegExp(r'[ؐ-ًؚ-ٰٟۖ-ۭـ]'), '')
      .replaceAll('ٱ', 'ا')
      .trim();

  /// Texte du verset précédent, sans voyelles : donné à l'IA comme contexte
  /// (où en est la récitation), pas comme réponse attendue.
  String _previousVerse() {
    if (_ayah <= 1) return widget.surah.number == 9 ? '' : 'بسم الله الرحمن الرحيم';
    final prev = context.read<HifzProvider>().arabicOf(_serial - 1);
    return prev
        .replaceAll(RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
        .replaceAll('ٱ', 'ا')
        .trim();
  }

  /// Tout l'enregistrement, ramené à un volume normal (la voix trop faible
  /// est moins bien reconnue).
  Float32List _recording([int from = 0]) {
    var n = 0;
    for (final c in _pcm) {
      n += c.length;
    }
    from = math.min(math.max(from, 0), n);
    final out = Float32List(n - from);
    var pos = 0; // position dans l'enregistrement complet
    var o = 0;
    var peak = 0.0;
    for (final c in _pcm) {
      final end = pos + c.length;
      if (end > from) {
        final skip = math.max(0, from - pos);
        final part = skip == 0 ? c : Float32List.sublistView(c, skip);
        out.setAll(o, part);
        o += part.length;
        for (final v in part) {
          final a = v.abs();
          if (a > peak) peak = a;
        }
      }
      pos = end;
    }
    if (peak > 0.001 && peak < 0.7) {
      final gain = math.min(0.85 / peak, 8.0);
      for (var i = 0; i < out.length; i++) {
        out[i] *= gain;
      }
    }
    return out;
  }

  Future<void> _stop() async {
    if (_stopping || _phase != _Phase.listening) return;
    _stopping = true;
    HapticFeedback.lightImpact();
    setState(() {
      _phase = _Phase.analysing;
      _progress = 0;
    });
    await _levelSub?.cancel();
    _levelSub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}
    _recorder = null;

    // L'aperçu en cours doit libérer l'IA avant l'analyse finale.
    final preview = _preview;
    if (preview != null) {
      try {
        preview.cancel();
      } catch (_) {}
      try {
        await preview.result.timeout(const Duration(seconds: 15));
      } catch (_) {}
    }
    for (var i = 0; i < 50 && _previewBusy; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    final engine = _engine;
    final samples = _recording();
    if (engine == null || samples.length < 8000 || _pcmRate != 16000) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.ready;
        _message = samples.length < 8000
            ? 'Enregistrement trop court : touchez le micro, récitez le verset, puis attendez.'
            : 'Format audio inattendu ($_pcmRate Hz).';
      });
      return;
    }

    try {
      // Analyse soignée de tout le verset en une fois : recherche en faisceau
      // (plusieurs hypothèses comparées), verset précédent comme contexte.
      final prompt = _previousVerse();
      final job = engine.transcribe(
        samples,
        options: TranscribeOptions(
          language: 'ar',
          threads: 4,
          strategy: WhisperSamplingStrategy.beamSearch,
          beamSize: 5,
          temperature: 0,
          noContext: true,
          suppressNonSpeechTokens: true,
          noTimestamps: true,
          tokenTimestamps: false,
          initialPrompt: prompt.isEmpty ? null : prompt,
        ),
      );
      _job = job;
      final sub = job.progress.listen((p) {
        if (mounted) setState(() => _progress = p);
      });
      final result = await job.result;
      await sub.cancel();
      _job = null;
      if (!mounted) return;
      final heard = result.text.trim();
      setState(() {
        _heard = heard;
        _verdicts = _matcher.match(heard, finished: true);
        _phase = _Phase.result;
        _showText = true;
        if (heard.isEmpty) {
          _message = _peak < 0.05
              ? 'Le micro n\'a capté aucun son. Vérifiez qu\'aucune autre application '
                  'ne l\'utilise, puis réessayez.'
              : 'Le son a bien été capté, mais l\'IA n\'a reconnu aucun mot. '
                  'Récitez distinctement, près du téléphone, dans un endroit calme.';
        }
      });
    } catch (e) {
      debugPrint('Récitation : $e');
      if (mounted) {
        setState(() {
          _phase = _Phase.ready;
          _message = 'L\'analyse a échoué : $e';
        });
      }
    }
  }

  void _goTo(int ayah) {
    setState(() {
      _ayah = ayah;
      _prepareVerse();
      _message = null;
      _showText = false;
      _phase = _engine == null ? _phase : _Phase.ready;
    });
  }

  Future<void> _deleteModel() async {
    await _shutdown();
    await _models.delete();
    if (mounted) setState(() => _phase = _Phase.needModel);
  }

  @override
  Widget build(BuildContext context) {
    final hasNext = _ayah < widget.surah.ayahCount;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        title: Text('Réciter · ${widget.surah.englishName} ${widget.surah.number}:$_ayah',
            style: _latin.copyWith(fontSize: 16)),
        actions: [
          if (_phase == _Phase.ready || _phase == _Phase.result || _phase == _Phase.listening)
            IconButton(
              tooltip: _showText ? 'Masquer le texte' : 'Afficher le texte',
              icon: Icon(_showText ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: () => setState(() => _showText = !_showText),
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'delete') _deleteModel();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'delete',
                child: Text('Supprimer le modèle de reconnaissance', style: _latin),
              ),
            ],
          ),
        ],
      ),
      body: switch (_phase) {
        _Phase.checking || _Phase.loading => _centered(
            const CircularProgressIndicator(color: _violet),
            _phase == _Phase.loading ? 'Préparation de la reconnaissance…' : null,
          ),
        _Phase.needModel => _modelChoice(),
        _Phase.downloading => _downloading(),
        _Phase.error => _centered(const Icon(Icons.error_outline, color: _bad, size: 40), _message),
        _ => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              _verseView(),
              if (_phase == _Phase.listening || _phase == _Phase.analysing || _heard.isNotEmpty)
                _listeningInfo(),
              const SizedBox(height: 18),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_message!,
                      textAlign: TextAlign.center,
                      style: _latin.copyWith(fontSize: 13.5, color: _bad, height: 1.4)),
                ),
              if (_phase == _Phase.result) _resultCard(hasNext) else _micButton(),
            ],
          ),
      },
    );
  }

  Widget _centered(Widget icon, String? text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            icon,
            if (text != null) ...[
              const SizedBox(height: 12),
              Text(text,
                  textAlign: TextAlign.center,
                  style: _latin.copyWith(color: _muted, height: 1.4)),
            ],
          ]),
        ),
      );

  /// Les mots du verset : masqués tant qu'ils ne sont pas récités.
  Widget _verseView() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Directionality(
          textDirection: TextDirection.rtl,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var i = 0; i < _matcher.words.length; i++) _word(i),
              Text(arabicDigits(_ayah),
                  style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 24, color: _muted)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
          _legend(_good, 'Juste'),
          _legend(_close, 'Presque'),
          _legend(_bad, 'À revoir'),
        ]),
      ]),
    );
  }

  /// Ce que l'application capte et comprend : niveau du micro, durée déjà
  /// analysée par l'IA, et texte reconnu.
  Widget _listeningInfo() {
    final listening = _phase == _Phase.listening;
    final elapsed = _startedAt == null ? 0 : DateTime.now().difference(_startedAt!).inSeconds;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (listening) ...[
          Row(children: [
            Icon(Icons.graphic_eq_rounded, size: 18, color: _level > 0.05 ? _violet : Colors.black26),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: _level,
                  minHeight: 8,
                  color: _violet,
                  backgroundColor: const Color(0xFFE6E3EF),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            _peak < 0.05 && elapsed >= 3
                ? 'Le micro ne capte presque rien : parlez plus fort ou rapprochez-vous.'
                : 'Enregistrement : ${_analysed.inSeconds} s'
                    '${_previewMs > 0 ? ' · aperçu IA : ${(_previewMs / 1000).toStringAsFixed(1)} s' : ''}'
                    ' · s\'arrête seul après 2 s de silence',
            textAlign: TextAlign.center,
            style: _latin.copyWith(fontSize: 12, color: _muted),
          ),
        ],
        if (_heard.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Entendu :', style: _latin.copyWith(fontSize: 11.5, color: _muted)),
          Text(
            _heard,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 18, color: _muted, height: 1.6),
          ),
        ],
      ]),
    );
  }

  Widget _word(int i) {
    final v = i < _verdicts.length ? _verdicts[i] : WordVerdict.pending;
    final word = _matcher.words[i];
    final hidden = v == WordVerdict.pending && !_showText;
    final color = switch (v) {
      WordVerdict.correct => _good,
      WordVerdict.close => _close,
      WordVerdict.wrong => _bad,
      WordVerdict.pending => _ink,
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: hidden
            ? const Color(0xFFEDEAF7)
            : v == WordVerdict.pending
                ? Colors.transparent
                : color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        word,
        style: TextStyle(
          fontFamily: 'UthmanicHafs',
          fontSize: 26,
          height: 1.8,
          color: hidden ? Colors.transparent : color,
          decoration: v == WordVerdict.wrong ? TextDecoration.underline : null,
          decorationColor: _bad,
        ),
      ),
    );
  }

  Widget _legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text(label, style: _latin.copyWith(fontSize: 11.5, color: _muted)),
      ]);

  Widget _micButton() {
    final listening = _phase == _Phase.listening;
    final analysing = _phase == _Phase.analysing;
    return Column(children: [
      GestureDetector(
        onTap: analysing ? null : (listening ? _stop : _start),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: listening ? 96 : 84,
          height: listening ? 96 : 84,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: listening ? _bad : _violet,
            boxShadow: [
              BoxShadow(
                color: (listening ? _bad : _violet).withValues(alpha: 0.3),
                blurRadius: listening ? 24 : 10,
                spreadRadius: listening ? 4 : 0,
              ),
            ],
          ),
          child: analysing
              ? const Padding(
                  padding: EdgeInsets.all(28),
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                )
              : Icon(listening ? Icons.stop_rounded : Icons.mic_rounded,
                  color: Colors.white, size: 42),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        analysing
            ? 'Analyse de la récitation… $_progress %'
            : listening
                ? 'Récitez : les mots apparaissent au fil de la récitation\n(quelques secondes de décalage). Pause de 2 s ou touchez pour terminer.'
                : 'Touchez le micro puis récitez le verset de mémoire.',
        textAlign: TextAlign.center,
        style: _latin.copyWith(fontSize: 13.5, color: _muted, height: 1.4),
      ),
      const SizedBox(height: 14),
      Text(
        'La reconnaissance vérifie les mots, pas les règles de tajwid. '
        'Elle fonctionne sur le téléphone, sans connexion.',
        textAlign: TextAlign.center,
        style: _latin.copyWith(fontSize: 11.5, color: Colors.black38, height: 1.4),
      ),
    ]);
  }

  Widget _resultCard(bool hasNext) {
    final score = RecitationMatcher.score(_verdicts);
    final wrong = _verdicts.where((v) => v == WordVerdict.wrong).length;
    final h = context.read<HifzProvider>();
    final memorized = h.statusOf(_serial) == HifzStatus.memorized;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('$score %',
            textAlign: TextAlign.center,
            style: _latin.copyWith(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: score >= 90 ? _good : (score >= 60 ? _close : _bad))),
        Text(
          score >= 90
              ? (wrong == 0 ? 'Excellent, mā shā\' Allāh !' : 'Très bien, revoyez les mots en rouge.')
              : score >= 60
                  ? 'Bien, mais quelques mots sont à revoir.'
                  : 'Réécoutez le verset puis réessayez.',
          textAlign: TextAlign.center,
          style: _latin.copyWith(fontSize: 14, color: _muted),
        ),
        const SizedBox(height: 14),
        if (score >= 90 && !memorized)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: _good, minimumSize: const Size.fromHeight(46)),
              onPressed: () async {
                await h.setStatus(_serial, HifzStatus.memorized);
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.check_circle_rounded),
              label: const Text('Marquer ce verset comme mémorisé', style: _latin),
            ),
          ),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: _violet, minimumSize: const Size.fromHeight(46)),
              onPressed: () => _goTo(_ayah),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Recommencer', style: _latin),
            ),
          ),
          if (hasNext) ...[
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: _violet, minimumSize: const Size.fromHeight(46)),
                onPressed: () => _goTo(_ayah + 1),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Verset suivant', style: _latin),
              ),
            ),
          ],
        ]),
      ]),
    );
  }

  Widget _modelChoice() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        const Icon(Icons.record_voice_over_outlined, color: _violet, size: 48),
        const SizedBox(height: 10),
        Text('Reconnaissance de la récitation',
            textAlign: TextAlign.center,
            style: _latin.copyWith(fontSize: 19, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 8),
        Text(
          'Pour vérifier votre récitation, l\'application utilise une IA entraînée sur la '
          'récitation du Coran (Tarteel AI). Elle se télécharge une seule fois, puis fonctionne '
          'sur le téléphone, sans connexion : votre voix ne quitte pas l\'appareil.',
          textAlign: TextAlign.center,
          style: _latin.copyWith(fontSize: 13.5, color: _muted, height: 1.45),
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Text(_message!,
              textAlign: TextAlign.center, style: _latin.copyWith(color: _bad, fontSize: 13)),
        ],
        const SizedBox(height: 18),
        for (final (i, m) in recitationModels.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _download(m),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: i == 0 ? _violet : _line, width: i == 0 ? 2 : 1),
                  ),
                  child: Row(children: [
                    Icon(i == 0 ? Icons.verified_outlined : Icons.speed_rounded, color: _violet),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${m.label} · ${m.sizeMb} Mo',
                            style: _latin.copyWith(
                                fontSize: 15, fontWeight: FontWeight.w700, color: _ink)),
                        Text(m.description,
                            style: _latin.copyWith(fontSize: 12.5, color: _muted, height: 1.35)),
                      ]),
                    ),
                    const Icon(Icons.download_rounded, color: _violet),
                  ]),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text('Téléchargement conseillé en Wi-Fi.',
            textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 12, color: _muted)),
      ],
    );
  }

  Widget _downloading() {
    final fraction = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
    return _centered(
      SizedBox(
        width: 240,
        child: Column(children: [
          LinearProgressIndicator(value: fraction, color: _violet, minHeight: 8),
          const SizedBox(height: 10),
          Text(
            '${(_received / 1e6).toStringAsFixed(1)} / ${(_total / 1e6).toStringAsFixed(0)} Mo',
            style: _latin.copyWith(color: _ink, fontWeight: FontWeight.w600),
          ),
          TextButton(
            onPressed: () => setState(() => _cancelDownload = true),
            child: Text('Annuler', style: _latin.copyWith(color: _bad)),
          ),
        ]),
      ),
      'Téléchargement de l\'IA de reconnaissance…',
    );
  }
}
