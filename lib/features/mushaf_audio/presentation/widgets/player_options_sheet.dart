import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../mushaf/data/models/mushaf_models.dart';
import '../providers/mushaf_audio_provider.dart';
import 'player_settings_section.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';
import '../pages/reciter_picker_page.dart';

/// Fenêtre « Lecteur » : répétition d'une plage de versets, répétition de
/// chaque verset, pause et vitesse. S'ouvre depuis la barre audio ou depuis
/// la palette d'un verset ; la plage proposée part du verset [ref].
Future<void> showPlayerOptionsSheet(BuildContext context, {required AyahRef ref}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: P.bg,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: P.gold, width: 1.2),
    ),
    builder: (_) => _PlayerOptionsSheet(ref: ref),
  );
}

class _PlayerOptionsSheet extends StatefulWidget {
  const _PlayerOptionsSheet({required this.ref});
  final AyahRef ref;

  @override
  State<_PlayerOptionsSheet> createState() => _PlayerOptionsSheetState();
}

class _PlayerOptionsSheetState extends State<_PlayerOptionsSheet> {
  static const _latin = TextStyle(fontFamily: 'Roboto');
  static Color get _green => P.tone(const Color(0xFF006437));

  late int _from;
  late int _to;

  MushafSurah get _surah => widget.ref.surah;

  @override
  void initState() {
    super.initState();
    final audio = context.read<MushafAudioProvider>();
    final first = _surah.firstSerial;
    final last = first + _surah.ayahCount - 1;
    // Plage en cours dans cette sourate : on la reprend ; sinon 5 versets à partir d'ici.
    if (audio.hasRange && audio.rangeStart! >= first && audio.rangeEnd! <= last) {
      _from = audio.rangeStart! - first + 1;
      _to = audio.rangeEnd! - first + 1;
    } else {
      _from = widget.ref.ayah;
      // par défaut jusqu'au dernier verset de la sourate
      _to = _surah.ayahCount;
    }
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: SectionTitle(text.toUpperCase()),
      );

  /// Carte du récitateur : bandeau vert étoilé, médaillon doré, « Changer ».
  Widget _reciterCard(MushafAudioProvider audio) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          decoration: BoxDecoration(
            color: P.bar,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x88E8D3A6), width: 0.8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            const Positioned.fill(child: StarPattern()),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Row(children: [
                const StarMedal(label: '', color: Color(0xFF006437), gold: true, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('◆ RÉCITATEUR',
                        style: _latin.copyWith(
                            fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 1.4,
                            color: const Color(0xFFE8D3A6))),
                    Text(audio.reciterName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _latin.copyWith(fontSize: 15.5, fontWeight: FontWeight.w700, color: P.onBar)),
                    Text(audio.riwayaName,
                        style: _latin.copyWith(fontSize: 12, color: const Color(0xFFE8D3A6))),
                  ]),
                ),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: P.onBar,
                    side: const BorderSide(color: Color(0xFFC9A55C)),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const ReciterPickerPage())),
                  child: const Text('Changer', style: _latin),
                ),
              ]),
            ),
          ]),
        ),
      );

  Widget _ayahPicker(String label, int value, int min, ValueChanged<int> onChanged) {
    return Expanded(
      child: DropdownButtonFormField<int>(
        value: value,
        isExpanded: true,
        dropdownColor: P.card,
        borderRadius: BorderRadius.circular(14),
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          filled: true,
          fillColor: P.card,
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: P.goldLine)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: P.gold, width: 1.5)),
        ),
        items: [
          for (var a = min; a <= _surah.ayahCount; a++)
            DropdownMenuItem(value: a, child: Text('Verset $a', style: _latin)),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<MushafAudioProvider>();
    final settings = audio.settings;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text('Lecteur',
                    style: _latin.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: P.ink)),
              ),
              _reciterCard(audio),

              // --- plage de versets ---
              _title('Répéter · ${_surah.englishName}'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Row(children: [
                  _ayahPicker('Du', _from, 1, (v) => setState(() {
                        _from = v;
                        if (_to < v) _to = v;
                      })),
                  const SizedBox(width: 12),
                  _ayahPicker('Au', _to, _from, (v) => setState(() => _to = v)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text('Nombre de passages',
                    style: _latin.copyWith(fontSize: 13, color: P.muted)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: GoldChoices<int>(
                  values: const [1, 2, 3, 5, 10, 0],
                  selected: settings.rangeRepeat,
                  label: (r) => r == 0 ? '∞' : '$r×',
                  onSelected: (r) => audio.updateSettings(settings.copyWith(rangeRepeat: r)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  GoldButton(
                    icon: Icons.repeat_rounded,
                    label: 'Lancer la plage',
                    arrow: false,
                    onTap: () {
                      final first = _surah.firstSerial;
                      audio.playRange(first + _from - 1, first + _to - 1,
                          repeat: settings.rangeRepeat);
                      Navigator.pop(context);
                    },
                  ),
                  if (audio.hasRange) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _green,
                        side: BorderSide(color: P.goldLine),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: audio.cancelRange,
                      icon: const Icon(Icons.repeat_on_rounded),
                      label: const Text('Arrêter la répétition', style: _latin),
                    ),
                  ],
                ]),
              ),

              // --- réglages généraux ---
              _title('Lecture'),
              const PlayerSettingsSection(),
            ],
          ),
        ),
      ),
    );
  }
}
