import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/usul_repository.dart';
import '../usul_provider.dart';
import '../widgets/usul_rich_text.dart';
import 'usul_home_page.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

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
  late UsulLang _lang = widget.lang;
  bool _bilingual = false;

  /// Langue des chapitres affichés (l'arabe en mode bilingue).
  UsulLang get _base => _bilingual ? UsulLang.ar : _lang;
  bool get _arabic => _base == UsulLang.ar;
  bool get _canBilingual => widget.text.has(UsulLang.ar) && widget.text.has(UsulLang.fr);

  @override
  void initState() {
    super.initState();
    _index = widget.initialSection;
    // Ouvert depuis « Continuer » : le texte est sur l'appareil, on le charge.
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNeeded());
  }

  void _loadNeeded() {
    if (!mounted) return;
    final p = context.read<UsulProvider>();
    p.load(widget.text, _base);
    if (_bilingual) p.load(widget.text, UsulLang.fr);
  }

  /// Arabe, Français ou Bilingue : même chapitre, autre présentation.
  void _setMode(UsulLang lang, bool bilingual) {
    if (lang == _lang && bilingual == _bilingual) return;
    setState(() {
      _lang = lang;
      _bilingual = bilingual;
      _controller?.dispose();
      _controller = null;
    });
    _loadNeeded();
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
    final sections = p.sections(widget.text, _base);
    final french = _bilingual ? p.sections(widget.text, UsulLang.fr) : null;
    final error = p.error(widget.text, _base);

    if (sections != null && _controller == null) {
      _index = _index.clamp(0, sections.length - 1);
      _controller = PageController(initialPage: _index);
    }

    return Scaffold(
      backgroundColor: usulPaper,
      appBar: AppBar(flexibleSpace: const StarPattern(),
        backgroundColor: P.moduleBar(const Color(0xFF3A4A6B)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        // Titre sur deux lignes au besoin : il reste lisible malgré les boutons.
        toolbarHeight: 72,
        titleSpacing: 0,
        title: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.text.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: usulLatin.copyWith(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600)),
          Text(widget.text.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: usulLatin.copyWith(fontSize: 11.5, color: const Color(0xFFE8D3A6))),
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
      body: Column(children: [
        // Arabe · Français · Bilingue
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Row(children: [
            _tab('Arabe', !_bilingual && _lang == UsulLang.ar,
                widget.text.has(UsulLang.ar) ? () => _setMode(UsulLang.ar, false) : null),
            const SizedBox(width: 6),
            _tab('Français', !_bilingual && _lang == UsulLang.fr,
                widget.text.has(UsulLang.fr) ? () => _setMode(UsulLang.fr, false) : null),
            const SizedBox(width: 6),
            _tab('Bilingue', _bilingual, _canBilingual ? () => _setMode(_lang, true) : null),
          ]),
        ),
        Expanded(
          child: sections == null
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
                    p.markRead(widget.text, _base, i);
                  },
                  itemBuilder: (_, i) => _SectionView(
                    text: widget.text,
                    lang: _base,
                    section: sections[i],
                    translation: french != null && i < french.length ? french[i] : null,
                    translationLoading: _bilingual && french == null,
                    number: i + 1,
                    total: sections.length,
                    scale: p.scale,
                    isLast: i == sections.length - 1,
                  ),
                ),
        ),
        if (sections != null && sections.length > 1)
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: P.line))),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ReadingProgress(index: _index, total: sections.length, prefix: 'Chapitre'),
                  const SizedBox(height: 8),
                  Row(children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: IconButton(
                        tooltip: 'Chapitre précédent',
                        onPressed: _index > 0 ? () => _go(_index - 1) : null,
                        style: IconButton.styleFrom(
                          backgroundColor: P.card,
                          side: BorderSide(color: P.goldLine, width: 0.8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: Icon(Icons.arrow_back_rounded, color: usulColor),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GoldButton(
                        label: _index < sections.length - 1 ? 'Chapitre suivant' : 'Fin du livre',
                        arrow: _index < sections.length - 1,
                        onTap: _index < sections.length - 1 ? () => _go(_index + 1) : null,
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _tab(String label, bool on, VoidCallback? onTap) => Expanded(
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Material(
            color: on ? P.moduleBar(const Color(0xFF3A4A6B)) : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: on ? BorderSide.none : BorderSide(color: P.goldLine, width: 0.8),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onTap,
              child: SizedBox(
                height: 38,
                child: Center(
                  child: Text(label,
                      style: usulLatin.copyWith(
                          fontSize: 13,
                          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                          color: on ? Colors.white : usulColor)),
                ),
              ),
            ),
          ),
        ),
      );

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
    required this.number,
    required this.total,
    required this.scale,
    required this.isLast,
    this.translation,
    this.translationLoading = false,
  });

  final UsulText text;
  final UsulLang lang;
  final UsulSection section;
  final UsulSection? translation;
  final bool translationLoading;
  final int number;
  final int total;
  final double scale;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final arabic = lang == UsulLang.ar;
    final dir = arabic ? TextDirection.rtl : TextDirection.ltr;
    final body = arabic
        ? TextStyle(fontSize: 21 * scale, height: 2.0, color: P.arabic)
        : usulLatin.copyWith(fontSize: 16 * scale, height: 1.6, color: usulInk);
    final heading = arabic
        ? TextStyle(fontSize: 22 * scale, height: 1.7, color: usulColor)
        : usulLatin.copyWith(
            fontSize: 17 * scale, height: 1.4, fontWeight: FontWeight.w700, color: usulColor);
    final frBody = usulLatin.copyWith(fontSize: 15 * scale, height: 1.55, color: usulInk);
    final frHeading = usulLatin.copyWith(
        fontSize: 15.5 * scale, height: 1.4, fontWeight: FontWeight.w700, color: usulColor);

    Widget paragraph(String p, {required bool ar}) {
      // Paragraphe entièrement en arabe dans la version française (une
      // citation) : écrit de droite à gauche, sinon ses parenthèses et son
      // ponctuation sont inversées.
      if (!ar) {
        final t = UsulSection.text(p);
        if (RegExp(r'[\u0600-\u06FF]').hasMatch(t) && !RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(t)) ar = true;
      }
      return GestureDetector(
          onLongPress: () {
            HapticFeedback.lightImpact();
            Clipboard.setData(ClipboardData(text: UsulSection.text(p)));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Paragraphe copié', style: usulLatin), duration: Duration(seconds: 1)),
            );
          },
          child: UsulSection.isSubheading(p)
              ? Text(
                  UsulSection.text(p),
                  textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
                  textAlign: TextAlign.center,
                  style: ar ? heading : frHeading,
                )
              : UsulRichParagraph(
                  text: p,
                  arabic: ar,
                  style: ar
                      ? (arabic ? body : TextStyle(fontSize: 20 * scale, height: 1.9, color: P.arabic))
                      : (translation != null ? frBody : body),
                  textAlign: ar ? TextAlign.justify : TextAlign.left,
                ),
        );
    }

    // Bilingue : paragraphe par paragraphe quand les deux versions se
    // correspondent, sinon l'arabe puis la traduction du chapitre.
    final tr = translation;
    final interleave = tr != null && tr.paragraphs.length == section.paragraphs.length;
    final children = <Widget>[];
    if (interleave) {
      for (var k = 0; k < section.paragraphs.length; k++) {
        children.add(Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: P.line))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            paragraph(section.paragraphs[k], ar: true),
            const SizedBox(height: 6),
            paragraph(tr.paragraphs[k], ar: false),
          ]),
        ));
      }
    } else {
      for (final p in section.paragraphs) {
        children.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: paragraph(p, ar: arabic)));
      }
      if (tr != null) {
        children.add(const Padding(
          padding: EdgeInsets.only(top: 8, bottom: 10),
          child: SectionTitle('TRADUCTION'),
        ));
        for (final p in tr.paragraphs) {
          children.add(Padding(padding: const EdgeInsets.only(bottom: 12), child: paragraph(p, ar: false)));
        }
      } else if (translationLoading) {
        children.add(Padding(
          padding: const EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator(color: usulColor)),
        ));
      }
    }

    final title = section.title.isEmpty ? (arabic ? text.arabicTitle : text.title) : section.title;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          decoration: BoxDecoration(
            color: P.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: P.goldLine, width: 0.8),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Ouverture du chapitre : médaillon, numéro, titre, ornement
            Center(child: StarMedal(label: '$number', color: const Color(0xFF3A4A6B), size: 44)),
            const SizedBox(height: 6),
            Text('CHAPITRE $number SUR $total',
                textAlign: TextAlign.center,
                style: usulLatin.copyWith(
                    fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.5,
                    color: P.dark ? P.gold : const Color(0xFF9A7B3C))),
            const SizedBox(height: 4),
            Text(title,
                textDirection: dir,
                textAlign: TextAlign.center,
                style: heading.copyWith(fontSize: heading.fontSize! + 3)),
            const SizedBox(height: 6),
            const Center(child: Ornament()),
            const SizedBox(height: 10),
            const UsulLegend(),
            const SizedBox(height: 12),
            ...children,
          ]),
        ),
        if (isLast && text.source(lang) != null) ...[
          const SizedBox(height: 16),
          Text(text.source(lang)!.credit,
              style: usulLatin.copyWith(fontSize: 12, height: 1.4, color: usulMuted)),
          if (tr != null && text.source(UsulLang.fr) != null) ...[
            const SizedBox(height: 8),
            Text(text.source(UsulLang.fr)!.credit,
                style: usulLatin.copyWith(fontSize: 12, height: 1.4, color: usulMuted)),
          ],
        ],
      ],
    );
  }
}
