import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/usul_repository.dart';
import '../usul_provider.dart';
import 'usul_home_page.dart';
import 'usul_exercise_page.dart';
import 'usul_reader_page.dart';
import '../../data/usul_progress.dart';
import '../../../../core/resume/resume_service.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

/// Une épître : choix de la langue, téléchargement, puis sommaire des chapitres.
class UsulBookPage extends StatefulWidget {
  const UsulBookPage({super.key, required this.text});

  final UsulText text;

  @override
  State<UsulBookPage> createState() => _UsulBookPageState();
}

class _UsulBookPageState extends State<UsulBookPage> {
  late UsulLang _lang;
  final Map<UsulLang, bool> _downloaded = {};

  @override
  void initState() {
    super.initState();
    final p = context.read<UsulProvider>();
    _lang = p.langFor(widget.text);
    _check(_lang);
    UsulProgress.instance.load();
  }

  /// Déjà sur l'appareil : on l'ouvre sans rien demander.
  Future<void> _check(UsulLang lang) async {
    if (!widget.text.has(lang)) return;
    final p = context.read<UsulProvider>();
    final d = await p.repository.isDownloaded(widget.text, lang);
    if (!mounted) return;
    setState(() => _downloaded[lang] = d);
    if (d) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) p.load(widget.text, lang);
      });
    }
  }

  void _select(UsulLang lang) {
    setState(() => _lang = lang);
    context.read<UsulProvider>().setLang(lang);
    if (!_downloaded.containsKey(lang)) _check(lang);
  }

  void _open(int section) {
    context.read<UsulProvider>().markRead(widget.text, _lang, section);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UsulReaderPage(text: widget.text, lang: _lang, initialSection: section),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      ResumeMarker(kind: 'usul_book', args: {'id': widget.text.id}, child: Builder(builder: _resumable));

  Widget _resumable(BuildContext context) {
    final p = context.watch<UsulProvider>();
    final text = widget.text;
    final sections = p.sections(text, _lang);

    return Scaffold(
      backgroundColor: usulPaper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF3A4A6B)),
        foregroundColor: P.onBar,
        centerTitle: false,
        title: Text(text.title, style: usulLatin),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(text.arabicTitle,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 28, color: usulColor)),
          const SizedBox(height: 4),
          Text(text.author,
              textAlign: TextAlign.center,
              style: usulLatin.copyWith(fontSize: 13, color: usulMuted)),
          const SizedBox(height: 16),
          // Choix de la langue seulement si le texte existe dans les deux.
          if (text.has(UsulLang.ar) && text.has(UsulLang.fr))
          SegmentedButton<UsulLang>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: usulColor,
              selectedForegroundColor: Colors.white,
            ),
            segments: [
              const ButtonSegment(
                  value: UsulLang.fr, label: Text('Français', style: usulLatin)),
              const ButtonSegment(value: UsulLang.ar, label: Text('العربية')),
            ],
            selected: {_lang},
            onSelectionChanged: (s) => _select(s.first),
          ),
          const SizedBox(height: 16),
          if (!text.has(_lang))
            _Notice(
              icon: Icons.translate_rounded,
              message: text.frenchNote ?? 'Pas encore disponible dans cette langue.',
              action: 'Lire en arabe',
              onAction: () => _select(UsulLang.ar),
            )
          else if (sections != null)
            ..._contents(sections)
          else if (p.isLoading(text, _lang))
            Padding(
              padding: const EdgeInsets.all(28),
              child: Column(children: [
                CircularProgressIndicator(color: usulColor),
                const SizedBox(height: 12),
                Text(
                  p.received(text, _lang) > 0
                      ? 'Téléchargement… ${(p.received(text, _lang) / 1024).round()} Ko'
                      : 'Préparation du texte…',
                  style: usulLatin.copyWith(color: usulMuted),
                ),
              ]),
            )
          else if (_downloaded[_lang] == false || p.error(text, _lang) != null) ...[
            if (p.error(text, _lang) case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(error, style: usulLatin.copyWith(color: Colors.red.shade700)),
              ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: usulColor, minimumSize: const Size.fromHeight(48)),
              onPressed: () => p.load(text, _lang),
              icon: const Icon(Icons.download_rounded),
              label: Text(
                _lang == UsulLang.ar
                    ? 'Télécharger le texte arabe'
                    : 'Télécharger la traduction française',
                style: usulLatin,
              ),
            ),
            const SizedBox(height: 8),
            Text('Une seule fois ; ensuite le texte reste sur l\'appareil.',
                textAlign: TextAlign.center,
                style: usulLatin.copyWith(fontSize: 12, color: usulMuted)),
          ],
          const SizedBox(height: 18),
          if (text.source(_lang) case final source?)
            Text(source.credit,
                style: usulLatin.copyWith(fontSize: 12, height: 1.4, color: usulMuted)),
        ],
      ),
    );
  }

  List<Widget> _contents(List<UsulSection> sections) {
    final arabic = _lang == UsulLang.ar;
    return [
      FilledButton.icon(
        style: FilledButton.styleFrom(
            backgroundColor: usulColor, minimumSize: const Size.fromHeight(48)),
        onPressed: () => _open(0),
        icon: const Icon(Icons.menu_book_rounded),
        label: Text(arabic ? 'Lire le texte' : 'Lire la traduction', style: usulLatin),
      ),
      const SizedBox(height: 18),
      ListenableBuilder(
        listenable: UsulProgress.instance,
        builder: (context, _) {
          final prog = UsulProgress.instance;
          final id = widget.text.id;
          final validated = [for (var i = 0; i < sections.length; i++) prog.isValidated(id, _lang, i)];
          final done = validated.where((v) => v).length;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(sections.length > 1 ? '${sections.length} CHAPITRES' : 'LE TEXTE'),
            const SizedBox(height: 6),
            // Avancement : chapitres validés par l'exercice
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                      value: sections.isEmpty ? 0 : done / sections.length, minHeight: 4),
                ),
              ),
              const SizedBox(width: 10),
              Text('$done / ${sections.length} validé${done > 1 ? 's' : ''}',
                  style: usulLatin.copyWith(fontSize: 12, color: usulMuted)),
            ]),
            const SizedBox(height: 4),
            Text('Lisez chaque chapitre, puis faites son exercice : il est validé à partir de '
                '${UsulProgress.passScore} %.',
                style: usulLatin.copyWith(fontSize: 12, height: 1.4, color: usulMuted)),
            const SizedBox(height: 8),
            for (final (i, s) in sections.indexed)
              _ChapterRow(
                index: i,
                title: s.title.isEmpty ? widget.text.title : s.title,
                arabic: arabic,
                read: prog.isRead(id, _lang, i),
                score: prog.score(id, _lang, i),
                onOpen: () => _open(i),
                onExercise: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        UsulExercisePage(text: widget.text, lang: _lang, sections: sections, section: i),
                  ),
                ),
              ),
          ]);
        },
      ),
    ];
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.message,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: P.card, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Icon(icon, color: usulMuted),
        const SizedBox(height: 8),
        Text(message,
            textAlign: TextAlign.center,
            style: usulLatin.copyWith(fontSize: 13.5, height: 1.4, color: usulInk)),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: onAction, child: Text(action, style: usulLatin)),
      ]),
    );
  }
}

