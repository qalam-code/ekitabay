import 'package:flutter/material.dart';
import 'dart:math' as math;

import 'package:provider/provider.dart';

import '../../../../core/notifications/notification_service.dart';
import '../../../../injection_container.dart';
import '../../../adhkar/presentation/pages/adhkar_home_page.dart';
import '../../../bookmarks/bookmarks_provider.dart';
import '../../../hadith/presentation/pages/hadith_library_page.dart';
import '../../../hifz/presentation/hifz_provider.dart';
import '../../../hifz/presentation/pages/hifz_home_page.dart';
import '../../../hifz/presentation/pages/hifz_surah_page.dart';
import '../../../home/app_modules.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf/presentation/pages/mushaf_reader_page.dart';
import '../../data/wird.dart';

const wirdColor = Color(0xFF6B3E75);
const _paper = Color(0xFFF7F6F2);
const _ink = Color(0xFF241E28);
const _muted = Color(0xFF615A66);
const _line = Color(0xFFE6E0E8);
const _latin = TextStyle(fontFamily: 'Roboto');
const _good = Color(0xFF2E7D32);

const _dayLetters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
const _dayNames = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

IconData _icon(WirdKind k) => switch (k) {
      WirdKind.quranRead => Icons.menu_book_rounded,
      WirdKind.quranMemorize => Icons.psychology_alt_outlined,
      WirdKind.hadith => Icons.format_quote_rounded,
      WirdKind.lesson => Icons.school_outlined,
      WirdKind.adhkar => Icons.wb_twilight_rounded,
      WirdKind.other => Icons.star_outline_rounded,
    };

String _days(Set<int> d) {
  if (d.length == 7) return 'Tous les jours';
  if (d.length == 5 && !d.contains(6) && !d.contains(7)) return 'Du lundi au vendredi';
  return [for (final x in d.toList()..sort()) _dayNames[x - 1]].join(', ');
}

/// Le wird : les pratiques régulières de l'utilisateur, à cocher chaque jour.
class WirdHomePage extends StatelessWidget {
  const WirdHomePage({super.key, this.highlight});

  /// Wird ouvert depuis sa notification (mis en évidence).
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WirdProvider>();
    final today = DateTime.now();
    final due = p.items.where((w) => w.isDue(today)).toList();
    final others = p.items.where((w) => !w.isDue(today)).toList();
    final doneToday = due.where((w) => w.isDone(today)).length;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/wird.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Mon wird', style: _latin),
        ]),
        actions: [
          IconButton(
            tooltip: 'Rappels quotidiens',
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => const RemindersSettingsPage())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: wirdColor,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const WirdEditPage())),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouveau wird', style: _latin),
      ),
      body: p.items.isEmpty
          ? _empty(context)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: wirdColor, borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Aujourd\'hui',
                            style: _latin.copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: Colors.white)),
                        const SizedBox(height: 4),
                        Text(
                          due.isEmpty
                              ? 'Aucun wird prévu aujourd\'hui.'
                              : doneToday == due.length
                                  ? 'Tout est fait, bārak Allāhu fīk !'
                                  : '$doneToday / ${due.length} accompli${doneToday > 1 ? 's' : ''}',
                          style: _latin.copyWith(fontSize: 13.5, color: Colors.white70),
                        ),
                      ]),
                    ),
                    if (due.isNotEmpty)
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: CircularProgressIndicator(
                          value: doneToday / due.length,
                          strokeWidth: 5,
                          color: const Color(0xFFF1DCA8),
                          backgroundColor: Colors.white24,
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                for (final w in due) _WirdCard(wird: w, today: today, highlighted: w.id == highlight),
                if (others.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                    child: Text('LES AUTRES JOURS',
                        style: _latin.copyWith(
                            fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: _muted)),
                  ),
                  for (final w in others) _WirdCard(wird: w, today: today, highlighted: w.id == highlight),
                ],
              ],
            ),
    );
  }

  Widget _empty(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.event_repeat_rounded, size: 56, color: wirdColor),
            const SizedBox(height: 12),
            Text('Votre wird quotidien',
                style: _latin.copyWith(fontSize: 19, fontWeight: FontWeight.w800, color: _ink)),
            const SizedBox(height: 8),
            Text(
              'Choisissez une pratique régulière : des pages du Coran à lire, des versets à mémoriser, '
              'un hadith, une leçon… L\'application vous la rappelle aux jours et à l\'heure voulus, '
              'et vous la cochez une fois faite.',
              textAlign: TextAlign.center,
              style: _latin.copyWith(fontSize: 14, color: _muted, height: 1.45),
            ),
          ]),
        ),
      );
}

