import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../../../core/riwaya/riwaya_config.dart';
import '../../../../core/riwaya/riwaya_provider.dart';
import '../../../../injection_container.dart';
import '../../../hadith/data/hadith_repository.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../../translation/data/translation_repository.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';
import '../../../mushaf/data/mushaf_text_repository.dart';

Color get _paper => P.bg;
Color get _muted => P.muted;
Color get _danger => P.tone(const Color(0xFFC62828));
const _latin = TextStyle(fontFamily: 'Roboto');

/// Tout ce que l'application a téléchargé : taille de chaque élément et
/// suppression pour libérer de la place. Ce qui est supprimé sera
/// téléchargé de nouveau la prochaine fois qu'on en aura besoin.
class StoragePage extends StatefulWidget {
  const StoragePage({super.key});

  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  late Future<List<_Entry>> _entries = _scanRoot();
  _Names? _names;

  Future<List<_Entry>> _scanRoot() async {
    final support = await getApplicationSupportDirectory();
    final temp = await getTemporaryDirectory();
    _names ??= await _Names.load(support);
    final list = <_Entry>[
      for (final e in await _list(support, '')) e,
      if (await temp.exists()) _Entry(temp, 'tmp', await _sizeOf(temp)),
    ]..removeWhere((e) => e.bytes == 0);
    list.sort((a, b) => b.bytes.compareTo(a.bytes));
    return list;
  }

  void _reload() => setState(() => _entries = _scanRoot());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: premiumAppBar('Stockage'),
      body: FutureBuilder<List<_Entry>>(
        future: _entries,
        builder: (context, snap) {
          final list = snap.data;
          final total = (list ?? const <_Entry>[]).fold<int>(0, (s, e) => s + e.bytes);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              PremiumHero(
                color: const Color(0xFF3A4A6B),
                medal: '',
                kicker: 'Données téléchargées',
                title: list == null ? 'Calcul en cours…' : _size(total),
                overlap: list == null || list.isEmpty ? 0 : 34,
              ),
              if (list == null)
                const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
              else if (list.isEmpty)
                const PremiumEmpty(
                  icon: Icons.cloud_download_outlined,
                  title: 'Rien n\'a encore été téléchargé',
                  text: 'Les pages, récitations et textes téléchargés apparaîtront ici.',
                )
              else ...[
                OverlapCard(
                  overlap: 34,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: _Breakdown(entries: list, names: _names!, total: total),
                ),
                Transform.translate(
                  offset: const Offset(0, -22),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SectionTitle('${list.length} ÉLÉMENTS', padding: const EdgeInsets.fromLTRB(16, 0, 16, 6)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Text(
                        'Touchez un élément pour voir son contenu. Ce que vous supprimez sera '
                        'téléchargé de nouveau quand vous en aurez besoin.',
                        style: _latin.copyWith(fontSize: 12.5, color: _muted, height: 1.4),
                      ),
                    ),
                    _EntryList(entries: list, names: _names!, total: total, onChanged: _reload),
                  ]),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Répartition de la place : barre en couleurs et légende des plus gros éléments.
class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.entries, required this.names, required this.total});
  final List<_Entry> entries;
  final _Names names;
  final int total;

  @override
  Widget build(BuildContext context) {
    final top = entries.take(4).toList();
    final rest = total - top.fold<int>(0, (s, e) => s + e.bytes);
    final parts = <(Color, int, String)>[
      for (final e in top) (names.color(e.path), e.bytes, names.of(e.path)),
      if (rest > 0) (P.muted.withValues(alpha: 0.5), rest, 'Autres'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: SizedBox(
          height: 10,
          child: Row(children: [
            for (final p in parts)
              Expanded(
                flex: total == 0 ? 1 : (p.$2 * 1000 ~/ total).clamp(1, 1000),
                child: Container(
                  color: p.$1,
                  margin: const EdgeInsetsDirectional.only(end: 1.5),
                ),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      for (final p in parts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2.5),
          child: Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: p.$1, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(p.$3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _latin.copyWith(fontSize: 12.5, color: P.ink)),
            ),
            Text(_size(p.$2), style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: P.ink)),
          ]),
        ),
    ]);
  }
}

/// Contenu d'un dossier (récitateur, recueils…), élément par élément.
class _FolderPage extends StatefulWidget {
  const _FolderPage({required this.entry, required this.names});
  final _Entry entry;
  final _Names names;

