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
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get _violet => P.tone(const Color(0xFF4B3B8F));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
Color get _line => P.line;
const _latin = TextStyle(fontFamily: 'Roboto');
Color get _good => P.tone(const Color(0xFF2E8A5C));
Color get _close => P.tone(const Color(0xFFC08A1E));
Color get _bad => P.tone(const Color(0xFFC62828));

enum _Phase { checking, needModel, downloading, loading, ready, listening, analysing, result, error }

/// Réciter de mémoire : l'application écoute la récitation d'un verset,
/// la reconnaît (IA Tarteel, sur le téléphone, hors ligne) et la compare au
/// texte mot par mot. Les mots restent masqués et apparaissent quand ils
/// sont récités ; à la fin, chaque mot est juste, approximatif ou à revoir.
class HifzRecitePage extends StatefulWidget {
  const HifzRecitePage(
      {super.key, required this.surah, required this.ayah, this.lastAyah, this.validateAyah});

  final MushafSurah surah;
  final int ayah;

  /// Dernier verset d'un groupe récité d'une traite (sinon un seul verset).
  final int? lastAyah;

  /// Verset dont on veut valider la mémorisation (ouvert depuis ✓) : permet
  /// de le valider sans réciter si l'IA n'est pas disponible.
  final int? validateAyah;

  @override
  State<HifzRecitePage> createState() => _HifzRecitePageState();
}

class _HifzRecitePageState extends State<HifzRecitePage> {
  final _models = sl<RecitationModelRepository>();

  _Phase _phase = _Phase.checking;
  String? _message;
  late int _ayah = widget.ayah;
  late int _last = math.max(widget.lastAyah ?? widget.ayah, widget.ayah);
  bool get _group => _last > _ayah;
  // indice du premier mot de chaque verset (+ nombre total de mots à la fin)
  List<int> _bounds = const [0];
  // versets du groupe marqués mémorisés après l'analyse
  List<int> _passed = const [];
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

  /// Texte du verset, ou des versets du groupe mis bout à bout (sans la
  /// basmala placée devant le 1er verset des sourates).
  void _prepareVerse() {
    final h = context.read<HifzProvider>();
    final all = <String>[];
    final bounds = [0];
    for (var a = _ayah; a <= _last; a++) {
      var text = h.arabicOf(widget.surah.firstSerial + a - 1);
      if (a == 1 && widget.surah.number != 1 && text.startsWith('بِسْمِ')) {
        final words = text.split(' ');
        if (words.length > 4) text = words.skip(4).join(' ');
      }
      all.addAll(RecitationMatcher(text).words);
      bounds.add(all.length);
    }
    _bounds = bounds;
    _passed = const [];
    _matcher = RecitationMatcher(all.join(' '));
    _verdicts = List.filled(_matcher.words.length, WordVerdict.pending);
  }

  /// Verset validé : 90 % ou plus, ainsi que les [prev] versets qui le
  /// précèdent (récités dans la même récitation).
  bool _validated(int ayah, int prev) {
    if (_scoreOf(ayah) < 90) return false;
    final first = math.max(1, ayah - prev);
    if (first < _ayah) return false;
    for (var a = first; a < ayah; a++) {
      if (_scoreOf(a) < 90) return false;
    }
    return true;
  }