class _WirdCard extends StatelessWidget {
  const _WirdCard({required this.wird, required this.today, this.highlighted = false});
  final Wird wird;
  final DateTime today;
  final bool highlighted;

  /// Lecture : ouvre le Mushaf au verset où reprendre ; au retour, la
  /// dernière page affichée donne l'avancement (jamais en arrière).
  Future<void> _read(BuildContext context) async {
    final repo = sl<MushafRepository>();
    final p = context.read<WirdProvider>();
    final resume = wird.resumeSerial;
    final page = resume != null ? repo.pageOf(resume) : (wird.pageFrom ?? 1).clamp(1, 604);
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => MushafReaderPage(initialPage: page, focusSerial: resume)));
    final last = sl<BookmarksProvider>().lastPage;
    final s = wird.startSerial, e = wird.endSerial;
    if (last == null || s == null || e == null) return;
    final ayahs = repo.layout(last).ayahs;
    if (ayahs.isEmpty) return;
    final reached = math.min(ayahs.last.serial, e);
    if (reached >= s && reached > (wird.readSerial ?? s - 1)) await p.setRead(wird, reached);
  }

  /// Avancement réglé à la main : sourate et verset atteints.
  Future<void> _editProgress(BuildContext context) async {
    final p = context.read<WirdProvider>();
    final picked = await pickVerse(context,
        title: 'Lu jusqu\'à', initial: wird.readSerial ?? wird.startSerial ?? 1);
    if (picked == null) return;
    final s = wird.startSerial ?? 1, e = wird.endSerial ?? 6236;
    await p.setRead(wird, picked < s ? null : math.min(picked, e));
  }

  /// Ouvre le contenu du wird dans le bon module.
  void _open(BuildContext context) {
    Widget? page;
    switch (wird.kind) {
      case WirdKind.quranRead:
        _read(context);
        return;
      case WirdKind.quranMemorize:
        page = wird.surah != null && sl<HifzProvider>().isReady
            ? HifzSurahPage(surahNumber: wird.surah!)
            : const HifzHomePage();
      case WirdKind.hadith:
        page = const HadithLibraryPage();
      case WirdKind.adhkar:
        page = const AdhkarHomePage();
      case WirdKind.lesson:
        final m = appModules.where((m) => m.id == wird.module && m.available).firstOrNull;
        if (m != null) {
          Navigator.push(context, MaterialPageRoute(builder: m.builder!));
          return;
        }
      case WirdKind.other:
        break;
    }
    if (page != null) {
      final p = page;
      Navigator.push(context, MaterialPageRoute(builder: (_) => p));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.read<WirdProvider>();
    final due = wird.isDue(today);
    final done = wird.isDone(today);
    final streak = wird.streak(today);
    final canOpen = wird.kind != WirdKind.other && (wird.kind != WirdKind.lesson || wird.module != null);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: done ? const Color(0xFFEFF6EE) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WirdEditPage(wird: wird))),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: highlighted ? wirdColor : _line, width: highlighted ? 2 : 1),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: const Color(0xFFF1E9F3), borderRadius: BorderRadius.circular(10)),
                  child: Icon(_icon(wird.kind), color: wirdColor, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(wird.title,
                        style: _latin.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700, color: _ink)),
                    const SizedBox(height: 2),
                    Text(wird.detail, style: _latin.copyWith(fontSize: 13, color: _ink.withValues(alpha: 0.8))),
                    const SizedBox(height: 4),
                    Text(
                      '${_days(wird.weekdays)}'
                      '${wird.reminder ? ' · rappel à ${wird.timeLabel}' : ' · sans rappel'}',
                      style: _latin.copyWith(fontSize: 12, color: _muted),
                    ),
                  ]),
                ),
                if (due)
                  Checkbox(
                    value: done,
                    activeColor: _good,
                    onChanged: (_) => p.toggleDone(wird, today),
                  ),
              ]),
              _progress(context),
              Row(children: [
                if (streak > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 50),
                    child: Text('🔥 $streak jour${streak > 1 ? 's' : ''} de suite',
                        style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: const Color(0xFFB0571C))),
                  ),
                const Spacer(),
                if (canOpen)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: wirdColor, visualDensity: VisualDensity.compact),
                    onPressed: () => _open(context),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(
                        wird.kind == WirdKind.quranRead && wird.readSerial != null && !wird.readFinished
                            ? 'Reprendre'
                            : 'Ouvrir',
                        style: _latin),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

