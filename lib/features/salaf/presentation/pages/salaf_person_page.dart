import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/hilya_repository.dart';
import '../salaf_provider.dart';
import 'salaf_home_page.dart' show salafTeal, salafArabic;

const _paper = Color(0xFFFBF8F1);
const _muted = Color(0xFF5B6660);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Tous les récits rapportés au sujet d'une personne.
class SalafPersonPage extends StatelessWidget {
  const SalafPersonPage({super.key, required this.person});
  final HilyaPerson person;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        title: Text(person.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.rtl,
            style: const TextStyle(fontSize: 18)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: person.reports.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                  '${person.reports.length} récit${person.reports.length > 1 ? 's' : ''} · '
                  'n° ${person.index + 1} dans la Ḥilya',
                  style: _latin.copyWith(fontSize: 12, color: _muted)),
            );
          }
          return SalafReportCard(person: person, index: i - 1);
        },
      ),
    );
  }
}

/// Un récit : texte arabe (sélectionnable), copier, partager, favori.
class SalafReportCard extends StatelessWidget {
  const SalafReportCard({
    super.key,
    required this.person,
    required this.index,
    this.header,
    this.onOpenPerson,
  });

  final HilyaPerson person;
  final int index;
  final String? header;
  final VoidCallback? onOpenPerson;

  String get _citation =>
      '${person.reports[index]}\n\n— حلية الأولياء لأبي نعيم، ترجمة ${person.name}';

  @override
  Widget build(BuildContext context) {
    final p = context.watch<SalafProvider>();
    final fav = p.isFavorite(person.index, index);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFECE6D8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4, right: 8),
              child: Text(header!,
                  textDirection: TextDirection.rtl,
                  style: _latin.copyWith(
                      fontSize: 12, fontWeight: FontWeight.w700, color: salafTeal)),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SelectableText(person.reports[index],
                textDirection: TextDirection.rtl, textAlign: TextAlign.right, style: salafArabic),
          ),
          Row(children: [
            if (onOpenPerson != null)
              TextButton(
                onPressed: onOpenPerson,
                child: Text('Voir tous ses récits', style: _latin.copyWith(color: salafTeal)),
              ),
            const Spacer(),
            IconButton(
              tooltip: 'Copier',
              icon: const Icon(Icons.copy_rounded, size: 20),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _citation));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Récit copié', style: _latin)));
              },
            ),
            IconButton(
              tooltip: 'Partager',
              icon: const Icon(Icons.share_rounded, size: 20),
              onPressed: () => SharePlus.instance.share(ShareParams(text: _citation)),
            ),
            IconButton(
              tooltip: fav ? 'Retirer des favoris' : 'Ajouter aux favoris',
              icon: Icon(fav ? Icons.star_rounded : Icons.star_border_rounded,
                  color: fav ? const Color(0xFFB88A2E) : null),
              onPressed: () => p.toggleFavorite(person.index, index),
            ),
          ]),
        ],
      ),
    );
  }
}
