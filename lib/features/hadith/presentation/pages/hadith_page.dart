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

Color get _blue => P.tone(const Color(0xFF1F4E79));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Montserrat');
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
        backgroundColor: P.bar,
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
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
          // Lire / Mémoriser
          Container(
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFEFEADD),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              _seg('Lire', !_memorize, () => setState(() => _memorize = false)),
              _seg('Mémoriser', _memorize, () => setState(() => _memorize = true)),
            ]),
          ),
          if (_memorize)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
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
                memorize: _memorize,
                level: _level,
              ),
            ),
          ),
          if (current != null) _StatusBar(hadith: current),
        ],
      ),
    );
  }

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
  const _HadithView({required this.hadith, required this.memorize, required this.level});
  final Hadith hadith;
  final bool memorize;
  final int level;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // Séparateur ornemental
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Expanded(child: Divider(color: P.gold.withValues(alpha: 0.6))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('❖', style: TextStyle(fontSize: 13, color: P.gold)),
            ),
            Expanded(child: Divider(color: P.gold.withValues(alpha: 0.6))),
          ]),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: P.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: P.goldLine, width: 0.8),
          ),
          child: memorize
              ? MaskedText(text: hadith.arabic, level: level, style: _arabicStyle)
              : SelectableText(hadith.arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: _arabicStyle),
        ),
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
                    style: const TextStyle(fontFamily: 'Lora').copyWith(fontSize: 15.5, height: 1.55, color: _ink)),
              ],
            ),
          )
        else
          SelectableText(hadith.translation,
              style: const TextStyle(fontFamily: 'Lora').copyWith(fontSize: 16.5, height: 1.6, color: _ink)),
        if (hadith.grades.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final g in hadith.grades)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6EEF6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(g, style: _latin.copyWith(fontSize: 12, color: _blue)),
                  ),
              ],
            ),
          ),
        if (memorize)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Récitez le hadith à voix haute ; touchez un mot masqué pour le voir. '
              'Augmentez le masquage à mesure que vous progressez.',
              style: _latin.copyWith(fontSize: 12, color: _muted),
            ),
          ),
      ],
    );
  }
}

/// Statut du hadith affiché : à apprendre, en cours, mémorisé.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.hadith});
  final Hadith hadith;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<HadithProvider>();
    final status = p.statusOf(hadith);
    Widget chip(HifzStatus s, String label, IconData icon) {
      final on = status == s;
      return Expanded(
        child: SizedBox(
          height: 46,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: on ? _blue : Colors.white,
              foregroundColor: on ? Colors.white : _ink,
              side: BorderSide(color: on ? _blue : const Color(0xFFDCD5C6)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            onPressed: () => p.setStatus(hadith, s),
            icon: Icon(icon, size: 18),
            label: Text(label, style: _latin.copyWith(fontSize: 13)),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: Row(children: [
          chip(HifzStatus.fresh, 'À apprendre', Icons.circle_outlined),
          const SizedBox(width: 8),
          chip(HifzStatus.learning, 'En cours', Icons.timelapse_rounded),
          const SizedBox(width: 8),
          chip(HifzStatus.memorized, 'Mémorisé', Icons.check_circle_rounded),
        ]),
      ),
    );
  }
}
