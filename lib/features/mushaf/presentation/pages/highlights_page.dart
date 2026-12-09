import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../data/mushaf_repository.dart';
import '../providers/highlights_provider.dart';
import 'mushaf_reader_page.dart';
import '../../../../core/theme/palette.dart';

/// Liste des versets surlignés, dans l'ordre du Mushaf.
class HighlightsPage extends StatelessWidget {
  const HighlightsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HighlightsProvider>();
    final repo = sl<MushafRepository>();
    final serials = provider.highlights.keys.toList()..sort();
    const latin = TextStyle(fontFamily: 'Montserrat');

    return Scaffold(
      appBar: AppBar(flexibleSpace: const StarPattern(), title: const Text('Mes surlignages', style: latin)),
      body: serials.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aucun verset surligné.\nTouchez un verset dans le Mushaf pour le surligner.',
                  textAlign: TextAlign.center,
                  style: latin,
                ),
              ),
            )
          : ListView.separated(
              itemCount: serials.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final serial = serials[i];
                final ref = repo.refOf(serial);
                final page = repo.pageOf(serial);
                return ListTile(
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: provider.colorOf(serial),
                  ),
                  title: Text('${ref.surah.englishName} · verset ${ref.ayah}',
                      style: latin.copyWith(fontWeight: FontWeight.w600)),
                  subtitle: Text('Page $page', style: latin),
                  trailing: IconButton(
                    tooltip: 'Effacer',
                    icon: const Icon(Icons.close),
                    onPressed: () => provider.remove(serial),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          MushafReaderPage(initialPage: page, focusSerial: serial),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
