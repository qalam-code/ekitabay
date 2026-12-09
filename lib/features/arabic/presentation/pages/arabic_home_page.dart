import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../injection_container.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/alphabet.dart';
import '../../data/arabic_audio_pack.dart';
import '../../data/arabic_speaker.dart';
import '../../data/makhraj.dart';
import '../widgets/makhraj_diagram.dart';
import 'arabic_grammar_pages.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get arabicOlive => P.tone(const Color(0xFF5B6B2E));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Prononce un texte arabe et prévient si la voix arabe n'est pas installée.
Future<void> speakArabic(BuildContext context, String text) async {
  // 1. Son enregistré du pack (précis, instantané, hors ligne).
  final pack = sl<ArabicAudioPack>();
  final file = await pack.fileFor(text);
  if (file != null) {
    await sl<ArabicSpeaker>().stop();
    await sl<MushafAudioProvider>().playClip(
        id: 'arabe', path: file.path, title: text, artist: 'eKitabay · Arabe');
    return;
  }
  // 2. Pas encore téléchargé : on le propose (une fois par semaine au plus).
  if (!pack.installed && context.mounted && await _offerPack(context)) return;
  // 3. En attendant : voix du téléphone.
  final speaker = sl<ArabicSpeaker>();
  if (!context.mounted) return;
  final ok = await speaker.speak(text);
  if (!ok && context.mounted) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(
            speaker.canOpenVoiceSettings
                ? 'Pour entendre l\'arabe, le téléphone a besoin d\'une voix arabe. '
                    'Touchez « Installer », choisissez العربية (arabe) et téléchargez-la, '
                    'puis revenez ici.'
                : 'Aucune voix arabe sur cet appareil : ajoutez-la dans Réglages › '
                    'Accessibilité › Contenu énoncé › Voix.',
            style: _latin),
        action: speaker.canOpenVoiceSettings
            ? SnackBarAction(
                label: 'Installer',
                onPressed: () async {
                  final opened = await speaker.openVoiceSettings();
                  if (!opened) {
                    messenger.showSnackBar(const SnackBar(
                      content: Text(
                          'Ouvrez Paramètres › Gestion globale › Synthèse vocale, '
                          'puis installez la voix arabe.',
                          style: _latin),
                    ));
                  }
                },
              )
            : null,
      ));
  }
}

/// Propose de télécharger les sons du module ; renvoie true si
/// l'utilisateur a choisi de le faire (le téléchargement est alors lancé).
Future<bool> _offerPack(BuildContext context) async {
  const key = 'arabic_audio_pack_asked_at';
  final prefs = await SharedPreferences.getInstance();
  final now = DateTime.now().millisecondsSinceEpoch;
  if (now - (prefs.getInt(key) ?? 0) < const Duration(days: 7).inMilliseconds) return false;
  await prefs.setInt(key, now);
  if (!context.mounted) return false;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: P.card,
      shape: premiumCardShape(20),
      icon: Icon(Icons.download_for_offline_rounded, size: 40, color: P.gold),
      title: Text('Sons précis du module', style: _latin.copyWith(fontWeight: FontWeight.w700, color: _ink)),
      content: Text(
        'Téléchargez une seule fois tous les sons du module Arabe (environ 10 Mo) : '
        'lettres, voyelles, mots, exemples des leçons et Ājurrūmiyya.\n\n'
        'Ils sont prononcés à partir du texte entièrement vocalisé et marchent ensuite '
        'instantanément, même sans connexion.',
        style: _latin.copyWith(color: _ink, height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Plus tard', style: _latin.copyWith(color: _muted)),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: arabicOlive),
          onPressed: () => Navigator.pop(ctx, true),
          icon: const Icon(Icons.download_rounded),
          label: const Text('Télécharger', style: _latin),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return false;
  _downloadPack(context);
  return true;
}

/// Lance le téléchargement et prévient à la fin.
Future<void> _downloadPack(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(const SnackBar(
      content: Text('Téléchargement des sons du module…', style: _latin), duration: Duration(seconds: 3)));
  final ok = await sl<ArabicAudioPack>().download();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
        content: Text(
            ok ? 'Sons du module installés : touchez une lettre ou un mot pour l\'écouter.'
               : (sl<ArabicAudioPack>().error ?? 'Téléchargement impossible.'),
            style: _latin)));
}

/// Carte de l'accueil du module : état des sons et bouton de téléchargement.
class _AudioPackCard extends StatelessWidget {
  const _AudioPackCard();

