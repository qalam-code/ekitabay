import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf/data/juz.dart';
import '../../../mushaf/data/mushaf_repository.dart';
import '../../../translation/presentation/providers/translation_provider.dart';
import '../../data/tafsir_repository.dart';
import '../tafsir_provider.dart';
import 'tafsir_settings_page.dart';
import '../../../../core/theme/fonts.dart';

/// Explication (tafsir) d'un verset, avec passage au verset précédent/suivant.
class TafsirPage extends StatefulWidget {
  const TafsirPage({super.key, required this.serial});

  final int serial;

  @override
  State<TafsirPage> createState() => _TafsirPageState();
}

class _TafsirPageState extends State<TafsirPage> {
  static const _latin = TextStyle(fontFamily: 'Roboto');
  static const _green = Color(0xFF006437);
  static const _lastSerial = 6236;

  late int _serial = widget.serial;
  Future<TafsirEntry>? _future;
  String? _slug;

  /// Tafsir choisi ici, le temps de la page (sans changer les paramètres).
  TafsirEdition? _override;

  static const _ibnKathirAr = TafsirRepository.defaultEdition;
  static const _ibnKathirEn =
      TafsirEdition('en-tafisr-ibn-kathir', 'Tafsir Ibn Kathir', 'Hafiz Ibn Kathir', 'English');

  void _load(TafsirEdition edition) {
    final ref = sl<MushafRepository>().refOf(_serial);
    _slug = edition.slug;
    _future = context
        .read<TafsirProvider>()
        .repository
        .ayah(edition.slug, ref.surah.number, ref.ayah);
  }

  void _go(int serial) {
    if (serial < 1 || serial > _lastSerial) return;
    setState(() {
      _serial = serial;
      _load(_override ?? context.read<TafsirProvider>().edition);
    });
  }

  @override
  Widget build(BuildContext context) {
    final setting = context.watch<TafsirProvider>().edition;
    final edition = _override ?? setting;
    if (_future == null || _slug != edition.slug) _load(edition);

    // Bascule rapide : le tafsir des paramètres, Ibn Kathir arabe et anglais.
    final choices = <TafsirEdition>[setting];
    for (final e in const [_ibnKathirAr, _ibnKathirEn]) {
      if (!choices.any((c) => c.slug == e.slug)) choices.add(e);
    }
    final tr = context.watch<TranslationProvider>();
    final ref = sl<MushafRepository>().refOf(_serial);
    final page = sl<MushafRepository>().pageOf(_serial);
    final dir = edition.isArabic ? TextDirection.rtl : TextDirection.ltr;

    return Scaffold(
      backgroundColor: const Color(0xFFFBF8F1),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tafsir · ${ref.surah.englishName} ${ref.surah.number}:${ref.ayah}',
                style: kTitleStyle.copyWith(fontSize: 17)),
            Text(edition.name, style: const TextStyle(fontFamily: 'Roboto', fontSize: 12, color: Colors.black54)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Changer de tafsir',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const TafsirSettingsPage())),
          ),
        ],
      ),
      body: Column(children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final e in choices)
                Padding(
                  padding: const EdgeInsets.only(right: 8, top: 6, bottom: 6),
                  child: ChoiceChip(
                    label: Text(
                        e.slug.contains('ibn-kathir')
                            ? 'Ibn Kathir · ${e.languageFr.toLowerCase()}'
                            : '${e.name} · ${e.languageFr.toLowerCase()}',
                        style: _latin),
                    selected: edition.slug == e.slug,
                    selectedColor: const Color(0xFFDCEBE1),
                    onSelected: (_) => setState(() {
                      _override = e.slug == setting.slug ? null : e;
                      _load(e);
                    }),
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: FutureBuilder<TafsirEntry>(
        future: _future,
        builder: (context, snap) {
          final children = <Widget>[
            // Le verset expliqué
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFECE6D8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Page $page · Juz ${juzOfPage(page)}',
                      style: _latin.copyWith(fontSize: 12, color: Colors.black54)),
                  if (tr.isReady) ...[
                    const SizedBox(height: 8),
                    Text('${tr.arabicOf(_serial)} ${arabicDigits(ref.ayah)}',
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontFamily: 'UthmanicHafs', fontSize: 23, height: 1.8)),
                    const SizedBox(height: 6),
                    Text(tr.translationOf(_serial),
                        style: _latin.copyWith(fontSize: 14, height: 1.45, color: Colors.black87)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ];

          if (snap.connectionState != ConnectionState.done) {
            children.add(const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            ));
          } else if (snap.hasError) {
            children.add(Column(children: [
              Text(
                'Impossible de charger le tafsir. Vérifiez votre connexion Internet.',
                textAlign: TextAlign.center,
                style: _latin.copyWith(color: Colors.red.shade700),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => setState(() => _load(edition)),
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer', style: _latin),
              ),
            ]));
          } else {
            final entry = snap.data!;
            if (entry.isGrouped) {
              children.add(Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'Ce commentaire porte sur un passage qui commence au verset ${entry.fromAyah} et inclut le verset ${entry.ayah}.',
                  style: _latin.copyWith(
                      fontSize: 12, fontStyle: FontStyle.italic, color: Colors.black54),
                ),
              ));
            }
            children.add(entry.text.isEmpty
                ? Text('Pas d\'explication pour ce verset dans ce tafsir.',
                    style: _latin.copyWith(color: Colors.black54))
                : SelectableText(
                    entry.text,
                    textDirection: dir,
                    textAlign: edition.isArabic ? TextAlign.right : TextAlign.left,
                    style: edition.isArabic
                        ? const TextStyle(fontSize: 19, height: 1.9, color: Colors.black)
                        : _latin.copyWith(fontSize: 16, height: 1.6, color: Colors.black87),
                  ));
            if (entry.text.isNotEmpty)
              children.add(Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(
                        text: '${entry.text}\n\n— ${edition.name}, '
                            '${ref.surah.englishName} ${ref.surah.number}:${ref.ayah}'));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Tafsir copié', style: _latin)));
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copier', style: _latin),
                ),
              ));
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: children,
          );
        },
      )),
      ]),
      // Verset précédent / suivant (sens arabe : le suivant à gauche)
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _serial < _lastSerial ? () => _go(_serial + 1) : null,
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Verset suivant', style: _latin),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: _serial > 1 ? () => _go(_serial - 1) : null,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Précédent', style: _latin),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