  @override
  State<_FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<_FolderPage> {
  late Future<List<_Entry>> _entries = _scan();
  bool _changed = false;

  Future<List<_Entry>> _scan() async {
    final list = await _list(widget.entry.entity as Directory, widget.entry.path);
    list.removeWhere((e) => e.bytes == 0);
    list.sort((a, b) => widget.entry.path == 'audio' || widget.entry.path.startsWith('audio/')
        ? a.path.compareTo(b.path)
        : b.bytes.compareTo(a.bytes));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        backgroundColor: _paper,
        appBar: premiumAppBar(widget.names.of(widget.entry.path)),
        body: FutureBuilder<List<_Entry>>(
          future: _entries,
          builder: (context, snap) {
            final list = snap.data;
            final total = (list ?? const <_Entry>[]).fold<int>(0, (s, e) => s + e.bytes);
            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                PremiumHero(
                  color: const Color(0xFF3A4A6B),
                  medal: '',
                  kicker: widget.names.of(widget.entry.path.split('/').first),
                  title: list == null
                      ? 'Calcul en cours…'
                      : '${_size(total)} · ${list.length} ${list.length > 1 ? 'éléments' : 'élément'}',
                  overlap: 0,
                ),
                const SizedBox(height: 14),
                if (list == null)
                  const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
                else if (list.isEmpty)
                  const PremiumEmpty(icon: Icons.folder_open_rounded, title: 'Dossier vide', text: 'Plus rien à libérer ici.')
                else
                  _EntryList(
                    entries: list,
                    names: widget.names,
                    total: total,
                    onChanged: () => setState(() {
                      _changed = true;
                      _entries = _scan();
                    }),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EntryList extends StatelessWidget {
  const _EntryList({required this.entries, required this.names, required this.total, required this.onChanged});
  final List<_Entry> entries;
  final int total;
  final _Names names;
  final VoidCallback onChanged;

  Future<void> _delete(BuildContext context, _Entry e) async {
    final protected = names.protectedReason(e.path);
    if (protected != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(protected, style: _latin)));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: P.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: P.gold, width: 1),
        ),
        icon: Icon(Icons.delete_outline_rounded, color: _danger, size: 30),
        title: Text('Supprimer « ${names.of(e.path)} » ?',
            textAlign: TextAlign.center,
            style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: P.ink)),
        content: Text(
          '${_size(e.bytes)} seront libérés. ${names.warning(e.path) ?? 'Ce contenu sera téléchargé de nouveau quand vous en aurez besoin.'}',
          textAlign: TextAlign.center,
          style: _latin.copyWith(fontSize: 14, height: 1.4, color: _muted),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler', style: _latin)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _danger, shape: const StadiumBorder()),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: _latin),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    // L'audio en cours de lecture peut venir du dossier supprimé.
    if (e.path == 'audio' || e.path.startsWith('audio/')) {
      await context.read<MushafAudioProvider>().stop();
    }
    try {
      if (e.path == 'tmp') {
        // On vide le dossier temporaire sans le supprimer lui-même.
        for (final c in (e.entity as Directory).listSync()) {
          try {
            c.deleteSync(recursive: true);
          } catch (_) {}
        }
      } else {
        await e.entity.delete(recursive: true);
      }
    } catch (_) {}
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_size(e.bytes)} libérés', style: _latin)));
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (final e in entries)
        Builder(builder: (context) {
          final isDir = e.entity is Directory && e.path != 'tmp';
          final protected = names.protectedReason(e.path) != null;
          final color = names.color(e.path);
          final share = total == 0 ? 0.0 : e.bytes / total;
          return PremiumTile(
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: P.dark ? 0.3 : 0.14),
                border: Border.all(color: P.gold, width: 0.8),
              ),
              child: Icon(names.icon(e.path, isDir), color: P.tone(color), size: 21),
            ),
            title: names.of(e.path),
            subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(_size(e.bytes),
                    style: _latin.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: _muted)),
                if (protected) ...[const SizedBox(width: 6), const StatusTag('En cours d\'utilisation')],
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: share.clamp(0.02, 1.0),
                  minHeight: 3,
                  color: color,
                  backgroundColor: P.line,
                ),
              ),
            ]),
            onTap: isDir
                ? () async {
                    final changed = await Navigator.push<bool>(
                        context, MaterialPageRoute(builder: (_) => _FolderPage(entry: e, names: names)));
                    if (changed == true) onChanged();
                  }
                : null,
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _delete(context, e),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: protected ? P.line : _danger.withValues(alpha: 0.6)),
                  ),
                  child: Icon(Icons.delete_outline_rounded,
                      size: 19, color: protected ? P.muted.withValues(alpha: 0.5) : _danger),
                ),
              ),
              if (isDir) ...[const SizedBox(width: 4), Icon(Icons.chevron_right_rounded, color: P.gold)],
            ]),
          );
        }),
    ]);
  }
}