  /// Score (0-100) du verset [ayah] du groupe.
  int _scoreOf(int ayah) {
    final k = ayah - _ayah;
    if (k < 0 || k + 1 >= _bounds.length || _verdicts.length < _bounds[k + 1]) return 0;
    return RecitationMatcher.score(_verdicts.sublist(_bounds[k], _bounds[k + 1]));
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
        // En groupe, les pauses entre versets sont normales : l'analyse est
        // lancée à la main (ou quand tous les mots sont reconnus), 10 min au plus.
        final silent = _spoke && _lastVoice != null && now.difference(_lastVoice!).inMilliseconds > 2000;
        if ((!_group && silent) || _analysed.inSeconds >= (_group ? 600 : 90)) unawaited(_stop());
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
            : 'Impossible de démarrer l\'écoute. Fermez les autres applications qui utilisent le micro, puis réessayez.';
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
      final verdicts = _matcher.match(heard, finished: true);
      // Chaque verset validé (90 % ou plus, avec les versets précédents
      // exigés par le niveau de validation) est marqué mémorisé.
      var passed = const <int>[];
      if (heard.isNotEmpty) {
        _verdicts = verdicts;
        final prev = context.read<HifzProvider>().previousVerses;
        passed = [for (var a = _ayah; a <= _last; a++) if (_validated(a, prev)) a];
        if (passed.isNotEmpty) {
          await context.read<HifzProvider>().setStatuses(
              [for (final a in passed) widget.surah.firstSerial + a - 1], HifzStatus.memorized);
        }
        if (!mounted) return;
      }
      setState(() {
        _heard = heard;
        _verdicts = verdicts;
        _passed = passed;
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

  void _goTo(int ayah, [int? last]) {
    setState(() {
      _ayah = ayah;
      _last = math.max(last ?? ayah, ayah);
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
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF4B3B8F)),
        foregroundColor: P.onBar,
        title: Text(
            'Réciter · ${widget.surah.englishName} ${widget.surah.number}:$_ayah${_group ? '–$_last' : ''}',
            style: _latin.copyWith(fontSize: 16)),
        actions: [
          if (_phase == _Phase.ready || _phase == _Phase.result)
            IconButton(
              tooltip: 'Choisir les versets (groupe)',
              icon: const Icon(Icons.format_list_numbered_rounded),
              onPressed: () async {
                final r = await pickAyahRange(context, widget.surah, from: _ayah, to: _last);
                if (r != null && mounted) _goTo(r.$1, r.$2);
              },
            ),
          if (_phase == _Phase.ready || _phase == _Phase.result || _phase == _Phase.listening)
            IconButton(
              tooltip: _showText ? 'Masquer le texte' : 'Afficher le texte',
              icon: Icon(_showText ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: () => setState(() => _showText = !_showText),
            ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'delete') _deleteModel();
              if (v == 'level') pickValidationLevel(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'level',
                child: Text('Niveau de validation…', style: _latin),
              ),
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
            CircularProgressIndicator(color: _violet),
            _phase == _Phase.loading ? 'Préparation de la reconnaissance…' : null,
          ),
        _Phase.needModel => _modelChoice(),
        _Phase.downloading => _downloading(),
        _Phase.error => ListView(children: [
            _centered(Icon(Icons.error_outline, color: _bad, size: 40), _message),
            _forceButton(),
          ]),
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
        color: P.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: P.goldLine, width: 0.8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Directionality(
          textDirection: TextDirection.rtl,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var v = 0; v + 1 < _bounds.length; v++) ...[
                for (var i = _bounds[v]; i < _bounds[v + 1]; i++) _word(i),
                Text(arabicDigits(_ayah + v),
                    style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 24, color: _muted)),
              ],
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
            Icon(Icons.graphic_eq_rounded, size: 18, color: _level > 0.05 ? _violet : P.muted.withValues(alpha: 0.5)),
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
                    '${_group ? '' : ' · s\'arrête seul après 2 s de silence'}',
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
            style: TextStyle(fontSize: 18, color: _muted, height: 1.6),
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
                ? _group
                    ? 'Récitez les versets à la suite : les mots apparaissent au fil de la récitation.\nTouchez ■ pour lancer l\'analyse.'
                    : 'Récitez : les mots apparaissent au fil de la récitation\n(quelques secondes de décalage). Pause de 2 s ou touchez pour terminer.'
                : _group
                    ? 'Touchez le micro puis récitez les versets $_ayah à $_last de mémoire, d\'une traite.'
                    : 'Touchez le micro puis récitez le verset de mémoire.',
        textAlign: TextAlign.center,
        style: _latin.copyWith(fontSize: 13.5, color: _muted, height: 1.4),
      ),
      if (listening && _group) ...[
        const SizedBox(height: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: _violet),
          onPressed: _stop,
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Lancer l\'analyse', style: _latin),
        ),
      ],
      const SizedBox(height: 14),
      Text(
        'La reconnaissance vérifie les mots, pas les règles de tajwid. '
        'Elle fonctionne sur le téléphone, sans connexion.',
        textAlign: TextAlign.center,
        style: _latin.copyWith(fontSize: 11.5, color: P.muted.withValues(alpha: 0.7), height: 1.4),
      ),
    ]);
  }

  Widget _groupResult() {
    final score = RecitationMatcher.score(_verdicts);
    final count = _last - _ayah + 1;
    final next = _last < widget.surah.ayahCount;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: P.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: P.goldLine, width: 0.8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('$score %',
            textAlign: TextAlign.center,
            style: _latin.copyWith(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: score >= 90 ? _good : (score >= 60 ? _close : _bad))),
        Text(
          _passed.length == count
              ? 'Tous les versets sont réussis : marqués comme mémorisés.'
              : _passed.isEmpty
                  ? 'Aucun verset n\'atteint 90 % : revoyez les mots en rouge.'
                  : '${_passed.length} verset${_passed.length > 1 ? 's' : ''} sur $count '
                      'validé${_passed.length > 1 ? 's' : ''} et marqué${_passed.length > 1 ? 's' : ''} '
                      'comme mémorisé${_passed.length > 1 ? 's' : ''}.'
                      '${context.read<HifzProvider>().previousVerses > 0 ? ' Un verset n\'est validé que si les ${context.read<HifzProvider>().previousVerses} versets qui le précèdent sont aussi réussis (90 %).' : ' Les autres sont à revoir.'}',
          textAlign: TextAlign.center,
          style: _latin.copyWith(fontSize: 14, color: _muted, height: 1.4),
        ),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          for (var a = _ayah; a <= _last; a++)
            Builder(builder: (_) {
              final sc = _scoreOf(a);
              final ok = _passed.contains(a);
              final c = ok ? _good : (sc >= 60 ? _close : _bad);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.withValues(alpha: 0.4)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(ok ? Icons.check_circle_rounded : Icons.replay_circle_filled_outlined,
                      size: 16, color: c),
                  const SizedBox(width: 4),
                  Text('v. $a · $sc %',
                      style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: c)),
                ]),
              );
            }),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  foregroundColor: _violet, minimumSize: const Size.fromHeight(46)),
              onPressed: () => _goTo(_ayah, _last),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Recommencer', style: _latin),
            ),
          ),
          if (next) ...[
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: _violet, minimumSize: const Size.fromHeight(46)),
                onPressed: () =>
                    _goTo(_last + 1, math.min(_last + count, widget.surah.ayahCount)),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Groupe suivant', style: _latin),
              ),
            ),
          ],
        ]),
      ]),
    );
  }

  Widget _resultCard(bool hasNext) {
    if (_group) return _groupResult();
    final score = RecitationMatcher.score(_verdicts);
    final wrong = _verdicts.where((v) => v == WordVerdict.wrong).length;
    final h = context.read<HifzProvider>();
    final prev = h.previousVerses;
    final validated = _passed.contains(_ayah);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: P.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: P.goldLine, width: 0.8),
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
        if (validated)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.check_circle_rounded, color: _good, size: 20),
              const SizedBox(width: 6),
              Text('Verset validé : marqué comme mémorisé.',
                  style: _latin.copyWith(color: _good, fontWeight: FontWeight.w700)),
            ]),
          )
        else if (score >= 90 && prev > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: _good, minimumSize: const Size.fromHeight(46)),
              onPressed: () => _goTo(math.max(1, _ayah - prev), _ayah),
              icon: const Icon(Icons.verified_outlined),
              label: Text('Valider : réciter avec les $prev versets précédents', style: _latin),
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

  /// Valider sans réciter (IA absente ou en panne) : seulement quand la page
  /// a été ouverte pour valider un verset.
  Widget _forceButton() {
    final a = widget.validateAyah;
    if (a == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: _good),
        onPressed: () async {
          await context
              .read<HifzProvider>()
              .setStatus(widget.surah.firstSerial + a - 1, HifzStatus.memorized);
          if (mounted) Navigator.of(context).pop();
        },
        icon: const Icon(Icons.check_circle_outline_rounded),
        label: Text('Marquer le verset $a comme mémorisé sans réciter', style: _latin),
      ),
    );
  }

  Widget _modelChoice() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Icon(Icons.record_voice_over_outlined, color: _violet, size: 48),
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
              color: P.card,
              shape: premiumCardShape(16),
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
                    Icon(Icons.download_rounded, color: _violet),
                  ]),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Text('Téléchargement conseillé en Wi-Fi.',
            textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 12, color: _muted)),
        _forceButton(),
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

