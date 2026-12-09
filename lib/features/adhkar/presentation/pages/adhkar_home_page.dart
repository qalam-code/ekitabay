import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/adhkar_repository.dart';
import '../adhkar_provider.dart';
import 'adhkar_category_page.dart';
import '../../../../core/theme/palette.dart';

Color get _brown => P.tone(const Color(0xFF7A4E12));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Montserrat');

/// Module Invocations : la journée (matin et soir, après la prière…),
/// les favoris, puis tous les chapitres du Hisn al-Muslim.
class AdhkarHomePage extends StatefulWidget {
  const AdhkarHomePage({super.key});

  @override
  State<AdhkarHomePage> createState() => _AdhkarHomePageState();
}

class _AdhkarHomePageState extends State<AdhkarHomePage> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    final p = context.read<AdhkarProvider>();
    if (p.categories == null) WidgetsBinding.instance.addPostFrameCallback((_) => p.load());
  }

  void _open(AdhkarCategory c) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => AdhkarCategoryPage(categoryId: c.id)));

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdhkarProvider>();
    final all = p.categories;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.bar,
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/adhkar.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Invocations', style: _latin),
        ]),
      ),
      body: all == null
          ? Center(
              child: p.errorMessage != null
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(p.errorMessage!,
                          textAlign: TextAlign.center,
                          style: _latin.copyWith(color: Colors.red.shade700)),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: p.load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Réessayer', style: _latin),
                      ),
                    ])
                  : const CircularProgressIndicator(),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Rechercher (voyage, pluie, السفر…)',
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: P.card,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE6E0D2)),
                      ),
                    ),
                  ),
                ),
                if (_query.trim().isEmpty) ...[
                  _header('Au quotidien'),
                  SizedBox(
                    height: 112,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        for (final id in AdhkarProvider.daily)
                          if (p.byId(id) != null) _DailyCard(category: p.byId(id)!, onTap: _open),
                      ],
                    ),
                  ),
                  if (p.favorites.isNotEmpty) ...[
                    _header('Mes favoris'),
                    for (final c in p.favorites) _CategoryTile(category: c, onTap: _open),
                  ],
                  _header('Tous les chapitres (${all.length})'),
                  for (final c in all) _CategoryTile(category: c, onTap: _open),
                ] else
                  for (final c in all.where((c) {
                    final q = _query.trim().toLowerCase();
                    return c.arabicTitle.contains(_query.trim()) ||
                        (c.frenchTitle?.toLowerCase().contains(q) ?? false);
                  }))
                    _CategoryTile(category: c, onTap: _open),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Source : Hisn al-Muslim de Sa\'îd al-Qahtânî, fichier Adhkar-json '
                    '(github.com/rn0x/Adhkar-json). Téléchargé une fois puis gardé sur l\'appareil.',
                    style: _latin.copyWith(fontSize: 12, color: _muted),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Text(t.toUpperCase(),
            style: _latin.copyWith(
                fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: _muted)),
      );
}

class _DailyCard extends StatelessWidget {
  const _DailyCard({required this.category, required this.onTap});
  final AdhkarCategory category;
  final void Function(AdhkarCategory) onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: P.bar,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: P.gold, width: 0.8),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onTap(category),
          child: SizedBox(
            width: 150,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(category.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: _latin.copyWith(
                          fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
                  const Spacer(),
                  Text('${category.items.length} invocation${category.items.length > 1 ? 's' : ''}',
                      style: _latin.copyWith(fontSize: 12, color: const Color(0xFFF3E3B5))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.onTap});
  final AdhkarCategory category;
  final void Function(AdhkarCategory) onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdhkarProvider>();
    final c = category;
    return InkWell(
      onTap: () => onTap(c),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: P.line)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF4EBDD),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('${c.id}',
                  style: _latin.copyWith(
                      fontSize: 12, fontWeight: FontWeight.w700, color: _brown)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (c.frenchTitle != null)
                    Text(c.frenchTitle!,
                        style: _latin.copyWith(
                            fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
                  Text(c.arabicTitle,
                      textDirection: TextDirection.rtl,
                      textAlign: c.frenchTitle == null ? TextAlign.right : TextAlign.left,
                      style: TextStyle(
                          fontSize: c.frenchTitle == null ? 17 : 14,
                          color: c.frenchTitle == null ? _ink : _muted)),
                ],
              ),
            ),
            IconButton(
              tooltip: p.isFavorite(c.id) ? 'Retirer des favoris' : 'Ajouter aux favoris',
              icon: Icon(p.isFavorite(c.id) ? Icons.star_rounded : Icons.star_border_rounded,
                  color: p.isFavorite(c.id) ? const Color(0xFFB88A2E) : Colors.black38),
              onPressed: () => p.toggleFavorite(c.id),
            ),
          ],
        ),
      ),
    );
  }
}
