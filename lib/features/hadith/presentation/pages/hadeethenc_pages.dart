import 'package:flutter/material.dart';

import '../../../../core/errors/user_message.dart';
import '../../../../core/share/share_content.dart';
import '../../../../core/share/share_sheet.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';
import '../../data/hadeethenc_repository.dart';

const _blue = Color(0xFF1F4E79);
const _latin = TextStyle(fontFamily: 'Roboto');
HadeethEncRepository get _repo => HadeethEncRepository.instance;

/// Contenu de partage d'un hadith expliqué.
ShareContent hecShareContent(HecHadith h, {String label = 'Hadith'}) => ShareContent(
      kind: ShareKind.hadith,
      label: label,
      arabic: h.arabic,
      translation: h.text,
      refShort: h.attribution.isEmpty ? 'HadeethEnc.com' : h.attribution,
      refLong: [
        if (h.attribution.isNotEmpty) h.attribution,
        if (h.grade.isNotEmpty) h.grade,
        'HadeethEnc.com',
      ].join(' · '),
    );

/// Message d'erreur et bouton « Réessayer », au style des pages premium.
Widget _retry(Object error, VoidCallback onRetry) => Padding(
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.wifi_off_rounded, color: P.gold, size: 36),
        const SizedBox(height: 10),
        Text(userMessage(error, fallback: 'Ce contenu n\'a pas pu être chargé. Réessayez.'),
            textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 14, height: 1.4, color: P.ink)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Réessayer', style: _latin),
        ),
      ]),
    );

/// Mention de la source, demandée par l'éditeur.
Widget _source() => Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Column(children: [
        const Ornament(),
        const SizedBox(height: 10),
        Text(
          'Source : ${HadeethEncRepository.sourceLabel}. Traductions et explications '
          'reprises sans modification. Téléchargées à la première lecture, puis gardées sur le téléphone.',
          textAlign: TextAlign.center,
          style: _latin.copyWith(fontSize: 11.5, height: 1.45, color: P.muted),
        ),
      ]),
    );

/// Accueil des hadiths expliqués : hadith du jour et parcours par thème.
class HecHomePage extends StatefulWidget {
  const HecHomePage({super.key});

  @override
  State<HecHomePage> createState() => _HecHomePageState();
}

class _HecHomePageState extends State<HecHomePage> {
  late Future<List<HecCategory>> _cats = _repo.categories();
  late Future<HecItem?> _today = _repo.ofTheDay();

  @override
  void initState() {
    super.initState();
    _repo.load();
  }