// --- parcours des fichiers ---

class _Entry {
  _Entry(this.entity, this.path, this.bytes);
  final FileSystemEntity entity;
  final String path; // chemin relatif (« audio/123/002.mp3 »)
  final int bytes;
}

Future<List<_Entry>> _list(Directory dir, String prefix) async {
  if (!await dir.exists()) return [];
  final out = <_Entry>[];
  await for (final e in dir.list(followLinks: false)) {
    final name = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
    if (name.startsWith('flutter_') || name == 'flutter_assets') continue;
    final path = prefix.isEmpty ? name : '$prefix/$name';
    out.add(_Entry(e, path, await _sizeOf(e)));
  }
  return out;
}

Future<int> _sizeOf(FileSystemEntity e) async {
  try {
    if (e is File) return await e.length();
    if (e is Directory) {
      var total = 0;
      await for (final f in e.list(recursive: true, followLinks: false)) {
        if (f is File) {
          try {
            total += await f.length();
          } catch (_) {}
        }
      }
      return total;
    }
  } catch (_) {}
  return 0;
}

String _size(int b) {
  if (b >= 1024 * 1024 * 1024) return '${(b / (1024 * 1024 * 1024)).toStringAsFixed(2)} Go';
  if (b >= 1024 * 1024) return '${(b / (1024 * 1024)).toStringAsFixed(1)} Mo';
  return '${(b / 1024).ceil()} Ko';
}

// --- noms lisibles ---

class _Names {
  _Names(this.reciters, this.translations, this.activeMushaf);

  final Map<String, String> reciters; // readId -> nom
  final Map<String, String> translations; // id d'édition -> nom
  final String? activeMushaf; // dossier des pages en cours d'utilisation

  static Future<_Names> load(Directory support) async {
    final reciters = <String, String>{};
    try {
      final f = File('${support.path}/reciters_hafs.json');
      if (await f.exists()) {
        for (final r in json.decode(await f.readAsString()) as List) {
          reciters['${r['readId']}'] = '${r['name']}';
        }
      }
    } catch (_) {}
    final translations = <String, String>{
      for (final e in TranslationRepository.extraEditions) e.id: e.englishName,
    };
    try {
      final f = File('${support.path}/texts/editions.json');
      if (await f.exists()) {
        for (final e in json.decode(await f.readAsString()) as List) {
          translations['${e['id'] ?? e['identifier']}'] = '${e['englishName'] ?? e['name']}';
        }
      }
    } catch (_) {}
    RiwayaConfig? current;
    try {
      current = sl<RiwayaProvider>().current;
    } catch (_) {}
    return _Names(reciters, translations, current == null ? null : 'mushaf/${current.assetsVersion}');
  }

  static const _top = {
    'mushaf_text': 'Ancien Mushaf 1441 (remplacé par celui de 1405)',
    'mushaf_text_v1': 'Mushaf (texte et polices)',
    'mushaf': 'Anciennes images du Mushaf (inutiles, peuvent être supprimées)',
    'audio': 'Récitations audio',
    'timings4': 'Minutage des versets',
    'timings3': 'Ancien minutage (inutile, peut être supprimé)',
    'texts': 'Textes et traductions du Coran',
    'hadith_v2': 'Recueils de hadiths',
    'recitation': 'IA de récitation (Mémorisation)',
    'tafsir': 'Tafsirs',
    'tajwid': 'Tajwid : versets colorés',
    'tajwid_audio': 'Tajwid : exemples audio',
    'usul': 'Textes de Uṣūl',
    'arabic': 'Module Arabe',
    'fiqh': 'Module Fiqh',
    'adhkar': 'Invocations (Ḥiṣn al-Muslim)',
    'reciters_hafs.json': 'Liste des récitateurs',
    'tmp': 'Fichiers temporaires (partages)',
  };