/// Un chapitre : lu ou non, score de l'exercice, bouton « Exercice ».
class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.index,
    required this.title,
    required this.arabic,
    required this.read,
    required this.score,
    required this.onOpen,
    required this.onExercise,
  });

  final int index;
  final String title;
  final bool arabic;
  final bool read;
  final int? score;
  final VoidCallback onOpen;
  final VoidCallback onExercise;

  @override
  Widget build(BuildContext context) {
    final ok = (score ?? 0) >= UsulProgress.passScore;
    return PremiumTile(
      margin: const EdgeInsets.only(bottom: 8),
      selected: ok,
      leading: StarMedal(label: '${index + 1}', color: const Color(0xFF3A4A6B), size: 36, done: ok),
      title: title,
      subtitleWidget: Text(
        ok
            ? 'Validé · $score %'
            : score != null
                ? 'Exercice : $score % · à refaire'
                : read
                    ? 'Lu · exercice à faire'
                    : 'À lire',
        style: usulLatin.copyWith(fontSize: 12, color: ok ? const Color(0xFF2E8A5C) : usulMuted),
      ),
      trailing: TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: usulColor, visualDensity: VisualDensity.compact),
        onPressed: onExercise,
        icon: const Icon(Icons.quiz_outlined, size: 18),
        label: const Text('Exercice', style: usulLatin),
      ),
      onTap: onOpen,
    );
  }
}