  void _reload() => setState(() {
        _cats = _repo.categories();
        _today = _repo.ofTheDay();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Hadiths expliqués', color: _blue),
      body: ListenableBuilder(
        listenable: _repo,
        builder: (context, _) => FutureBuilder<List<HecCategory>>(
          future: _cats,
          builder: (context, snap) {
            final all = snap.data;
            final roots = (all ?? const <HecCategory>[]).where((c) => c.parentId == null && c.count > 0).toList();
            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                PremiumHero(
                  color: _blue,
                  medal: _repo.totalRead == 0 ? '' : '${_repo.totalRead}',
                  kicker: 'Encyclopédie des hadiths',
                  title: _repo.totalRead == 0
                      ? 'Comprendre la Sunna, thème par thème'
                      : '${_repo.totalRead} hadith${_repo.totalRead > 1 ? 's' : ''} étudié${_repo.totalRead > 1 ? 's' : ''}',
                  overlap: 0,
                ),
                if (snap.hasError && all == null)
                  _retry(snap.error!, _reload)
                else if (all == null)
                  const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
                else ...[
                  const SizedBox(height: 14),
                  _TodayCard(future: _today, categories: all),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 18, 16, 4),
                    child: SectionTitle('PARCOURS THÉMATIQUES'),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Text(
                      'Chaque hadith est traduit, expliqué simplement, avec les enseignements à retenir.',
                      style: _latin.copyWith(fontSize: 12.5, color: P.muted),
                    ),
                  ),
                  for (var i = 0; i < roots.length; i++)
                    _CategoryTile(index: i, category: roots[i], all: all),
                ],
                _source(),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Carte « Hadith expliqué du jour ».
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.future, required this.categories});
  final Future<HecItem?> future;
  final List<HecCategory> categories;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<HecItem?>(
      future: future,
      builder: (context, snap) {
        final item = snap.data;
        if (item == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Material(
            type: MaterialType.transparency,
            child: Ink(
              decoration: const PremiumBannerDecoration(color: _blue, radius: 18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => HecHadithPage(items: [item], index: 0, title: 'Hadith du jour')),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(children: [
                    const StarMedal(label: '', color: _blue, gold: true, size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('◆ HADITH EXPLIQUÉ DU JOUR',
                            style: TextStyle(
                                fontFamily: 'Roboto',
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.3,
                                color: Color(0xFFE8D3A6))),
                        const SizedBox(height: 3),
                        Text(item.title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: _latin.copyWith(fontSize: 14.5, height: 1.35, color: P.onBar)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Color(0xFFE8C46A)),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Un thème : médaillon, nombre de hadiths, avancement.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.index, required this.category, required this.all});
  final int index;
  final HecCategory category;
  final List<HecCategory> all;

  @override
  Widget build(BuildContext context) {
    final read = _repo.readIn(category.id);
    final n = category.count;
    return PremiumTile(
      leading: StarMedal(label: '${index + 1}', color: _blue, size: 42, done: n > 0 && read >= n),
      title: category.title,
      subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(read == 0 ? '$n hadiths' : '$n hadiths · $read étudié${read > 1 ? 's' : ''}',
            style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
        if (read > 0) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(value: n == 0 ? 0 : read / n, minHeight: 3),
          ),
        ],
      ]),
      trailing: Icon(Icons.chevron_right_rounded, color: P.gold),
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => HecCategoryPage(category: category, all: all))),
    );
  }
}

/// Un thème : ses sous-thèmes et ses hadiths, chargés page par page.
class HecCategoryPage extends StatefulWidget {
  const HecCategoryPage({super.key, required this.category, required this.all});
  final HecCategory category;
  final List<HecCategory> all;

  @override
  State<HecCategoryPage> createState() => _HecCategoryPageState();
}

class _HecCategoryPageState extends State<HecCategoryPage> {
  final List<HecItem> _items = [];
  int _page = 0;
  int _last = 1;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || _page >= _last) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await _repo.list(widget.category.id, _page + 1);
      _items.addAll(p.items);
      _page++;
      _last = p.lastPage;
    } catch (e) {
      debugPrint('HadeethEnc : $e');
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Le thème et ses parents : un hadith étudié compte dans chacun.
  List<String> get _chain {
    final ids = <String>[];
    String? id = widget.category.id;
    while (id != null && !ids.contains(id)) {
      ids.add(id);
      final c = widget.all.where((c) => c.id == id);
      id = c.isEmpty ? null : c.first.parentId;
    }
    return ids;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final subs = widget.all.where((x) => x.parentId == c.id && x.count > 0).toList();
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Parcours', color: _blue),
      body: ListenableBuilder(
        listenable: _repo,
        builder: (context, _) {
          final read = _repo.readIds ?? const <String>{};
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              PremiumHero(
                color: _blue,
                medal: '${c.count}',
                kicker: 'Parcours · ${c.count} hadiths',
                title: c.title,
                overlap: 0,
              ),
              if (subs.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 10),
                  child: SectionTitle('SOUS-THÈMES'),
                ),
                for (final s in subs)
                  PremiumTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: P.tone(_blue).withValues(alpha: 0.12),
                        border: Border.all(color: P.gold, width: 0.8),
                      ),
                      child: Icon(Icons.folder_open_rounded, color: P.tone(_blue), size: 19),
                    ),
                    title: s.title,
                    subtitle: '${s.count} hadiths'
                        '${_repo.readIn(s.id) > 0 ? ' · ${_repo.readIn(s.id)} étudié${_repo.readIn(s.id) > 1 ? 's' : ''}' : ''}',
                    trailing: Icon(Icons.chevron_right_rounded, color: P.gold),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => HecCategoryPage(category: s, all: widget.all))),
                  ),
              ],
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: SectionTitle('HADITHS'),
              ),
              for (var i = 0; i < _items.length; i++)
                PremiumTile(
                  leading: StarMedal(
                      label: '${i + 1}', color: _blue, size: 40, done: read.contains(_items[i].id)),
                  title: _items[i].title,
                  trailing: Icon(Icons.chevron_right_rounded, color: P.gold),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HecHadithPage(
                          items: _items, index: i, title: c.title, categoryIds: _chain),
                    ),
                  ),
                ),
              if (_error != null && _items.isEmpty)
                _retry(_error!, _more)
              else if (_loading)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (_page < _last)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Center(
                    child: OutlinedButton.icon(
                      onPressed: _more,
                      icon: const Icon(Icons.expand_more_rounded),
                      label: Text(
                          _error != null ? 'Réessayer' : 'Afficher la suite (${_items.length} sur ${c.count})',
                          style: _latin),
                    ),
                  ),
                ),
              _source(),
            ],
          );
        },
      ),
    );
  }
}

