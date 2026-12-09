import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../core/share/share_builders.dart';
import '../../../../core/share/share_sheet.dart';

import '../../data/hadith_repository.dart';
import '../hadith_provider.dart';
import '../widgets/masked_text.dart';
import '../../../../core/share/share_content.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get _blue => P.tone(const Color(0xFF1F4E79));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');
TextStyle get _arabicStyle => TextStyle(fontSize: 23, height: 1.9, color: P.arabic);

/// Un hadith : lecture, ou mémorisation avec masquage progressif.
/// On glisse d'un hadith à l'autre.
class HadithPage extends StatefulWidget {
  const HadithPage({super.key, required this.hadiths, required this.initialIndex, this.onIndexChanged});

  /// Hadith affiché (suivi d'avancement d'un wird).
  final ValueChanged<int>? onIndexChanged;

  /// Les hadiths entre lesquels on glisse (un livre du recueil, ou tout le recueil).
  final List<Hadith> hadiths;
  final int initialIndex;

  @override
  State<HadithPage> createState() => _HadithPageState();
}

class _HadithPageState extends State<HadithPage> {
  late final PageController _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _memorize = false;
  int _level = 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _shareText(HadithProvider p, Hadith h) =>
      '${h.arabic}\n\n${h.translation}\n\n— ${p.collection.title}, n° ${h.label}';

  @override
  Widget build(BuildContext context) {
    final p = context.watch<HadithProvider>();
    final list = widget.hadiths;
    final current = list.isEmpty ? null : list[_index];

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.moduleBar(const Color(0xFF1F4E79)),
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(current == null ? p.collection.title : '${p.collection.title} · n° ${current.label}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: _latin),
        actions: [
          IconButton(
            tooltip: 'Copier',
            icon: const Icon(Icons.copy_rounded),
            onPressed: list.isEmpty
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: withSignature(_shareText(p, current!))));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Hadith copié', style: _latin)));
                  },
          ),
          IconButton(
            tooltip: 'Partager',
            icon: const Icon(Icons.share_rounded),
            onPressed: list.isEmpty
                ? null
                : () => showShareSheet(context, hadithShareContent(p.collection, current!)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              reverse: true, // sens arabe : le suivant à gauche
              itemCount: list.length,
              onPageChanged: (i) {
                setState(() => _index = i);
                widget.onIndexChanged?.call(i);
              },
              itemBuilder: (_, i) => _HadithView(
                hadith: list[i],
                index: i,
                total: list.length,
                sectionTitle: _sectionTitle(p, list[i]),
                collectionTitle: p.collection.title,
                memorize: _memorize,
                level: _level,
                modeSwitch: _modeSwitch(),
              ),
            ),
          ),
          if (current != null)
            _StatusBar(
              hadith: current,
              index: _index,
              total: list.length,
              onPrevious: _index > 0 ? () => _go(_index - 1) : null,
              onNext: _index < list.length - 1 ? () => _go(_index + 1) : null,
            ),
        ],
      ),
    );
  }

  void _go(int i) =>
      _controller.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOut);

  /// Titre du livre (chapitre) du hadith, quand il vient du recueil chargé.
  String? _sectionTitle(HadithProvider p, Hadith h) {
    final book = p.book;
    if (book == null || !book.hadiths.contains(h)) return null;
    for (final s in book.sections) {
      if (s.number == h.section && s.title.trim().isNotEmpty) return s.title;
    }
    return null;
  }

  /// Lire / Mémoriser, et le niveau de masquage.
  Widget _modeSwitch() => Column(children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: P.soft, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            _seg('Lire', !_memorize, () => setState(() => _memorize = false)),
            _seg('Mémoriser', _memorize, () => setState(() => _memorize = true)),
          ]),
        ),
        if (_memorize)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Text('Masquer', style: _latin.copyWith(fontSize: 13, color: _muted)),
                const SizedBox(width: 8),
                Expanded(
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 0, label: Text('0', style: _latin)),
                      ButtonSegment(value: 1, label: Text('⅓', style: _latin)),
                      ButtonSegment(value: 2, label: Text('⅔', style: _latin)),
                      ButtonSegment(value: 3, label: Text('Tout', style: _latin)),
                    ],
                    selected: {_level},
                    onSelectionChanged: (s) => setState(() => _level = s.first),
                  ),
                ),
              ],
            ),
          ),
      ]);

  Widget _seg(String label, bool on, VoidCallback onTap) => Expanded(
        child: Material(
          color: on ? P.card : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: SizedBox(
              height: 40,
              child: Center(
                child: Text(label,
                    style: _latin.copyWith(
                        fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                        color: on ? _ink : _muted)),
              ),
            ),
          ),
        ),
      );
}

