import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/hilya_repository.dart';
import '../salaf_provider.dart';
import 'salaf_person_page.dart';

const salafTeal = Color(0xFF0F6E6E);
const _paper = Color(0xFFFBF8F1);
const _ink = Color(0xFF1E2A24);
const _muted = Color(0xFF5B6660);
const _latin = TextStyle(fontFamily: 'Roboto');
const salafArabic = TextStyle(fontSize: 20, height: 1.9, color: Colors.black);

/// Module Paroles des Salaf : Ḥilyat al-Awliyāʾ d'Abû Nuʿaym (texte arabe).
class SalafHomePage extends StatefulWidget {
  const SalafHomePage({super.key});

  @override
  State<SalafHomePage> createState() => _SalafHomePageState();
}

class _SalafHomePageState extends State<SalafHomePage> {
  String _query = '';
  bool? _downloaded;

  @override
  void initState() {
    super.initState();
    final p = context.read<SalafProvider>();
    p.repository.isDownloaded().then((d) {
      if (!mounted) return;
      setState(() => _downloaded = d);
      if (d) p.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<SalafProvider>();
    final persons = p.persons;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/salaf.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Paroles des Salaf', style: _latin),
        ]),
        actions: [
          if (persons != null)
            IconButton(
              tooltip: 'Mes favoris',
              icon: const Icon(Icons.star_rounded),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const SalafFavoritesPage())),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _BookCard(),
          if (persons == null) _loadingOrDownload(p) else ...[
            if (p.ofTheDay case final day?)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                child: _ReportCard(
                  person: day.$1,
                  index: day.$2,
                  header: 'PAROLE DU JOUR · ${day.$1.name}',
                  onOpenPerson: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => SalafPersonPage(person: day.$1))),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                textDirection: TextDirection.rtl,
                decoration: InputDecoration(
                  hintText: 'Chercher un nom (ex. الحسن البصري)',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE6E0D2)),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text('${persons.length} PERSONNES, DANS L\'ORDRE DU LIVRE',
                  style: _latin.copyWith(
                      fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: _muted)),
            ),
            for (final person in persons.where((x) =>
                _query.trim().isEmpty || _normalize(x.name).contains(_normalize(_query.trim()))))
              InkWell(
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => SalafPersonPage(person: person))),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: Color(0xFFECE6D8))),
                  ),
                  child: Row(children: [
                    SizedBox(
                      width: 40,
                      child: Text('${person.index + 1}',
                          style: _latin.copyWith(fontWeight: FontWeight.w700, color: salafTeal)),
                    ),
                    Expanded(
                      child: Text(person.name,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 18, color: _ink)),
                    ),
                    const SizedBox(width: 10),
                    Text('${person.reports.length}',
                        style: _latin.copyWith(fontSize: 12, color: _muted)),
                  ]),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// Comparaison sans voyelles ni variantes d'alif / hamza.
  static String _normalize(String s) => s
      .replaceAll(RegExp('[ً-ْٰ]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');

  Widget _loadingOrDownload(SalafProvider p) {
    if (p.isLoading) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Column(children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(
            p.receivedBytes > 0
                ? 'Téléchargement… ${(p.receivedBytes / 1048576).toStringAsFixed(1)} Mo'
                : 'Préparation du livre…',
            style: _latin.copyWith(color: _muted),
          ),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        if (p.errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(p.errorMessage!, style: _latin.copyWith(color: Colors.red.shade700)),
          ),
        if (_downloaded == false || p.errorMessage != null)
          FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: salafTeal, minimumSize: const Size.fromHeight(48)),
            onPressed: p.load,
            icon: const Icon(Icons.download_rounded),
            label: const Text('Télécharger le livre (≈ 5 Mo, une seule fois)', style: _latin),
          ),
      ]),
    );
  }
}

class _BookCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: salafTeal, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('حلية الأولياء وطبقات الأصفياء',
              textDirection: TextDirection.rtl,
              style: TextStyle(fontSize: 21, color: Color(0xFFF3E3B5))),
          const SizedBox(height: 4),
          Text('Ḥilyat al-Awliyāʾ · Abû Nuʿaym al-Aṣbahânî (m. 430 H)',
              style: _latin.copyWith(
                  fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
          const SizedBox(height: 6),
          Text(
            'Biographies et paroles des Compagnons, des Successeurs et des savants qui les ont '
            'suivis, rapportées avec leur chaîne de transmission. Texte arabe (sans traduction). '
            'Toutes les chaînes ne sont pas authentiques : en cas de doute, demandez à un savant.',
            style: _latin.copyWith(fontSize: 12.5, color: Colors.white70, height: 1.45),
          ),
        ],
      ),
    );
  }
}

/// Un récit : texte arabe, copier, partager, favori.
class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.person,
    required this.index,
    this.header,
    this.onOpenPerson,
  });

  final HilyaPerson person;
  final int index;
  final String? header;
  final VoidCallback? onOpenPerson;

  @override
  Widget build(BuildContext context) =>
      SalafReportCard(person: person, index: index, header: header, onOpenPerson: onOpenPerson);
}

/// Favoris.
class SalafFavoritesPage extends StatelessWidget {
  const SalafFavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final favs = context.watch<SalafProvider>().favorites;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(backgroundColor: _paper, title: const Text('Mes favoris', style: _latin)),
      body: favs.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('Touchez l\'étoile d\'un récit pour le garder ici.',
                    textAlign: TextAlign.center, style: _latin.copyWith(color: _muted)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                for (final f in favs)
                  SalafReportCard(person: f.$1, index: f.$2, header: f.$1.name),
              ],
            ),
    );
  }
}