  @override
  Widget build(BuildContext context) {
    final pack = sl<ArabicAudioPack>();
    return ListenableBuilder(
      listenable: pack,
      builder: (context, _) {
        pack.check();
        final String subtitle;
        if (pack.downloading) {
          String mb(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
          subtitle = pack.totalMb > 0
              ? 'Téléchargement… ${mb(pack.receivedMb)} / ${mb(pack.totalMb)} Mo'
              : 'Téléchargement… ${mb(pack.receivedMb)} Mo';
        } else if (pack.installed && pack.updateAvailable) {
          subtitle = 'Nouvelle version des sons, plus précise : mettez-les à jour.';
        } else if (pack.installed) {
          subtitle = 'Installés : précis et disponibles hors ligne.';
        } else {
          subtitle = 'Lettres, mots, exemples et Ājurrūmiyya : environ 10 Mo, une seule fois.';
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Material(
            color: P.card,
            shape: premiumCardShape(16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(pack.installed ? Icons.check_circle_rounded : Icons.graphic_eq_rounded,
                      color: pack.installed ? P.tone(const Color(0xFF2E8A5C)) : arabicOlive),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Sons du module',
                          style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: _ink)),
                      Text(subtitle, style: _latin.copyWith(fontSize: 12.5, color: _muted)),
                    ]),
                  ),
                  if ((!pack.installed || pack.updateAvailable) && !pack.downloading)
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: arabicOlive),
                      onPressed: () => _downloadPack(context),
                      child: Text(pack.installed ? 'Mettre à jour' : 'Télécharger', style: _latin),
                    ),
                ]),
                if (pack.downloading) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: pack.progress > 0 ? pack.progress : null,
                    color: P.gold,
                    backgroundColor: P.goldLine,
                  ),
                ],
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Module Arabe : alphabet, voyelles, exercices, lecture de mots.
class ArabicHomePage extends StatelessWidget {
  const ArabicHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    Widget level(int n, String title, String sub, IconData icon, Widget? page) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Material(
            color: P.card,
            shape: premiumCardShape(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: page == null
                  ? () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Bientôt, in shā\' Allāh.', style: _latin)))
                  : () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: P.line),
                ),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: page == null ? const Color(0xFFF0EEE6) : const Color(0xFFEEF0E3),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: page == null ? Colors.black38 : arabicOlive),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$n. $title',
                          style: _latin.copyWith(
                              fontSize: 15, fontWeight: FontWeight.w700, color: _ink)),
                      Text(sub, style: _latin.copyWith(fontSize: 12.5, color: _muted)),
                    ]),
                  ),
                  Icon(page == null ? Icons.lock_clock_outlined : Icons.chevron_right,
                      color: Colors.black38),
                ]),
              ),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/arabic.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Arabe', style: _latin),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            padding: const EdgeInsets.all(18),
            decoration: PremiumBannerDecoration(color: const Color(0xFF5B6B2E), radius: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Text('Apprendre à lire l\'arabe',
                      style: _latin.copyWith(
                          fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
                const Text('العربية', style: TextStyle(fontSize: 20, color: Color(0xFFF3E3B5))),
              ]),
              const SizedBox(height: 6),
              Text('Des lettres à la lecture des mots, pour lire le Coran et comprendre la langue. '
                  'Touchez un mot ou une lettre pour l\'entendre.',
                  style: _latin.copyWith(fontSize: 13, color: Colors.white70, height: 1.4)),
            ]),
          ),
          const _AudioPackCard(),
          level(1, 'L\'alphabet', 'Les 28 lettres, leurs formes et leur prononciation',
              Icons.abc_rounded, const AlphabetPage()),
          level(2, 'Les voyelles et les signes', 'Fatḥa, kasra, ḍamma, sukûn, shadda, tanwîn, madd',
              Icons.text_fields_rounded, const SignsPage()),
          level(3, 'Exercice : reconnaître les lettres', 'Quiz sur les lettres et leurs formes',
              Icons.quiz_outlined, const LetterQuizPage()),
          level(4, 'Lire ses premiers mots', '28 mots courants, un par lettre',
              Icons.menu_book_outlined, const WordsPage()),
          level(5, 'Comprendre l\'arabe : naḥw et ṣarf',
              'Leçons de grammaire et de morphologie, à la manière des cours de Médine',
              Icons.school_outlined, const ArabicLessonsPage()),
          level(6, 'Grammaire classique : l\'Ājurrūmiyya',
              'Le texte de référence, vocalisé et traduit, chapitre par chapitre',
              Icons.history_edu_outlined, const ClassicTextPage()),
        ],
      ),
    );
  }
}