  String of(String path) {
    final parts = path.split('/');
    if (parts.length == 1) return _top[path] ?? path;
    final name = parts.last;
    final base = name.replaceAll(RegExp(r'\.(json|mp3|bin|txt)$'), '');
    switch (parts.first) {
      case 'audio':
      case 'timings3':
      case 'timings4':
        if (parts.length == 2) return reciters[name] ?? 'Récitateur $name';
        final n = int.tryParse(base);
        if (n != null && n >= 1 && n <= 114) {
          final surahs = sl<MushafRepository>().surahs;
          return surahs.length >= n ? 'Sourate $n · ${surahs[n - 1].englishName}' : 'Sourate $n';
        }
        return name;
      case 'mushaf':
        for (final r in RiwayaConfig.all) {
          if (name == r.assetsVersion) return r.name;
        }
        return name;
      case 'texts':
        if (base == TranslationRepository.arabicEdition) return 'Texte arabe du Coran';
        if (base == TranslationRepository.transliterationEdition) return 'Translittération';
        if (base == 'editions') return 'Liste des traductions';
        return translations[base] ?? base;
      case 'hadith_v2':
        final m = RegExp(r'^(ara|fra|eng)-(.+)$').firstMatch(base);
        if (m == null) return base;
        final lang = switch (m.group(1)) { 'ara' => 'arabe', 'fra' => 'français', _ => 'anglais' };
        final id = m.group(2)!;
        final c = HadithRepository.all.where((c) => c.id == id);
        return '${c.isEmpty ? id : c.first.title} ($lang)';
      case 'recitation':
        if (base.contains('base')) return 'Modèle « Précis »';
        if (base.contains('tiny')) return 'Modèle « Rapide »';
        return name;
    }
    return name;
  }

  /// Couleur du module auquel appartient l'élément.
  Color color(String path) => switch (path.split('/').first) {
        'mushaf' || 'mushaf_text' || 'mushaf_text_v1' || 'audio' || 'timings3' || 'timings4' || 'texts' || 'tafsir' ||
        'reciters_hafs.json' =>
          const Color(0xFF006437),
        'hadith_v2' => const Color(0xFF1F4E79),
        'usul' => const Color(0xFF3A4A6B),
        'arabic' => const Color(0xFF5B6B2E),
        'fiqh' => const Color(0xFF2F5D62),
        'adhkar' => const Color(0xFF7A4E12),
        'recitation' => const Color(0xFF4B3B8F),
        'tajwid' || 'tajwid_audio' => const Color(0xFF8E2F3C),
        _ => const Color(0xFF8A8F8C),
      };

  IconData icon(String path, bool isDir) {
    final top = path.split('/').first;
    return switch (top) {
      'mushaf' || 'mushaf_text' || 'mushaf_text_v1' => Icons.menu_book_rounded,
      'audio' || 'timings3' || 'timings4' || 'tajwid_audio' => Icons.headphones_rounded,
      'texts' || 'tafsir' => Icons.translate_rounded,
      'hadith_v2' || 'usul' || 'fiqh' || 'arabic' || 'adhkar' => Icons.library_books_outlined,
      'recitation' => Icons.mic_none_rounded,
      'tmp' => Icons.share_outlined,
      _ => isDir ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
    };
  }

  /// Mushaf en texte : le supprimer empêcherait la lecture hors ligne.
  /// (Les anciennes images du Mushaf ne servent plus : on peut les supprimer.)
  String? protectedReason(String path) {
    if ((path == 'mushaf_text' || path.startsWith('mushaf_text/')) && !sl<MushafTextRepository>().isV1) {
      return 'Ces pages servent à lire le Mushaf : elles ne peuvent pas être supprimées.';
    }
    // Mushaf de 1405 : protégé seulement s'il est l'édition affichée.
    if ((path == 'mushaf_text_v1' || path.startsWith('mushaf_text_v1/')) && sl<MushafTextRepository>().isV1) {
      return 'Ces pages servent à lire le Mushaf : elles ne peuvent pas être supprimées.';
    }
    return null;
  }

  String? warning(String path) {
    if (path == 'recitation' || path.startsWith('recitation/')) {
      return 'La vérification de la récitation (Mémorisation) devra retélécharger son modèle.';
    }
    if (path == 'audio' || path.startsWith('audio/')) {
      return 'Ces sourates seront téléchargées de nouveau à la prochaine écoute.';
    }
    return null;
  }
}
