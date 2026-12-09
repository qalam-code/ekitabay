import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/hadith_repository.dart';
import '../hadith_provider.dart';
import 'hadith_page.dart';
import '../../../../core/resume/resume_service.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get _blue => P.tone(const Color(0xFF1F4E79));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Un recueil : progression, livres (chapitres), puis les hadiths d'un livre.
class HadithBookPage extends StatefulWidget {
  const HadithBookPage({super.key, required this.collection});
  final HadithCollection collection;

  @override
  State<HadithBookPage> createState() => _HadithBookPageState();
}

class _HadithBookPageState extends State<HadithBookPage> {
  final _goTo = TextEditingController();

  @override
  void initState() {
    super.initState();
    // après la première image : open() notifie les écouteurs
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<HadithProvider>().open(widget.collection));
  }

  @override
  void dispose() {
    _goTo.dispose();
    super.dispose();
  }

  void _openHadith(List<Hadith> list, int index) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => HadithPage(hadiths: list, initialIndex: index)));

  @override
  Widget build(BuildContext context) =>
      ResumeMarker(kind: 'hadith_book', args: {'id': widget.collection.id}, child: Builder(builder: _resumable));

  Widget _resumable(BuildContext context) {
    final p = context.watch<HadithProvider>();
    final c = widget.collection;
    final book = p.collection.id == c.id ? p.book : null;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), backgroundColor: P.moduleBar(const Color(0xFF1F4E79)),
      foregroundColor: P.onBar,
      surfaceTintColor: Colors.transparent, title: Text(c.title, style: _latin)),
      body: book == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: p.errorMessage != null && !p.isLoading
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(p.errorMessage!,
                            textAlign: TextAlign.center,
                            style: _latin.copyWith(color: Colors.red.shade700)),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => p.open(c),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Réessayer', style: _latin),
                        ),
                      ])
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(
                          p.receivedBytes > 0
                              ? 'Téléchargement… ${(p.receivedBytes / 1048576).toStringAsFixed(1)} Mo'
                              : 'Préparation du recueil…',
                          style: _latin.copyWith(color: _muted),
                        ),
                      ]),
              ),
            )
          : _content(p, c, book),
    );
  }

  Widget _content(HadithProvider p, HadithCollection c, HadithBook book) {
    final sections = book.sections;
    final single = sections.length <= 1;
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: _ProgressCard(collection: c, total: book.hadiths.length)),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: TextField(
            controller: _goTo,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.go,
            decoration: InputDecoration(
              hintText: 'Aller au hadith n°…',
              prefixIcon: const Icon(Icons.tag_rounded),
              filled: true,
              fillColor: P.card,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE6E0D2)),
              ),
            ),
            onSubmitted: (v) {
              final n = num.tryParse(v.replaceAll(',', '.'));
              if (n == null) return;
              final i = book.hadiths.indexWhere((h) => h.number >= n);
              if (i >= 0) _openHadith(book.hadiths, i);
            },
          ),
        ),
      ),
      if (single)
        SliverList.builder(
          itemCount: book.hadiths.length,
          itemBuilder: (_, i) =>
              HadithTile(hadith: book.hadiths[i], onTap: () => _openHadith(book.hadiths, i)),
        )
      else
        SliverList.builder(
          itemCount: sections.length,
          itemBuilder: (_, i) {
            final s = sections[i];
            return InkWell(
              onTap: () {
                final list = book.hadiths.where((h) => h.section == s.number).toList();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => _SectionPage(title: s.title, hadiths: list),
                  ),
                );
              },
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: P.line)),
                ),
                child: Row(children: [
                  SizedBox(
                    width: 40,
                    child: Text('${s.number}',
                        style: _latin.copyWith(fontWeight: FontWeight.w700, color: _blue)),
                  ),
                  Expanded(
                    child: Text(s.title,
                        style: _latin.copyWith(fontSize: 15, color: _ink, height: 1.3)),
                  ),
                  const SizedBox(width: 8),
                  Text('${s.count}', style: _latin.copyWith(fontSize: 12, color: _muted)),
                ]),
              ),
            );
          },
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ]);
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.collection, required this.total});
  final HadithCollection collection;
  final int total;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<HadithProvider>();
    final memorized = p.memorizedCount;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      padding: const EdgeInsets.all(18),
      decoration: PremiumBannerDecoration(color: const Color(0xFF1F4E79), radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(collection.author,
                  style: _latin.copyWith(fontSize: 13, color: Colors.white70)),
            ),
            Text(collection.arabicTitle,
                textDirection: TextDirection.rtl,
                style: const TextStyle(fontSize: 18, color: Color(0xFFF3E3B5))),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : memorized / total,
              minHeight: 6,
              color: const Color(0xFFE8C46A),
              backgroundColor: Colors.white24,
            ),
          ),
          const SizedBox(height: 8),
          Text('$memorized mémorisé${memorized > 1 ? 's' : ''} · ${p.learningCount} en cours · $total hadiths',
              style: _latin.copyWith(fontSize: 13, color: Colors.white70)),
        ],
      ),
    );
  }
}

class _SectionPage extends StatelessWidget {
  const _SectionPage({required this.title, required this.hadiths});
  final String title;
  final List<Hadith> hadiths;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
          backgroundColor: P.moduleBar(const Color(0xFF1F4E79)),
          foregroundColor: P.onBar,
          surfaceTintColor: Colors.transparent,
          title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _latin)),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: hadiths.length,
        itemBuilder: (_, i) => HadithTile(
          hadith: hadiths[i],
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => HadithPage(hadiths: hadiths, initialIndex: i)),
          ),
        ),
      ),
    );
  }
}

/// Ligne de liste : numéro, début de la traduction, statut de mémorisation.
class HadithTile extends StatelessWidget {
  const HadithTile({super.key, required this.hadith, required this.onTap});
  final Hadith hadith;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = context.select<HadithProvider, HifzStatus>((p) => p.statusOf(hadith));
    final preview = hadith.translation.isNotEmpty ? hadith.translation : hadith.arabic;
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: P.line)),
        ),
        child: Row(children: [
          Container(
            constraints: const BoxConstraints(minWidth: 40),
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE6EEF6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(hadith.label,
                style: _latin.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: _blue)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(preview,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _latin.copyWith(fontSize: 14, color: _ink, height: 1.35)),
          ),
          const SizedBox(width: 8),
          Icon(
            switch (status) {
              HifzStatus.memorized => Icons.check_circle_rounded,
              HifzStatus.learning => Icons.timelapse_rounded,
              HifzStatus.fresh => Icons.circle_outlined,
            },
            size: 22,
            color: switch (status) {
              HifzStatus.memorized => const Color(0xFF2E8A5C),
              HifzStatus.learning => const Color(0xFFB88A2E),
              HifzStatus.fresh => Colors.black26,
            },
          ),
        ]),
      ),
    );
  }
}
