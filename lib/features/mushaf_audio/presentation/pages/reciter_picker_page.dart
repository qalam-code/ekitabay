import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../data/reciter_repository.dart';
import '../providers/mushaf_audio_provider.dart';
import '../../../../core/theme/palette.dart';

/// Choix du récitateur (Hafs, avec surlignage verset par verset).
class ReciterPickerPage extends StatefulWidget {
  const ReciterPickerPage({super.key});

  @override
  State<ReciterPickerPage> createState() => _ReciterPickerPageState();
}

class _ReciterPickerPageState extends State<ReciterPickerPage> {
  late Future<List<Reciter>> _reciters = sl<ReciterRepository>().hafsReciters();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<MushafAudioProvider>();
    const latin = TextStyle(fontFamily: 'Roboto');

    return Scaffold(
      appBar: AppBar(flexibleSpace: const StarPattern(), title: const Text('Récitateur', style: latin)),
      body: FutureBuilder<List<Reciter>>(
        future: _reciters,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final q = _query.toLowerCase();
          final list = snap.data!
              .where((r) => q.isEmpty || r.name.toLowerCase().contains(q) || r.arabicName.contains(_query))
              .toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Rechercher un récitateur',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Text(
                  '${snap.data!.length} récitateurs avec surlignage verset par verset (source : mp3quran.net).',
                  style: latin.copyWith(fontSize: 12, color: P.muted),
                ),
              ),
              // Liste complète pas encore reçue (connexion) : on peut réessayer.
              if (snap.data!.length <= 1)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(children: [
                    Expanded(
                      child: Text(
                          'La liste complète n\'a pas pu être chargée. Vérifiez la connexion.'
                          '${sl<ReciterRepository>().lastError == null ? '' : '\n(${sl<ReciterRepository>().lastError})'}',
                          style: latin.copyWith(fontSize: 12.5, color: P.ink)),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _reciters = sl<ReciterRepository>().hafsReciters()),
                      child: const Text('Réessayer', style: latin),
                    ),
                  ]),
                ),
              Expanded(
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final r = list[i];
                    final current = audio.reciter.readId == r.readId;
                    return ListTile(
                      title: Text(r.name, style: latin.copyWith(fontWeight: FontWeight.w600)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(r.arabicName,
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(fontFamily: 'UthmanicHafs', fontSize: 16)),
                          const SizedBox(width: 10),
                          Icon(current ? Icons.check_circle : Icons.radio_button_unchecked,
                              color: current ? const Color(0xFF006437) : Colors.black26),
                        ],
                      ),
                      onTap: () async {
                        await context.read<MushafAudioProvider>().setReciter(r);
                        if (context.mounted) Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
