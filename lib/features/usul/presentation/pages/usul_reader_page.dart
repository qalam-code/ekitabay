import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/usul_repository.dart';
import '../usul_provider.dart';
import '../widgets/usul_rich_text.dart';
import 'usul_home_page.dart';
import '../../../../core/theme/palette.dart';

/// Lecture d'une épître, chapitre par chapitre (glisser pour passer au suivant).
class UsulReaderPage extends StatefulWidget {
  const UsulReaderPage({
    super.key,
    required this.text,
    required this.lang,
    this.initialSection = 0,
  });

  final UsulText text;
  final UsulLang lang;
  final int initialSection;

  @override
  State<UsulReaderPage> createState() => _UsulReaderPageState();
}

class _UsulReaderPageState extends State<UsulReaderPage> {
  PageController? _controller;
  int _index = 0;

  bool get _arabic => widget.lang == UsulLang.ar;

  @override
  void initState() {
    super.initState();
    // Ouvert depuis « Continuer » : le texte est sur l'appareil, on le charge.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<UsulProvider>().load(widget.text, widget.lang);
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _go(int index) => _controller?.animateToPage(index,
      duration: const Duration(milliseconds: 280), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final p = context.watch<UsulProvider>();
    final sections = p.sections(widget.text, widget.lang);
    final error = p.error(widget.text, widget.lang);

    if (sections != null && _controller == null) {
      _index = widget.initialSection.clamp(0, sections.length - 1);
      _controller = PageController(initialPage: _index);
    }

    return Scaffold(
      backgroundColor: usulPaper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF3A4A6B)),
        foregroundColor: P.onBar,
        centerTitle: false,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.text.title, style: usulLatin.copyWith(fontSize: 17)),
          if (sections != null && sections.length > 1)
            Text('Chapitre ${_index + 1} / ${sections.length}',
                style: usulLatin.copyWith(fontSize: 12, color: P.onBar)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Texte plus petit',
            icon: const Icon(Icons.text_decrease_rounded),
            onPressed: () => p.setScale(p.scale - 0.1),
          ),
          IconButton(
            tooltip: 'Texte plus grand',
            icon: const Icon(Icons.text_increase_rounded),
            onPressed: () => p.setScale(p.scale + 0.1),
          ),
          if (sections != null && sections.length > 1)
            IconButton(
              tooltip: 'Sommaire',
              icon: const Icon(Icons.list_rounded),
              onPressed: () => _contents(sections),
            ),
        ],
      ),
      body: sections == null
          ? Center(
              child: error != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(error,
                          textAlign: TextAlign.center,
                          style: usulLatin.copyWith(color: Colors.red.shade700)),
                    )
                  : CircularProgressIndicator(color: usulColor),
            )
          : PageView.builder(
              controller: _controller,
              // Arabe : le chapitre suivant est à gauche, comme dans un livre arabe.
              reverse: _arabic,
              itemCount: sections.length,
              onPageChanged: (i) {
                setState(() => _index = i);
                p.markRead(widget.text, widget.lang, i);
              },
              itemBuilder: (_, i) => _SectionView(
                text: widget.text,
                lang: widget.lang,
                section: sections[i],
                scale: p.scale,
                isLast: i == sections.length - 1,
                onNext: i < sections.length - 1 ? () => _go(i + 1) : null,
              ),
            ),
    );
  }

  void _contents(List<UsulSection> sections) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: usulPaper,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (ctx, scroll) => ListView.builder(
          controller: scroll,
          padding: const EdgeInsets.symmetric(vertical: 12),
          itemCount: sections.length,
          itemBuilder: (_, i) => ListTile(
            selected: i == _index,
            selectedColor: usulColor,
            leading: Text('${i + 1}',
                style: usulLatin.copyWith(fontWeight: FontWeight.w700, color: usulColor)),
            title: Text(
              sections[i].title.isEmpty ? widget.text.title : sections[i].title,
              textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: _arabic ? const TextStyle(fontSize: 18) : usulLatin,
            ),
            onTap: () {
              Navigator.pop(ctx);
              _controller?.jumpToPage(i);
            },
          ),
        ),
      ),
    );
  }
}

class _SectionView extends StatelessWidget {
  const _SectionView({
    required this.text,
    required this.lang,
    required this.section,
    required this.scale,
    required this.isLast,
    this.onNext,
  });

  final UsulText text;
  final UsulLang lang;
  final UsulSection section;
  final double scale;
  final bool isLast;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final arabic = lang == UsulLang.ar;
    final dir = arabic ? TextDirection.rtl : TextDirection.ltr;
    final body = arabic
        ? TextStyle(fontSize: 21 * scale, height: 2.0, color: usulInk)
        : usulLatin.copyWith(fontSize: 16 * scale, height: 1.6, color: usulInk);
    final heading = arabic
        ? TextStyle(fontSize: 22 * scale, height: 1.7, color: usulColor)
        : usulLatin.copyWith(
            fontSize: 17 * scale, height: 1.4, fontWeight: FontWeight.w700, color: usulColor);

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
      children: [
        Text(
          section.title.isEmpty ? (arabic ? text.arabicTitle : text.title) : section.title,
          textDirection: dir,
          textAlign: TextAlign.center,
          style: heading.copyWith(fontSize: heading.fontSize! + 3),
        ),
        const SizedBox(height: 8),
        const UsulLegend(),
        const SizedBox(height: 14),
        for (final p in section.paragraphs)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GestureDetector(
              onLongPress: () {
                HapticFeedback.lightImpact();
                Clipboard.setData(ClipboardData(text: UsulSection.text(p)));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Paragraphe copié', style: usulLatin),
                      duration: Duration(seconds: 1)),
                );
              },
              child: UsulSection.isSubheading(p)
                  ? Text(
                      UsulSection.text(p),
                      textDirection: dir,
                      textAlign: TextAlign.center,
                      style: heading,
                    )
                  : UsulRichParagraph(
                      text: p,
                      arabic: arabic,
                      style: body,
                      textAlign: arabic ? TextAlign.justify : TextAlign.left,
                    ),
            ),
          ),
        const SizedBox(height: 8),
        if (onNext != null)
          Align(
            alignment: arabic ? Alignment.centerLeft : Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onNext,
              icon: Icon(arabic ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                  color: usulColor),
              label: Text('Chapitre suivant',
                  style: usulLatin.copyWith(color: usulColor, fontWeight: FontWeight.w600)),
            ),
          ),
        if (isLast && text.source(lang) != null) ...[
          const Divider(height: 32),
          Text(text.source(lang)!.credit,
              style: usulLatin.copyWith(fontSize: 12, height: 1.4, color: usulMuted)),
        ],
      ],
    );
  }
}
