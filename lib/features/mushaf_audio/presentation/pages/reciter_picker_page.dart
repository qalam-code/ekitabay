import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../data/reciter_repository.dart';
import '../providers/mushaf_audio_provider.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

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
    const quran = Color(0xFF006437);

    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Récitateur'),
      body: FutureBuilder<List<Reciter>>(
        future: _reciters,
        builder: (context, snap) {
          final all = snap.data ?? const <Reciter>[];
          final q = _query.toLowerCase();
          final list = all
              .where((r) => q.isEmpty || r.name.toLowerCase().contains(q) || r.arabicName.contains(_query))
              .toList();
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: HeroSearch(
                hero: PremiumHero(
                  color: quran,
                  medal: '',
                  kicker: 'Récitation · ${audio.riwayaName}',
                  title: audio.reciterName,
                  overlap: 24,
                ),
                search: PremiumSearchField(
                  hint: 'Rechercher un récitateur',
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
            ),
            if (!snap.hasData)
              const SliverToBoxAdapter(
                child: Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
              )
            else ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    // Liste complète pas encore reçue (connexion) : on peut réessayer.
                    if (all.length <= 1)
                      Container(
                        margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                        decoration: BoxDecoration(
                          color: P.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.red.shade300),
                        ),
                        child: Row(children: [
                          Icon(Icons.wifi_off_rounded, color: Colors.red.shade400, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                                'La liste complète des récitateurs n\'a pas pu être chargée. '
                                'Vérifiez votre connexion puis réessayez.',
                                style: latin.copyWith(fontSize: 12.5, color: P.ink)),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _reciters = sl<ReciterRepository>().hafsReciters()),
                            child: const Text('Réessayer', style: latin),
                          ),
                        ]),
                      ),
                    SectionTitle('${all.length} récitateurs'.toUpperCase(),
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text('Surlignage verset par verset pendant l\'écoute · « minutage précis » : '
                          'fichiers et minutage de quran.com ; les autres : mp3quran.net',
                          style: latin.copyWith(fontSize: 11.5, color: P.muted)),
                    ),
                  ]),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 24),
                sliver: SliverList.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final r = list[i];
                    final current = audio.reciter.readId == r.readId;
                    final initial = r.name.trim().isEmpty ? '?' : r.name.trim()[0].toUpperCase();
                    return PremiumTile(
                      selected: current,
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: current ? P.moduleBar(quran) : P.tone(quran).withValues(alpha: 0.12),
                          border: Border.all(color: P.gold, width: current ? 1.4 : 0.8),
                        ),
                        alignment: Alignment.center,
                        child: Text(initial,
                            style: latin.copyWith(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: current ? const Color(0xFFE8C46A) : P.tone(quran))),
                      ),
                      title: r.name,
                      subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (r.arabicName.isNotEmpty)
                          Text(r.arabicName,
                              textDirection: TextDirection.rtl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 16, color: P.muted)),
                        if (r.isEveryAyah)
                          Text('Minutage exact · verset par verset (EveryAyah)',
                              style: latin.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, color: P.tone(quran))),
                      ]),
                      trailing: GoldCheck(current),
                      onTap: () async {
                        await context.read<MushafAudioProvider>().setReciter(r);
                        if (context.mounted) Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ]);
        },
      ),
    );
  }
}