extension on _WirdCard {
  /// État d'avancement du wird : lecture, mémorisation, ou compteur.
  Widget _progress(BuildContext context) {
    final p = context.read<WirdProvider>();
    double? value;
    String? label;
    List<Widget> actions = const [];
    switch (wird.kind) {
      case WirdKind.quranRead when wird.startSerial != null && wird.endSerial != null:
        final total = wird.endSerial! - wird.startSerial! + 1;
        final done = wird.readSerial == null ? 0 : wird.readSerial! - wird.startSerial! + 1;
        value = wird.readProgress ?? 0;
        label = wird.readFinished
            ? 'Lecture terminée ($total versets)'
            : done == 0
                ? 'Pas encore commencé · $total versets'
                : 'Lu jusqu\'à ${Wird.describeSerial?.call(wird.readSerial!) ?? ''} · $done / $total';
        actions = [
          IconButton(
            tooltip: 'Régler l\'avancement',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit_note_rounded, color: wirdColor),
            onPressed: () => _editProgress(context),
          ),
          if (wird.readFinished)
            IconButton(
              tooltip: 'Recommencer la lecture',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.restart_alt_rounded, color: wirdColor),
              onPressed: () => p.setRead(wird, null),
            ),
        ];
      case WirdKind.quranMemorize when wird.surah != null:
        final h = context.watch<HifzProvider>();
        final s = sl<MushafRepository>().surahs[wird.surah! - 1];
        final from = (wird.ayahFrom ?? 1).clamp(1, s.ayahCount);
        final to = (wird.ayahTo ?? s.ayahCount).clamp(from, s.ayahCount);
        var n = 0;
        for (var a = from; a <= to; a++) {
          if (h.statusOf(s.firstSerial + a - 1) == HifzStatus.memorized) n++;
        }
        final total = to - from + 1;
        value = n / total;
        label = '$n / $total versets mémorisés';
      default:
        final g = wird.goal;
        if (g == null || g <= 0) return const SizedBox.shrink();
        value = wird.count / g;
        label = '${wird.count} / $g accompli${wird.count > 1 ? 's' : ''}';
        actions = [
          IconButton(
            tooltip: 'Retirer un',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove_circle_outline, color: wirdColor),
            onPressed: wird.count > 0 ? () => p.setCount(wird, wird.count - 1) : null,
          ),
          IconButton(
            tooltip: 'Ajouter un',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_circle_outline, color: wirdColor),
            onPressed: wird.count < g ? () => p.setCount(wird, wird.count + 1) : null,
          ),
        ];
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(50, 6, 4, 0),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (value ?? 0).clamp(0.0, 1.0),
                minHeight: 6,
                color: (value ?? 0) >= 1 ? _good : wirdColor,
                backgroundColor: const Color(0xFFEDE6EF),
              ),
            ),
            const SizedBox(height: 4),
            Text(label ?? '', style: _latin.copyWith(fontSize: 12, color: _muted)),
          ]),
        ),
        ...actions,
      ]),
    );
  }
}

