import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/riwaya/riwaya_provider.dart';

import '../../../../injection_container.dart';
import '../../data/models/mushaf_models.dart';
import '../../data/mushaf_repository.dart';
import 'highlights_page.dart';
import 'mushaf_reader_page.dart';

/// Accueil : index des 114 sourates.
class SurahListPage extends StatelessWidget {
  const SurahListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final surahs = sl<MushafRepository>().surahs;
    final riwaya = context.watch<RiwayaProvider>().current;
    const latin = TextStyle(fontFamily: 'Roboto');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            const Text('AyahPainter', style: latin),
            if (riwaya != null)
              Text(riwaya.name,
                  style: latin.copyWith(fontSize: 12, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Mes surlignages',
            icon: const Icon(Icons.format_paint_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HighlightsPage()),
            ),
          ),
        ],
      ),
      body: ListView.separated(
        itemCount: surahs.length,
        separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
        itemBuilder: (context, i) => _SurahTile(
          surah: surahs[i],
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MushafReaderPage(initialPage: surahs[i].startPage),
            ),
          ),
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
    const green = Color(0xFF006437);
    const latin = TextStyle(fontFamily: 'Roboto');
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: green.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: green),
        ),
        alignment: Alignment.center,
        child: Text('${surah.number}',
            style: latin.copyWith(fontWeight: FontWeight.bold, color: green)),
      ),
      title: Text(surah.englishName,
          style: latin.copyWith(fontWeight: FontWeight.w600, fontSize: 16)),
      subtitle: Text(
        '${surah.revelationType} · ${surah.ayahCount} versets · page ${surah.startPage}',
        style: latin.copyWith(color: Colors.grey[600], fontSize: 12),
      ),
      trailing: Text(surah.name,
          style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 20, color: green)),
    );
  }
}