/// Choix d'un groupe de versets à réciter d'une traite (20 au plus).
Future<(int, int)?> pickAyahRange(BuildContext context, MushafSurah surah,
    {int from = 1, int? to}) {
  const maxCount = 20;
  final n = surah.ayahCount;
  var range = RangeValues(from.toDouble(), (to ?? math.min(from + 4, n)).toDouble());
  return showDialog<(int, int)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final a = range.start.round(), b = range.end.round();
        return AlertDialog(
          title: const Text('Réciter un groupe de versets', style: _latin),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(a == b ? 'Verset $a' : 'Versets $a à $b (${b - a + 1})',
                style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
            if (n > 1)
              RangeSlider(
                values: range,
                min: 1,
                max: n.toDouble(),
                divisions: n - 1,
                activeColor: _violet,
                onChanged: (r) => setD(() {
                  var s = r.start.round(), e = r.end.round();
                  if (e - s + 1 > maxCount) {
                    // on garde la poignée déplacée, l'autre suit
                    if (s != range.start.round()) {
                      e = s + maxCount - 1;
                    } else {
                      s = e - maxCount + 1;
                    }
                  }
                  range = RangeValues(s.toDouble(), e.toDouble());
                }),
              ),
            Text(
              'Récitez-les d\'une traite ; chaque verset réussi à 90 % ou plus '
              'sera marqué comme mémorisé. $maxCount versets au plus.',
              style: _latin.copyWith(fontSize: 12.5, color: _muted, height: 1.4),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler', style: _latin)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _violet),
              onPressed: () => Navigator.pop(ctx, (a, b)),
              child: const Text('Valider', style: _latin),
            ),
          ],
        );
      },
    ),
  );
}