/// Niveau 1 : grille des lettres, fiche de chaque lettre.
class AlphabetPage extends StatelessWidget {
  const AlphabetPage({super.key});

  void _open(BuildContext context, ArabicLetter l) {
    speakArabic(context, l.arabicName);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: P.card,
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(l.letter, style: TextStyle(fontSize: 72, color: arabicOlive, height: 1.2)),
            Text('${l.name} · ${l.arabicName}',
                style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(l.sound, textAlign: TextAlign.center, style: _latin.copyWith(color: _muted)),
            const SizedBox(height: 14),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final f in [
                  ('Isolée', l.isolated),
                  ('Début', l.initial),
                  ('Milieu', l.medial),
                  ('Fin', l.finalForm),
                ])
                  Column(children: [
                    Text(f.$2, style: const TextStyle(fontSize: 34, height: 1.4)),
                    Text(f.$1, style: _latin.copyWith(fontSize: 11, color: _muted)),
                  ]),
              ]),
            ),
            if (!l.connects)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Cette lettre ne se lie jamais à la lettre qui la suit.',
                    style: _latin.copyWith(fontSize: 12, color: Colors.brown)),
              ),
            const SizedBox(height: 14),
            InkWell(
              onTap: () => speakArabic(ctx, l.word),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F4EC),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(children: [
                  Text(l.word, style: const TextStyle(fontSize: 34, height: 1.5)),
                  Text('« ${l.wordMeaning} »  ·  toucher pour écouter',
                      style: _latin.copyWith(fontSize: 12, color: _muted)),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            _MakhrajSection(letter: l),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
      foregroundColor: P.onBar,
      surfaceTintColor: Colors.transparent, title: const Text('L\'alphabet', style: _latin)),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: GridView.count(
          padding: const EdgeInsets.all(16),
          crossAxisCount: 4,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (final l in arabicAlphabet)
              Material(
                color: P.card,
                shape: premiumCardShape(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _open(context, l),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(l.letter, style: TextStyle(fontSize: 34, color: _ink, height: 1.3)),
                    Text(l.name, style: _latin.copyWith(fontSize: 11, color: _muted)),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Niveau 2 : voyelles et signes.
class SignsPage extends StatelessWidget {
  const SignsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
          backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
          foregroundColor: P.onBar,
          surfaceTintColor: Colors.transparent, title: const Text('Voyelles et signes', style: _latin)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          for (final s in arabicSigns)
            Card(
              elevation: 0,
              color: P.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: P.line),
              ),
              child: ListTile(
                onTap: () => speakArabic(context, s.example),
                leading: SizedBox(
                  width: 56,
                  child: Center(
                      child: Text(s.example,
                          style: TextStyle(fontSize: 30, color: arabicOlive, height: 1.4))),
                ),
                title: Text('${s.name} · « ${s.sound} »',
                    style: _latin.copyWith(fontWeight: FontWeight.w700)),
                subtitle: Text(s.explanation, style: _latin),
                trailing: Icon(Icons.volume_up_rounded, color: arabicOlive),
              ),
            ),
        ],
      ),
    );
  }
}

/// Niveau 3 : quiz — on montre une lettre (sous une de ses formes), on choisit son nom.
class LetterQuizPage extends StatefulWidget {
  const LetterQuizPage({super.key});

  @override
  State<LetterQuizPage> createState() => _LetterQuizPageState();
}

