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

Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
Color get _danger => P.tone(const Color(0xFFC62828));
const _latin = TextStyle(fontFamily: 'Montserrat');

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
      appBar: AppBar(flexibleSpace: const StarPattern(), 
        backgroundColor: P.bar,
        foregroundColor: P.onBar,
        surfaceTintColor: Colors.transparent,
        title: const Text('Stockage', style: _latin),
      ),
      body: FutureBuilder<List<_Entry>>(
        future: _entries,
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) return const Center(child: CircularProgressIndicator());
          final total = list.fold<int>(0, (s, e) => s + e.bytes);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Text('Données téléchargées : ${_size(total)}',
                  style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
              const SizedBox(height: 4),
              Text(
                'Touchez un élément pour voir son contenu. Ce que vous supprimez sera '
                'téléchargé de nouveau quand vous en aurez besoin.',
                style: _latin.copyWith(fontSize: 13, color: _muted, height: 1.4),
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                Text('Rien n\'a encore été téléchargé.', style: _latin.copyWith(color: _muted)),
              _EntryList(entries: list, names: _names!, onChanged: _reload),
            ],
          );
        },
      ),
    );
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
        appBar: AppBar(flexibleSpace: const StarPattern(), 
          backgroundColor: P.bar,
          foregroundColor: P.onBar,
          surfaceTintColor: Colors.transparent,
          title: Text(widget.names.of(widget.entry.path), style: _latin),
        ),
        body: FutureBuilder<List<_Entry>>(
          future: _entries,
          builder: (context, snap) {
            final list = snap.data;
            if (list == null) return const Center(child: CircularProgressIndicator());
            if (list.isEmpty) {
              return Center(child: Text('Dossier vide.', style: _latin.copyWith(color: _muted)));
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _EntryList(
                  entries: list,
                  names: widget.names,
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
  const _EntryList({required this.entries, required this.names, required this.onChanged});
  final List<_Entry> entries;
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
        title: Text('Supprimer « ${names.of(e.path)} » ?', style: _latin),
        content: Text(
          '${_size(e.bytes)} seront libérés. ${names.warning(e.path) ?? 'Ce contenu sera téléchargé de nouveau quand vous en aurez besoin.'}',
          style: _latin,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler', style: _latin)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _danger),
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
    return Material(
      color: P.card,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) Divider(height: 1, indent: 16, color: P.line),
          Builder(builder: (context) {
            final e = entries[i];
            final isDir = e.entity is Directory && e.path != 'tmp';
            final protected = names.protectedReason(e.path) != null;
            return ListTile(
              leading: Icon(names.icon(e.path, isDir), color: _muted),
              title: Text(names.of(e.path), style: _latin.copyWith(fontWeight: FontWeight.w600)),
              subtitle: Text(
                protected ? '${_size(e.bytes)} · en cours d\'utilisation' : _size(e.bytes),
                style: _latin.copyWith(fontSize: 12.5),
              ),
              onTap: isDir
                  ? () async {
                      final changed = await Navigator.push<bool>(
                          context, MaterialPageRoute(builder: (_) => _FolderPage(entry: e, names: names)));
                      if (changed == true) onChanged();
                    }
                  : null,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Supprimer',
                  icon: Icon(Icons.delete_outline_rounded, color: protected ? Colors.black26 : _danger),
                  onPressed: () => _delete(context, e),
                ),
                if (isDir) const Icon(Icons.chevron_right, color: Colors.black38),
              ]),
            );
          }),
        ],
      ]),
    );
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
    'mushaf': 'Pages du Mushaf',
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

  IconData icon(String path, bool isDir) {
    final top = path.split('/').first;
    return switch (top) {
      'mushaf' => Icons.menu_book_rounded,
      'audio' || 'timings3' || 'timings4' || 'tajwid_audio' => Icons.headphones_rounded,
      'texts' || 'tafsir' => Icons.translate_rounded,
      'hadith_v2' || 'usul' || 'fiqh' || 'arabic' || 'adhkar' => Icons.library_books_outlined,
      'recitation' => Icons.mic_none_rounded,
      'tmp' => Icons.share_outlined,
      _ => isDir ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
    };
  }

  /// Pages du Mushaf en cours d'utilisation : les supprimer empêcherait la lecture.
  String? protectedReason(String path) {
    final active = activeMushaf;
    if (active == null) return null;
    if (path == 'mushaf' || path == active || path.startsWith('$active/')) {
      return 'Ces pages sont utilisées pour lire le Mushaf : changez de riwaya avant de les supprimer.';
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
