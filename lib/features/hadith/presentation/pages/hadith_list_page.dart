import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../hadith_provider.dart';
import 'hadith_page.dart';

const _blue = Color(0xFF1F4E79);
const _paper = Color(0xFFFBF8F1);
const _ink = Color(0xFF1E2A24);
const _muted = Color(0xFF5B6660);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Module Hadith : liste des hadiths du recueil et progression.
class HadithListPage extends StatefulWidget {
  const HadithListPage({super.key});

  @override
  State<HadithListPage> createState() => _HadithListPageState();
}

class _HadithListPageState extends State<HadithListPage> {
  @override
  void initState() {
    super.initState();
    final p = context.read<HadithProvider>();
    if (p.hadiths == null) p.load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<HadithProvider>();
    final list = p.hadiths;

    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        title: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset('assets/branding/modules/hadith.png', width: 32, height: 32),
          ),
          const SizedBox(width: 10),
          const Text('Hadith', style: _latin),
        ]),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Langue de la traduction',
            icon: const Icon(Icons.translate_rounded),
            initialValue: p.language,
            onSelected: p.setLanguage,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'fr', child: Text('Français', style: _latin)),
              PopupMenuItem(value: 'en', child: Text('Anglais', style: _latin)),
            ],
          ),
        ],
      ),
      body: list == null
          ? Center(
              child: p.errorMessage != null
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(p.errorMessage!,
                            textAlign: TextAlign.center,
                            style: _latin.copyWith(color: Colors.red.shade700)),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: p.load,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Réessayer', style: _latin),
                        ),
                      ]),
                    )
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text('Téléchargement du recueil…', style: _latin.copyWith(color: _muted)),
                    ]),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _Progress(memorized: p.memorizedCount, learning: p.learningCount, total: list.length),
                for (final h in list)
                  InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => HadithPage(initialNumber: h.number)),
                    ),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: Color(0xFFECE6D8))),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE6EEF6),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text('${h.number}',
                                style: _latin.copyWith(fontWeight: FontWeight.w700, color: _blue)),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(h.translation,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: _latin.copyWith(fontSize: 14, color: _ink, height: 1.35)),
                          ),
                          const SizedBox(width: 8),
                          _StatusDot(status: p.statusOf(h.number)),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Source : hadith-api (github.com/fawazahmed0/hadith-api). '
                    'Le recueil est téléchargé une fois puis gardé sur l\'appareil.',
                    style: _latin.copyWith(fontSize: 12, color: _muted),
                  ),
                ),
              ],
            ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.memorized, required this.learning, required this.total});
  final int memorized;
  final int learning;
  final int total;

  @override
  Widget build(BuildContext context) {
    final p = context.read<HadithProvider>();
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(p.collection.title,
                  style: _latin.copyWith(
                      fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
            Text(p.collection.arabicTitle,
                textDirection: TextDirection.rtl,
                style: const TextStyle(fontSize: 18, color: Color(0xFFF3E3B5))),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : memorized / total,
              minHeight: 6,
              color: const Color(0xFFE8C46A),
              backgroundColor: Colors.white24,
            ),
          ),
          const SizedBox(height: 8),
          Text('$memorized mémorisé${memorized > 1 ? 's' : ''} · $learning en cours · $total hadiths',
              style: _latin.copyWith(fontSize: 13, color: Colors.white70)),
        ],
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});
  final HifzStatus status;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case HifzStatus.memorized:
        return const Icon(Icons.check_circle_rounded, color: Color(0xFF2E8A5C), size: 22);
      case HifzStatus.learning:
        return const Icon(Icons.timelapse_rounded, color: Color(0xFFB88A2E), size: 22);
      case HifzStatus.fresh:
        return const Icon(Icons.circle_outlined, color: Colors.black26, size: 22);
    }
  }
}
