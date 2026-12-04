import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/notifications/notification_service.dart';
import '../../../../injection_container.dart';
import '../../../adhkar/presentation/pages/adhkar_home_page.dart';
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

  /// Ouvre le contenu du wird dans le bon module.
  void _open(BuildContext context) {
    Widget? page;
    switch (wird.kind) {
      case WirdKind.quranRead:
        page = MushafReaderPage(initialPage: (wird.pageFrom ?? 1).clamp(1, 604));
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
                    label: const Text('Ouvrir', style: _latin),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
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
  late final _pageFrom = TextEditingController(text: widget.wird?.pageFrom?.toString() ?? '');
  late final _pageTo = TextEditingController(text: widget.wird?.pageTo?.toString() ?? '');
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
    for (final c in [_title, _note, _pageFrom, _pageTo, _ayahFrom, _ayahTo]) {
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
      ..pageFrom = _kind == WirdKind.quranRead ? _int(_pageFrom)?.clamp(1, 604) : null
      ..pageTo = _kind == WirdKind.quranRead ? _int(_pageTo)?.clamp(1, 604) : null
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
          if (_kind == WirdKind.quranRead)
            Row(children: [
              Expanded(
                child: TextField(
                    controller: _pageFrom,
                    keyboardType: TextInputType.number,
                    decoration: _field('Page de début', hint: '1 à 604'),
                    style: _latin),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: _pageTo,
                    keyboardType: TextInputType.number,
                    decoration: _field('Page de fin'),
                    style: _latin),
              ),
            ]),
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