class _LetterQuizPageState extends State<LetterQuizPage> {
  final _rnd = Random();
  late ArabicLetter _answer;
  late String _shown;
  late List<ArabicLetter> _choices;
  int _score = 0;
  int _count = 0;
  ArabicLetter? _picked;

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    _answer = arabicAlphabet[_rnd.nextInt(arabicAlphabet.length)];
    final forms = [_answer.isolated, _answer.initial, _answer.medial, _answer.finalForm];
    _shown = forms[_rnd.nextInt(forms.length)];
    final others = [...arabicAlphabet]..remove(_answer)..shuffle(_rnd);
    _choices = [_answer, ...others.take(3)]..shuffle(_rnd);
    _picked = null;
  }

  void _pick(ArabicLetter l) {
    if (_picked != null) return;
    setState(() {
      _picked = l;
      _count++;
      if (l == _answer) _score++;
    });
    HapticFeedback.selectionClick();
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(_next);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: const Text('Reconnaître les lettres', style: _latin),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('$_score / $_count',
                  style: _latin.copyWith(fontWeight: FontWeight.w700, color: arabicOlive)),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Text('Quelle est cette lettre ?', style: _latin.copyWith(fontSize: 16, color: _muted)),
          Expanded(
            child: Center(
              child: Text(_shown,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontSize: 110, color: _ink, height: 1.3)),
            ),
          ),
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.6,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final c in _choices)
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _picked == null
                        ? Colors.white
                        : c == _answer
                            ? const Color(0xFF2E8A5C)
                            : c == _picked
                                ? const Color(0xFFB3261E)
                                : Colors.white,
                    foregroundColor:
                        _picked != null && (c == _answer || c == _picked) ? Colors.white : _ink,
                    side: const BorderSide(color: Color(0xFFDCD5C6)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _pick(c),
                  child: Text(c.name, style: _latin.copyWith(fontSize: 17, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }
}

/// Niveau 4 : lire des mots (masquer la traduction pour s'entraîner).
class WordsPage extends StatefulWidget {
  const WordsPage({super.key});

  @override
  State<WordsPage> createState() => _WordsPageState();
}

class _WordsPageState extends State<WordsPage> {
  bool _hide = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF5B6B2E)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: const Text('Lire ses premiers mots', style: _latin),
        actions: [
          IconButton(
            tooltip: _hide ? 'Afficher le sens' : 'Masquer le sens',
            icon: Icon(_hide ? Icons.visibility_off_rounded : Icons.visibility_rounded),
            onPressed: () => setState(() => _hide = !_hide),
          ),
        ],
      ),
      body: GridView.count(
        padding: const EdgeInsets.all(16),
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.5,
        children: [
          for (final l in arabicAlphabet)
            Material(
              color: P.card,
              shape: premiumCardShape(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => speakArabic(context, l.word),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(l.word, style: const TextStyle(fontSize: 32, height: 1.5)),
                  Text(_hide ? '?' : l.wordMeaning,
                      style: _latin.copyWith(fontSize: 13, color: _muted)),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

/// Point de sortie de la lettre : schéma animé, nom du makhraj, explication.
/// Les données (quelques Ko) sont téléchargées à la première ouverture.
class _MakhrajSection extends StatefulWidget {
  const _MakhrajSection({required this.letter});
  final ArabicLetter letter;

  @override
  State<_MakhrajSection> createState() => _MakhrajSectionState();
}

class _MakhrajSectionState extends State<_MakhrajSection> {
  late Future<MakharijData> _data = loadMakharij();

  /// Lettre isolée à la manière du tajwîd : hamza avec fatḥa, puis la lettre
  /// avec sukûn (« أَبْ »). Pour l'alif, son nom.
  String get _isolated {
    final l = widget.letter;
    return l.letter == 'ا' ? l.arabicName : 'أَ${l.letter}\u0652';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MakharijData>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Column(children: [
            Text('Schéma de prononciation indisponible : vérifiez la connexion.',
                textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 12.5, color: _muted)),
            TextButton(
              onPressed: () => setState(() => _data = loadMakharij()),
              child: const Text('Réessayer', style: _latin),
            ),
          ]);
        }
        final data = snap.data;
        if (data == null) {
          return Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(color: arabicOlive),
          );
        }
        final m = data.letters[widget.letter.letter];
        if (m == null) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle('POINT DE SORTIE (MAKHRAJ)'),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: P.bg,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(6),
            child: MakhrajDiagram(
              rest: data.rest,
              makhraj: m,
              onReplay: () => speakArabic(context, _isolated),
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Text(m.makhraj,
                  style: _latin.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: _ink)),
            ),
            Text(m.makhrajAr,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: 18, color: arabicOlive)),
          ]),
          const SizedBox(height: 4),
          Text(m.explain, style: _latin.copyWith(fontSize: 13.5, color: _ink, height: 1.45)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: arabicOlive),
            onPressed: () => speakArabic(context, _isolated),
            icon: const Icon(Icons.volume_up_rounded),
            label: Text('Écouter la lettre isolée  $_isolated', style: _latin),
          ),
          const SizedBox(height: 4),
          Text(
            'Touchez le schéma pour revoir le mouvement. Pour isoler le son d\'une lettre, '
            'on la prononce avec sukûn après une hamza : أَبْ, أَتْ, أَثْ…',
            style: _latin.copyWith(fontSize: 11.5, color: _muted, height: 1.35),
          ),
        ]);
      },
    );
  }
}