/// Choix d'un verset : sourate puis numéro du verset. Renvoie son numéro (1 à 6236).
Future<int?> pickVerse(BuildContext context, {required String title, int initial = 1}) {
  final repo = sl<MushafRepository>();
  final ref = repo.refOf(initial.clamp(1, 6236));
  var surah = ref.surah.number;
  final ayah = TextEditingController(text: '${ref.ayah}');
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final s = repo.surahs[surah - 1];
        return AlertDialog(
          title: Text(title, style: _latin),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<int>(
              value: surah,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Sourate'),
              items: [
                for (final x in repo.surahs)
                  DropdownMenuItem(value: x.number, child: Text('${x.number}. ${x.englishName}', style: _latin)),
              ],
              onChanged: (v) => setD(() => surah = v ?? surah),
            ),
            TextField(
              controller: ayah,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Verset (1 à ${s.ayahCount})'),
              style: _latin,
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler', style: _latin)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: wirdColor),
              onPressed: () {
                final a = (int.tryParse(ayah.text.trim()) ?? 1).clamp(1, s.ayahCount);
                Navigator.pop(ctx, s.firstSerial + a - 1);
              },
              child: const Text('Valider', style: _latin),
            ),
          ],
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Création / modification d'un wird
// ---------------------------------------------------------------------------

class WirdEditPage extends StatefulWidget {
  const WirdEditPage({super.key, this.wird});
  final Wird? wird;

  @override
  State<WirdEditPage> createState() => _WirdEditPageState();
}

class _WirdEditPageState extends State<WirdEditPage> {
  late final _title = TextEditingController(text: widget.wird?.title ?? '');
  late final _note = TextEditingController(text: widget.wird?.note ?? '');
  late final _goal = TextEditingController(text: widget.wird?.goal?.toString() ?? '');
  // Lecture : premier et dernier verset (numéros 1 à 6236).
  late int _start = widget.wird?.startSerial ?? _legacyPage(widget.wird?.pageFrom, first: true) ?? 1;
  late int _end = widget.wird?.endSerial ?? _legacyPage(widget.wird?.pageTo ?? widget.wird?.pageFrom, first: false) ?? 7;

  /// Anciens wirds réglés en pages : premier ou dernier verset de la page.
  static int? _legacyPage(int? page, {required bool first}) {
    if (page == null) return null;
    final ayahs = sl<MushafRepository>().layout(page.clamp(1, 604)).ayahs;
    if (ayahs.isEmpty) return null;
    return first ? ayahs.first.serial : ayahs.last.serial;
  }
  late final _ayahFrom = TextEditingController(text: widget.wird?.ayahFrom?.toString() ?? '');
  late final _ayahTo = TextEditingController(text: widget.wird?.ayahTo?.toString() ?? '');
  late WirdKind _kind = widget.wird?.kind ?? WirdKind.quranRead;
  late int? _surah = widget.wird?.surah;
  late String? _module = widget.wird?.module;
  late Set<int> _days = {...?widget.wird?.weekdays ?? {1, 2, 3, 4, 5, 6, 7}};
  late int _minutes = widget.wird?.minutes ?? 20 * 60;
  late bool _reminder = widget.wird?.reminder ?? true;

  static const _lessonModules = {
    'fiqh': 'Fiqh des piliers',
    'arabic': 'Arabe',
    'tajwid': 'Tajwid',
    'usul': 'Usul',
  };

  @override
  void dispose() {
    for (final c in [_title, _note, _goal, _ayahFrom, _ayahTo]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  String _defaultTitle() => switch (_kind) {
        WirdKind.quranRead => 'Lecture du Coran',
        WirdKind.quranMemorize => 'Mémorisation',
        WirdKind.hadith => 'Hadith',
        WirdKind.lesson => _lessonModules[_module] ?? 'Leçon',
        WirdKind.adhkar => 'Adhkâr',
        WirdKind.other => 'Mon wird',
      };

  Future<void> _save() async {
    if (_kind == WirdKind.quranRead && _end < _start) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le verset de fin doit venir après celui du début.', style: _latin)));
      return;
    }
    if (_days.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choisissez au moins un jour.', style: _latin)));
      return;
    }
    final w = widget.wird ?? Wird(id: DateTime.now().microsecondsSinceEpoch.toString(), title: '', kind: _kind);
    w
      ..title = _title.text.trim().isEmpty ? _defaultTitle() : _title.text.trim()
      ..kind = _kind
      ..note = _note.text.trim()
      ..pageFrom = null
      ..pageTo = null
      ..startSerial = _kind == WirdKind.quranRead ? _start : null
      ..endSerial = _kind == WirdKind.quranRead ? _end : null
      // avancement gardé s'il reste dans la nouvelle plage
      ..readSerial = _kind == WirdKind.quranRead &&
              w.readSerial != null &&
              w.readSerial! >= _start &&
              w.readSerial! <= _end
          ? w.readSerial
          : null
      ..goal = _kind == WirdKind.quranRead || _kind == WirdKind.quranMemorize ? null : _int(_goal)
      ..count = w.count
      ..surah = _kind == WirdKind.quranMemorize ? _surah : null
      ..ayahFrom = _kind == WirdKind.quranMemorize ? _int(_ayahFrom) : null
      ..ayahTo = _kind == WirdKind.quranMemorize ? _int(_ayahTo) : null
      ..module = _kind == WirdKind.lesson ? _module : null
      ..weekdays = _days
      ..minutes = _minutes
      ..reminder = _reminder;
    if (_reminder) await sl<NotificationService>().requestPermission();
    if (!mounted) return;
    await context.read<WirdProvider>().upsert(w);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce wird ?', style: _latin),
        content: const Text('Son rappel et son suivi seront effacés.', style: _latin),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler', style: _latin)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer', style: _latin)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<WirdProvider>().remove(widget.wird!.id);
    if (mounted) Navigator.pop(context);
  }

  /// Sourate et verset de début ou de fin de la lecture.
  Widget _verseTile(String label, int serial, ValueChanged<int> onPicked) {
    final ref = sl<MushafRepository>().refOf(serial.clamp(1, 6236));
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFBDB5C2))),
        leading: const Icon(Icons.bookmark_border_rounded, color: wirdColor),
        title: Text(label, style: _latin.copyWith(fontSize: 12.5, color: _muted)),
        subtitle: Text('${ref.surah.number}. ${ref.surah.englishName}, verset ${ref.ayah}',
            style: _latin.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: _ink)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () async {
          final v = await pickVerse(context, title: label, initial: serial);
          if (v != null) onPicked(v);
        },
      ),
    );
  }

  InputDecoration _field(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  @override
  Widget build(BuildContext context) {
    final surahs = sl<MushafRepository>().surahs;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.wird == null ? 'Nouveau wird' : 'Modifier le wird', style: _latin),
        actions: [
          if (widget.wird != null)
            IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Type de pratique', style: _latin.copyWith(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in WirdKind.values)
              ChoiceChip(
                avatar: Icon(_icon(k), size: 18, color: _kind == k ? Colors.white : wirdColor),
                label: Text(k.label, style: _latin.copyWith(color: _kind == k ? Colors.white : _ink)),
                selected: _kind == k,
                selectedColor: wirdColor,
                showCheckmark: false,
                onSelected: (_) => setState(() => _kind = k),
              ),
          ]),
          const SizedBox(height: 16),
          TextField(controller: _title, decoration: _field('Nom', hint: _defaultTitle()), style: _latin),
          const SizedBox(height: 12),
          if (_kind == WirdKind.quranRead) ...[
            _verseTile('Début', _start, (v) => setState(() => _start = v)),
            const SizedBox(height: 8),
            _verseTile('Fin', _end, (v) => setState(() => _end = v)),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _end >= _start ? '${_end - _start + 1} versets' : 'La fin doit venir après le début.',
                style: _latin.copyWith(fontSize: 12.5, color: _end >= _start ? _muted : Colors.red.shade700),
              ),
            ),
          ],
          if (_kind != WirdKind.quranRead && _kind != WirdKind.quranMemorize)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: _goal,
                keyboardType: TextInputType.number,
                decoration: _field('Objectif (facultatif)', hint: 'ex. 10 leçons, 40 hadiths'),
                style: _latin,
              ),
            ),
          if (_kind == WirdKind.quranMemorize) ...[
            DropdownButtonFormField<int>(
              value: _surah,
              isExpanded: true,
              decoration: _field('Sourate'),
              items: [
                for (final s in surahs)
                  DropdownMenuItem(value: s.number, child: Text('${s.number}. ${s.englishName}', style: _latin)),
              ],
              onChanged: (v) => setState(() => _surah = v),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                    controller: _ayahFrom,
                    keyboardType: TextInputType.number,
                    decoration: _field('Du verset'),
                    style: _latin),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: _ayahTo,
                    keyboardType: TextInputType.number,
                    decoration: _field('Au verset'),
                    style: _latin),
              ),
            ]),
          ],
          if (_kind == WirdKind.lesson)
            DropdownButtonFormField<String>(
              value: _module,
              isExpanded: true,
              decoration: _field('Module'),
              items: [
                for (final e in _lessonModules.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value, style: _latin)),
              ],
              onChanged: (v) => setState(() => _module = v),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: _field(
              'Précision (facultatif)',
              hint: switch (_kind) {
                WirdKind.hadith => 'ex. Hadith n° 5 de an-Nawawī',
                WirdKind.lesson => 'ex. Leçon 3 : les ablutions',
                WirdKind.adhkar => 'ex. Adhkâr du matin',
                _ => 'ex. réviser avant de dormir',
              },
            ),
            style: _latin,
          ),
          const SizedBox(height: 20),
          Text('Jours', style: _latin.copyWith(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var d = 1; d <= 7; d++)
              GestureDetector(
                onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _days.contains(d) ? wirdColor : Colors.white,
                    border: Border.all(color: _days.contains(d) ? wirdColor : _line),
                  ),
                  child: Text(_dayLetters[d - 1],
                      style: _latin.copyWith(
                          fontWeight: FontWeight.w700, color: _days.contains(d) ? Colors.white : _ink)),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: Column(children: [
              SwitchListTile(
                value: _reminder,
                activeColor: wirdColor,
                title: const Text('Me le rappeler', style: _latin),
                subtitle: Text('Une notification aux jours choisis', style: _latin.copyWith(fontSize: 12.5)),
                onChanged: (v) => setState(() => _reminder = v),
              ),
              ListTile(
                enabled: _reminder,
                leading: const Icon(Icons.schedule_rounded),
                title: const Text('Heure du rappel', style: _latin),
                trailing: Text(
                  '${(_minutes ~/ 60).toString().padLeft(2, '0')}:${(_minutes % 60).toString().padLeft(2, '0')}',
                  style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: wirdColor),
                ),
                onTap: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
                  );
                  if (t != null) setState(() => _minutes = t.hour * 60 + t.minute);
                },
              ),
            ]),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: wirdColor, minimumSize: const Size.fromHeight(50)),
            onPressed: _save,
            child: const Text('Enregistrer', style: _latin),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Rappels quotidiens
