import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../bookmarks/bookmarks_page.dart';
import '../../../bookmarks/bookmarks_provider.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../data/juz.dart';
import '../../data/models/mushaf_models.dart';
import '../../data/mushaf_repository.dart';
import 'highlights_page.dart';
import 'mushaf_reader_page.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

Color get _green => P.tone(const Color(0xFF006437));
Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

enum _Tab { surahs, juz, bookmarks }

/// Accueil : recherche, « Reprendre la lecture », puis les onglets
/// Sourates / Juz / Marque-pages.
class SurahListPage extends StatefulWidget {
  const SurahListPage({super.key});

  @override
  State<SurahListPage> createState() => _SurahListPageState();
}

class _SurahListPageState extends State<SurahListPage> {
  final _search = TextEditingController();
  String _query = '';
  _Tab _tab = _Tab.surahs;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(int page, {int? focusSerial}) {
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => MushafReaderPage(initialPage: page, focusSerial: focusSerial)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final searching = _query.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(child: _header()),
            SliverToBoxAdapter(child: _searchField()),
            if (searching)
              ..._searchResults()
            else ...[
              const SliverToBoxAdapter(child: ResumeCard()),
              SliverToBoxAdapter(child: _tabs()),
              ..._tabContent(),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
        child: Row(
          children: [
            if (Navigator.canPop(context))
              IconButton(
                tooltip: 'Accueil',
                icon: Icon(Icons.arrow_back_rounded, color: _ink),
                onPressed: () => Navigator.pop(context),
              ),
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset('assets/branding/modules/quran.png',
                  width: 38, height: 38, filterQuality: FilterQuality.medium),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Coran',
                  style: _latin.copyWith(
                      fontSize: 24, fontWeight: FontWeight.w700, color: _ink)),
            ),
            IconButton(
              tooltip: 'Mes surlignages',
              icon: Icon(Icons.format_paint_outlined, color: _ink),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const HighlightsPage())),
            ),
            IconButton(
              tooltip: 'Paramètres',
              icon: Icon(Icons.settings_outlined, color: _ink),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const SettingsPage())),
            ),
          ],
        ),
      );

  Widget _searchField() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        child: TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          textInputAction: TextInputAction.search,
          style: _latin.copyWith(fontSize: 15),
          decoration: InputDecoration(
            hintText: 'Sourate, numéro, 18:10 ou page',
            hintStyle: _latin.copyWith(color: _muted),
            prefixIcon: Icon(Icons.search_rounded, color: _muted),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Effacer',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
            filled: true,
            fillColor: P.card,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE6E0D2)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: _green, width: 1.5),
            ),
          ),
        ),
      );

  Widget _tabs() {
    Widget tab(_Tab t, String label) {
      final on = _tab == t;
      return Expanded(
        child: Material(
          color: on ? P.card : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          elevation: on ? 1 : 0,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _tab = t),
            child: SizedBox(
              height: 42,
              child: Center(
                child: Text(label,
                    style: _latin.copyWith(
                        fontSize: 14,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                        color: on ? _ink : _muted)),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEFEADD),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        tab(_Tab.surahs, 'Sourates'),
        tab(_Tab.juz, 'Juz'),
        tab(_Tab.bookmarks, 'Marque-pages'),
      ]),
    );
  }

  List<Widget> _tabContent() {
    final repo = sl<MushafRepository>();
    switch (_tab) {
      case _Tab.surahs:
        final surahs = repo.surahs;
        return [
          SliverList.builder(
            itemCount: surahs.length,
            itemBuilder: (_, i) => _SurahTile(
              surah: surahs[i],
              onTap: () => _open(surahs[i].startPage),
            ),
          ),
        ];
      case _Tab.juz:
        return [
          SliverList.builder(
            itemCount: juzStartPages.length,
            itemBuilder: (_, i) {
              final page = juzStartPages[i];
              final surah = repo.surahForPage(page);
              return _Row(
                badge: '${i + 1}',
                title: 'Juz ${i + 1}',
                subtitle: 'Page $page · ${surah.englishName}',
                trailing: 'الجزء ${arabicDigits(i + 1)}',
                onTap: () => _open(page),
              );
            },
          ),
        ];
      case _Tab.bookmarks:
        return const [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: BookmarksList(shrinkWrap: true),
            ),
          ),
        ];
    }
  }

  /// Sans accents, apostrophes, tirets ni espaces : « al-ma'ida » = « almaida ».
  static String _norm(String s) {
    const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿʿʾ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyy  ';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      final c = i >= 0 ? to[i] : ch;
      if (RegExp(r"[\s\-'’`]").hasMatch(c)) continue;
      b.write(c);
    }
    // voyelles doublées des translittérations : « faatiha » = « fatiha »
    return b.toString().replaceAllMapped(RegExp(r'([aiu])\1+'), (m) => m[1]!);
  }

  List<Widget> _searchResults() {
    final repo = sl<MushafRepository>();
    final q = _query.trim();
    final items = <Widget>[];

    // « 18:10 », « 18.10 » ou « 18 10 » : un verset précis.
    final ref = RegExp(r'^(\d{1,3})\s*[:.\s]\s*(\d{1,3})$').firstMatch(q);
    if (ref != null) {
      final s = int.parse(ref.group(1)!);
      final a = int.parse(ref.group(2)!);
      if (s >= 1 && s <= repo.surahs.length && a >= 1 && a <= repo.surahs[s - 1].ayahCount) {
        final surah = repo.surahs[s - 1];
        final serial = surah.firstSerial + a - 1;
        final page = repo.pageOf(serial);
        items.add(_Row(
          badge: '$s:$a',
          title: '${surah.englishName} · verset $a',
          subtitle: 'Page $page · Juz ${juzOfPage(page)}',
          trailing: surah.name,
          onTap: () => _open(page, focusSerial: serial),
        ));
      }
    }

    // Un nombre : la sourate de ce numéro et la page de ce numéro.
    final n = int.tryParse(q);
    if (n != null) {
      if (n >= 1 && n <= repo.surahs.length) {
        final surah = repo.surahs[n - 1];
        items.add(_SurahTile(surah: surah, onTap: () => _open(surah.startPage)));
      }
      if (n >= 1 && n <= MushafRepository.pageCount) {
        final surah = repo.surahForPage(n);
        items.add(_Row(
          badge: 'p.',
          title: 'Aller à la page $n',
          subtitle: '${surah.englishName} · Juz ${juzOfPage(n)}',
          trailing: arabicDigits(n),
          onTap: () => _open(n),
        ));
      }
    }

    // Du texte : nom de la sourate (translittéré, traduit ou arabe).
    if (n == null && ref == null) {
      final nq = _norm(q);
      for (final s in repo.surahs) {
        if (_norm(s.englishName).contains(nq) ||
            _norm(s.translation).contains(nq) ||
            s.name.contains(q)) {
          items.add(_SurahTile(surah: s, onTap: () => _open(s.startPage)));
        }
      }
    }

    if (items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'Aucun résultat.\nEssayez un nom (Kahf), un numéro de sourate (18), un verset (18:10) ou une page (293).',
              textAlign: TextAlign.center,
              style: _latin.copyWith(color: _muted),
            ),
          ),
        ),
      ];
    }
    return [SliverList.list(children: items)];
  }
}