class _HadithView extends StatelessWidget {
  const _HadithView({
    required this.hadith,
    required this.index,
    required this.total,
    required this.sectionTitle,
    required this.collectionTitle,
    required this.memorize,
    required this.level,
    required this.modeSwitch,
  });
  final Hadith hadith;
  final int index;
  final int total;
  final String? sectionTitle;
  final String collectionTitle;
  final bool memorize;
  final int level;
  final Widget modeSwitch;

  @override
  Widget build(BuildContext context) {
    final arabic = memorize
        ? MaskedText(text: hadith.arabic, level: level, style: _arabicStyle)
        : SelectableText(hadith.arabic,
            textDirection: TextDirection.rtl, textAlign: TextAlign.justify, style: _arabicStyle);

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        PremiumHero(
          color: const Color(0xFF1F4E79),
          medal: hadith.label,
          kicker: 'Hadith ${index + 1} sur $total',
          title: sectionTitle ?? collectionTitle,
        ),
        OverlapCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Texte arabe dans un cadre doré orné
            Stack(clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: P.goldLine, width: 1.5),
                ),
                child: arabic,
              ),
              Positioned(
                top: -10,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    color: P.card,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text('❖', style: TextStyle(fontSize: 13, color: P.gold)),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            if (memorize)
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text('Afficher la traduction',
                      style: _latin.copyWith(fontSize: 14, color: _blue)),
                  children: [
                    Text(hadith.translation,
                        style: _latin.copyWith(fontSize: 15, height: 1.55, color: _ink)),
                  ],
                ),
              )
            else if (hadith.translation.trim().isNotEmpty) ...[
              const SectionTitle('TRADUCTION'),
              const SizedBox(height: 8),
              SelectableText.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '« ',
                      style: TextStyle(fontSize: 26, height: 1, color: _blue, fontWeight: FontWeight.w700)),
                  TextSpan(text: hadith.translation),
                ]),
                style: _latin.copyWith(fontSize: 15.5, height: 1.6, color: _ink),
              ),
            ],
            const SizedBox(height: 10),
            Text('$collectionTitle · n° ${hadith.label}',
                style: _latin.copyWith(fontSize: 12.5, color: _muted)),
            if (hadith.grades.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final g in hadith.grades)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: _blue.withValues(alpha: P.dark ? 0.22 : 0.10),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(g,
                            style: _latin.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: _blue)),
                      ),
                  ],
                ),
              ),
          ]),
        ),
        Transform.translate(
          offset: const Offset(0, -26),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              modeSwitch,
              if (memorize)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Récitez le hadith à voix haute ; touchez un mot masqué pour le voir. '
                    'Augmentez le masquage à mesure que vous progressez.',
                    style: _latin.copyWith(fontSize: 12, color: _muted),
                  ),
                ),
            ]),
          ),
        ),
      ],
    );
  }
}

/// Statut du hadith affiché : à apprendre, en cours, mémorisé.
class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.hadith,
    required this.index,
    required this.total,
    this.onPrevious,
    this.onNext,
  });
  final Hadith hadith;
  final int index;
  final int total;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<HadithProvider>();
    final status = p.statusOf(hadith);
    Widget chip(HifzStatus s, String label, IconData icon) {
      final on = status == s;
      return Expanded(
        child: SizedBox(
          height: 44,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: on ? P.moduleBar(const Color(0xFF1F4E79)) : P.card,
              foregroundColor: on ? Colors.white : _ink,
              side: BorderSide(color: on ? Colors.transparent : P.goldLine, width: 0.8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            onPressed: () => p.setStatus(hadith, s),
            icon: Icon(icon, size: 17),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _latin.copyWith(fontSize: 12.5)),
          ),
        ),
      );
    }

    Widget arrow(IconData icon, String tip, VoidCallback? onTap) => SizedBox(
          width: 44,
          height: 44,
          child: IconButton(
            tooltip: tip,
            onPressed: onTap,
            style: IconButton.styleFrom(
              backgroundColor: P.card,
              side: BorderSide(color: P.goldLine, width: 0.8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: Icon(icon, color: _blue),
          ),
        );

    return Container(
      decoration: BoxDecoration(color: _paper, border: Border(top: BorderSide(color: P.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              // sens arabe : le hadith suivant est à gauche
              arrow(Icons.chevron_left_rounded, 'Hadith suivant', onNext),
              const SizedBox(width: 10),
              Expanded(child: ReadingProgress(index: index, total: total)),
              const SizedBox(width: 10),
              arrow(Icons.chevron_right_rounded, 'Hadith précédent', onPrevious),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              chip(HifzStatus.fresh, 'À apprendre', Icons.circle_outlined),
              const SizedBox(width: 8),
              chip(HifzStatus.learning, 'En cours', Icons.timelapse_rounded),
              const SizedBox(width: 8),
              chip(HifzStatus.memorized, 'Mémorisé', Icons.check_circle_rounded),
            ]),
          ]),
        ),
      ),
    );
  }
}