// ---------------------------------------------------------------------------

class RemindersSettingsPage extends StatefulWidget {
  const RemindersSettingsPage({super.key});

  @override
  State<RemindersSettingsPage> createState() => _RemindersSettingsPageState();
}

class _RemindersSettingsPageState extends State<RemindersSettingsPage> {
  final _service = sl<NotificationService>();
  final Map<String, bool> _on = {};
  final Map<String, int> _min = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    for (final r in dailyReminders) {
      _on[r.id] = await _service.isEnabled(r);
      _min[r.id] = await _service.minutesOf(r);
    }
    if (mounted) setState(() {});
  }

  String _time(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        surfaceTintColor: Colors.transparent,
        title: const Text('Rappels quotidiens', style: _latin),
      ),
      body: _on.length < dailyReminders.length
          ? const Center(child: CircularProgressIndicator(color: wirdColor))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  'Chaque rappel arrive à sa propre heure. Touchez l\'heure pour la changer. '
                  'Les notifications fonctionnent même application fermée.',
                  style: _latin.copyWith(fontSize: 13, color: _muted, height: 1.4),
                ),
                const SizedBox(height: 12),
                for (final r in dailyReminders)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: Row(children: [
                        Expanded(
                          child: SwitchListTile(
                            value: _on[r.id]!,
                            activeColor: wirdColor,
                            title: Text(r.title, style: _latin.copyWith(fontWeight: FontWeight.w700)),
                            subtitle: Text(r.subtitle, style: _latin.copyWith(fontSize: 12.5)),
                            onChanged: (v) async {
                              setState(() => _on[r.id] = v);
                              if (v) await _service.requestPermission();
                              await _service.setReminder(r, enabled: v);
                            },
                          ),
                        ),
                        TextButton(
                          onPressed: !_on[r.id]!
                              ? null
                              : () async {
                                  final m = _min[r.id]!;
                                  final t = await showTimePicker(
                                    context: context,
                                    initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
                                  );
                                  if (t == null) return;
                                  setState(() => _min[r.id] = t.hour * 60 + t.minute);
                                  await _service.setReminder(r, minutes: t.hour * 60 + t.minute);
                                },
                          child: Text(_time(_min[r.id]!),
                              style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 8),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}