/// Un hadith expliqué : texte, explication, enseignements, mots difficiles.
/// Précédent / suivant dans la liste du parcours.
class HecHadithPage extends StatefulWidget {
  const HecHadithPage({
    super.key,
    required this.items,
    required this.index,
    required this.title,
    this.categoryIds = const [],
  });

  final List<HecItem> items;
  final int index;
  final String title;
  final List<String> categoryIds;

  @override
  State<HecHadithPage> createState() => _HecHadithPageState();
}

class _HecHadithPageState extends State<HecHadithPage> {
  late int _index = widget.index;
  late Future<HecHadith> _future = _repo.hadith(widget.items[_index].id);

  void _go(int i) {
    if (i < 0 || i >= widget.items.length) return;
    setState(() {
      _index = i;
      _future = _repo.hadith(widget.items[i].id);
    });
  }

  ShareContent _share(HecHadith h) => hecShareContent(h);

  @override
  Widget build(BuildContext context) {
    final total = widget.items.length;
    return FutureBuilder<HecHadith>(
      future: _future,
      builder: (context, snap) {
        final h = snap.data;
        return Scaffold(
          backgroundColor: P.bg,
          appBar: premiumAppBar('Hadith expliqué', color: _blue, actions: [
            if (h != null)
              IconButton(
                tooltip: 'Partager',
                icon: const Icon(Icons.share_rounded),
                onPressed: () => showShareSheet(context, _share(h)),
              ),
          ]),
          body: ListenableBuilder(
            listenable: _repo,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                PremiumHero(
                  color: _blue,
                  medal: '${_index + 1}',
                  kicker: total > 1 ? 'Hadith ${_index + 1} sur $total' : 'Hadith expliqué',
                  title: widget.title,
                  overlap: h == null ? 0 : 36,
                ),
                if (snap.hasError)
                  _retry(snap.error!, () => _go(_index))
                else if (h == null)
                  const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
                else
                  ..._body(h),
              ],
            ),
          ),
          bottomNavigationBar: total <= 1
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _index > 0 ? () => _go(_index - 1) : null,
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Précédent', style: _latin),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _index < total - 1 ? () => _go(_index + 1) : null,
                          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('Suivant', style: _latin),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 18),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
        );
      },
    );
  }

  List<Widget> _body(HecHadith h) {
    final read = _repo.readIds?.contains(h.id) ?? false;
    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionTitle(title, padding: const EdgeInsets.only(bottom: 10)),
            child,
          ]),
        );
    final body = _latin.copyWith(fontSize: 15.5, height: 1.6, color: P.ink);

    return [
      OverlapCard(
        overlap: 36,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (h.arabic.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: P.gold, width: 0.8),
              ),
              child: SelectableText(h.arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.justify,
                  style: TextStyle(fontSize: 22, height: 1.9, color: P.arabic)),
            ),
            const SizedBox(height: 12),
            const Center(child: Ornament()),
            const SizedBox(height: 12),
          ],
          if (h.intro.isNotEmpty) ...[
            Text(h.intro, style: _latin.copyWith(fontSize: 13.5, fontStyle: FontStyle.italic, color: P.muted)),
            const SizedBox(height: 6),
          ],
          SelectableText(h.text, style: body),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (h.grade.isNotEmpty) StatusTag(h.grade),
            if (h.attribution.isNotEmpty)
              Text(h.attribution, style: _latin.copyWith(fontSize: 12, color: P.muted)),
          ]),
        ]),
      ),
      if (h.explanation.isNotEmpty)
        Transform.translate(
          offset: const Offset(0, -20),
          child: section('EXPLICATION', SelectableText(h.explanation, style: body)),
        ),
      if (h.hints.isNotEmpty)
        Transform.translate(
          offset: const Offset(0, -20),
          child: section(
            'ENSEIGNEMENTS À RETENIR',
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final t in h.hints)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4, right: 8),
                      child: Text('◆', style: TextStyle(fontSize: 10, color: P.gold)),
                    ),
                    Expanded(child: SelectableText(t, style: body.copyWith(fontSize: 15))),
                  ]),
                ),
            ]),
          ),
        ),
      if (h.words.isNotEmpty)
        Transform.translate(
          offset: const Offset(0, -20),
          child: section(
            'MOTS DIFFICILES',
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final w in h.words)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '${w.word} : ', style: body.copyWith(fontWeight: FontWeight.w700)),
                    TextSpan(text: w.meaning, style: body.copyWith(fontSize: 15)),
                  ])),
                ),
            ]),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: read
            ? OutlinedButton.icon(
                onPressed: () => _repo.setRead(h.id, false),
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text('Étudié · toucher pour annuler', style: _latin),
              )
            : GoldButton(
                icon: Icons.task_alt_rounded,
                label: 'J\'ai étudié ce hadith',
                arrow: false,
                onTap: () async {
                  await _repo.setRead(h.id, true, categoryIds: widget.categoryIds);
                  if (_index < widget.items.length - 1) _go(_index + 1);
                },
              ),
      ),
      _source(),
    ];
  }
}