/// Réglage du niveau de validation d'un verset « mémorisé ».
Future<void> pickValidationLevel(BuildContext context) {
  final h = context.read<HifzProvider>();
  const levels = [
    ('Sans vérification', 'Cocher « mémorisé » directement, sans réciter.'),
    ('Niveau 1 · verset seul', 'Réciter le verset seul (90 % ou plus).'),
    ('Niveau 2 · avec les 2 précédents', 'Réciter le verset avec les 2 versets qui le précèdent.'),
    ('Niveau 3 · avec les 4 précédents', 'Réciter le verset avec les 4 versets qui le précèdent.'),
  ];
  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Valider un verset mémorisé', style: _latin),
        contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, l) in levels.indexed)
            RadioListTile<int>(
              value: i,
              groupValue: h.validationLevel,
              activeColor: _violet,
              title: Text(l.$1, style: _latin.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600)),
              subtitle: Text(l.$2, style: _latin.copyWith(fontSize: 12.5, color: _muted)),
              onChanged: (v) async {
                if (v == null) return;
                await h.setValidationLevel(v);
                setD(() {});
              },
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer', style: _latin)),
        ],
      ),
    ),
  );
}

/// Toucher ✓ « Mémorisé » avec la validation activée : réciter pour valider
/// (recommandé) ou valider directement (IA absente, ou utilisateur sûr de lui).
Future<void> askValidation(BuildContext context, MushafSurah surah, int ayah) async {
  final h = context.read<HifzProvider>();
  final prev = h.previousVerses;
  final from = math.max(1, ayah - prev);
  final hasModel = await sl<RecitationModelRepository>().installed() != null;
  if (!context.mounted) return;
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: _paper,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Valider le verset $ayah',
              textAlign: TextAlign.center,
              style: _latin.copyWith(fontSize: 17, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _violet, minimumSize: const Size.fromHeight(48)),
            onPressed: () => Navigator.pop(ctx, 'recite'),
            icon: const Icon(Icons.mic_rounded),
            label: Text(from < ayah ? 'Réciter les versets $from à $ayah' : 'Réciter le verset', style: _latin),
          ),
          if (!hasModel)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('L\'IA de reconnaissance n\'est pas encore téléchargée sur ce téléphone.',
                  textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 12, color: _muted)),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: _good, minimumSize: const Size.fromHeight(48)),
            onPressed: () => Navigator.pop(ctx, 'force'),
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Valider sans réciter (je suis sûr de moi)', style: _latin),
          ),
        ]),
      ),
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice == 'force') {
    await h.setStatus(surah.firstSerial + ayah - 1, HifzStatus.memorized);
  } else {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => HifzRecitePage(surah: surah, ayah: from, lastAyah: ayah, validateAyah: ayah),
    ));
  }
}
