import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/usul_repository.dart';
import '../usul_provider.dart';
import 'usul_home_page.dart';
import 'usul_reader_page.dart';
import '../../../../core/resume/resume_service.dart';
import '../../../../core/theme/palette.dart';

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
        backgroundColor: P.bar,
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
                  backgroundColor: P.bar, side: BorderSide(color: P.gold, width: 0.8), minimumSize: const Size.fromHeight(48)),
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
            backgroundColor: P.bar, side: BorderSide(color: P.gold, width: 0.8), minimumSize: const Size.fromHeight(48)),
        onPressed: () => _open(0),
        icon: const Icon(Icons.menu_book_rounded),
        label: Text(arabic ? 'Lire le texte' : 'Lire la traduction', style: usulLatin),
      ),
      if (sections.length > 1) ...[
        const SizedBox(height: 18),
        Text('${sections.length} CHAPITRES',
            style: usulLatin.copyWith(
                fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: usulMuted)),
        const SizedBox(height: 6),
        for (final (i, s) in sections.indexed)
          InkWell(
            onTap: () => _open(i),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFE6E3DC)))),
              child: Row(children: [
                SizedBox(
                  width: 34,
                  child: Text('${i + 1}',
                      style: usulLatin.copyWith(fontWeight: FontWeight.w700, color: usulColor)),
                ),
                Expanded(
                  child: Text(
                    s.title.isEmpty ? widget.text.title : s.title,
                    textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
                    textAlign: arabic ? TextAlign.right : TextAlign.left,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: arabic
                        ? TextStyle(fontSize: 18, color: usulInk)
                        : usulLatin.copyWith(fontSize: 14.5, color: usulInk),
                  ),
                ),
              ]),
            ),
          ),
      ],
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