/// Bandeau d'entrée vers les hadiths expliqués (accueil du module Hadith).
class HecEntryCard extends StatelessWidget {
  const HecEntryCard({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Material(
          color: P.card,
          shape: premiumCardShape(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HecHomePage())),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(children: [
                const StarMedal(label: '', color: _blue, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Hadiths expliqués',
                        style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: P.ink)),
                    const SizedBox(height: 2),
                    Text('Parcours par thème : traduction, explication et enseignements à retenir',
                        style: _latin.copyWith(fontSize: 12.5, height: 1.35, color: P.muted)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: P.gold),
              ]),
            ),
          ),
        ),
      );
}

/// Hadith du jour (le même que la notification, le même pour tous) :
/// un hadith expliqué, chaque jour d'un autre thème.
class HecHadithOfTheDay extends StatefulWidget {
  const HecHadithOfTheDay({super.key});

  @override
  State<HecHadithOfTheDay> createState() => _HecHadithOfTheDayState();
}

class _HecHadithOfTheDayState extends State<HecHadithOfTheDay> {
  late Future<HecDaily?> _today = _repo.dailyFor(DateTime.now());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<HecDaily?>(
      future: _today,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const SizedBox.shrink();
        final d = snap.data;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
          child: Material(
            color: P.card,
            shape: premiumCardShape(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: d == null
                  ? () => setState(() => _today = _repo.dailyFor(DateTime.now()))
                  : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HecHadithPage(
                            items: [HecItem(d.hadith.id, d.hadith.title)],
                            index: 0,
                            title: d.theme,
                            categoryIds: [d.themeId],
                          ),
                        ),
                      ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: d == null
                    ? Row(children: [
                        Icon(Icons.wifi_off_rounded, color: P.gold, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Hadith du jour : connectez-vous une fois pour le recevoir. '
                            'Il sera ensuite disponible chaque jour, même hors ligne. Touchez pour réessayer.',
                            style: _latin.copyWith(fontSize: 12.5, height: 1.4, color: P.muted),
                          ),
                        ),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: P.soft, borderRadius: BorderRadius.circular(10)),
                            child: Text('Hadith du jour',
                                style: _latin.copyWith(fontSize: 11, fontWeight: FontWeight.w600, color: P.gold)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(d.theme,
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _latin.copyWith(fontSize: 11, color: P.gold)),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        if (d.hadith.arabic.isNotEmpty)
                          Text(d.hadith.arabic,
                              textDirection: TextDirection.rtl,
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 19, height: 1.8, color: P.arabic)),
                        const SizedBox(height: 4),
                        Text(d.hadith.text,
                            textAlign: TextAlign.center,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: _latin.copyWith(fontSize: 13, height: 1.45, color: P.muted)),
                        const SizedBox(height: 6),
                        Text('Lire l\'explication ›',
                            textAlign: TextAlign.end,
                            style: _latin.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: P.gold)),
                      ]),
              ),
            ),
          ),
        );
      },
    );
  }
}