/// Ligne de liste commune : pastille, titre, sous-titre, texte arabe.
class _Row extends StatelessWidget {
  const _Row({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final String badge;
  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 66,
        margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: P.line)),
        ),
        child: Row(
          children: [
            if (badge.length <= 3)
              StarMedal(label: badge, color: const Color(0xFF006437), size: 40)
            else
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: P.soft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: P.goldLine, width: 0.8),
                ),
                alignment: Alignment.center,
                child: Text(badge,
                    style: _latin.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: _green)),
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _latin.copyWith(
                          fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _latin.copyWith(fontSize: 12, color: _muted)),
                ],
              ),
            ),
            Text(trailing,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                    fontFamily: 'UthmanicHafs', fontSize: 20, color: _green)),
          ],
        ),
      ),
    );
  }
}

class _SurahTile extends StatelessWidget {
  const _SurahTile({required this.surah, required this.onTap});
  final MushafSurah surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _Row(
      badge: '${surah.number}',
      title: surah.englishName,
      subtitle: '${surah.revelationType} · ${surah.ayahCount} versets · p. ${surah.startPage}',
      trailing: surah.name,
      onTap: onTap,
    );
  }
}

/// Carte « Reprendre la lecture » : rouvre la dernière page lue.
/// Affichée aussi sur l'accueil d'eKitabay.
class ResumeCard extends StatelessWidget {
  const ResumeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final lastPage = context.watch<BookmarksProvider>().lastPage;
    if (lastPage == null) return const SizedBox.shrink();
    final surah = sl<MushafRepository>().surahForPage(lastPage);
    const last = MushafRepository.pageCount;

    void open() => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MushafReaderPage(initialPage: lastPage)),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: const PremiumBannerDecoration(color: Color(0xFF006437), radius: 20),
          child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const Text('◆ ', style: TextStyle(fontSize: 11, color: Color(0xFFE8C46A))),
                  Text('REPRENDRE LA LECTURE',
                      style: _latin.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: const Color(0xFFE8D3A6))),
                ]),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(surah.englishName,
                              style: _latin.copyWith(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                          Text('Page $lastPage · Juz ${juzOfPage(lastPage)}',
                              style: _latin.copyWith(fontSize: 14, color: Colors.white70)),
                        ],
                      ),
                    ),
                    Text(surah.name,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                            fontFamily: 'UthmanicHafs', fontSize: 28, color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: lastPage / last,
                    minHeight: 4,
                    color: const Color(0xFFE8C46A),
                    backgroundColor: Colors.white24,
                  ),
                ),
                const SizedBox(height: 14),
                _GoldButton(label: 'Ouvrir la page $lastPage', onTap: open),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

/// Bouton doré des cartes premium : dégradé or, icône de livre ouvert, flèche.
class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0B3B26);
    return Material(
      type: MaterialType.transparency,
      child: Ink(
        height: 46,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF1D98F), Color(0xFFD9B36C), Color(0xFFB8965B)],
          ),
          border: Border.all(color: const Color(0xFFFFF1C9).withValues(alpha: 0.7), width: 0.8),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 6, offset: const Offset(0, 2)),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.auto_stories_rounded, size: 20, color: ink),
            const SizedBox(width: 10),
            Text(label, style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_rounded, size: 18, color: ink),
          ]),
        ),
      ),
    );
  }
}
