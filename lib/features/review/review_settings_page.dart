import 'package:flutter/material.dart';

import '../../core/notifications/notification_service.dart';
import '../../core/review/review_store.dart';
import '../../core/theme/palette.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../injection_container.dart';

const _green = Color(0xFF006437);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Réglages des révisions : rythme, modules inclus et rappel du soir.
class ReviewSettingsPage extends StatefulWidget {
  const ReviewSettingsPage({super.key});

  @override
  State<ReviewSettingsPage> createState() => _ReviewSettingsPageState();
}

class _ReviewSettingsPageState extends State<ReviewSettingsPage> {
  final _service = sl<NotificationService>();
  late final _reminder = dailyReminders.firstWhere((r) => r.id == 'review');
  bool? _on;
  int _minutes = 19 * 60;

  @override
  void initState() {
    super.initState();
    _loadReminder();
  }

  Future<void> _loadReminder() async {
    final on = await _service.isEnabled(_reminder);
    final m = await _service.minutesOf(_reminder);
    if (mounted) {
      setState(() {
        _on = on;
        _minutes = m;
      });
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
    );
    if (t == null) return;
    setState(() => _minutes = t.hour * 60 + t.minute);
    await _service.setReminder(_reminder, minutes: _minutes);
  }

  @override
  Widget build(BuildContext context) {
    final store = ReviewStore.instance;
    String two(int n) => n.toString().padLeft(2, '0');
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Réglages des révisions', color: _green),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const SectionTitle('RYTHME', padding: EdgeInsets.fromLTRB(20, 16, 20, 4)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Après chaque révision réussie, la suivante est repoussée. Une révision ratée revient le lendemain.',
                style: _latin.copyWith(fontSize: 12.5, height: 1.4, color: P.muted)),
          ),
          for (final e in ReviewStore.presets.entries)
            PremiumTile(
              selected: store.preset == e.key,
              leading: Icon(store.preset == e.key ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: P.gold),
              title: e.value.$1,
              subtitle: '${e.value.$2}\n${e.value.$3.join(', ')} jours',
              onTap: () => store.setPreset(e.key),
            ),
          const SectionTitle('À INCLURE', padding: EdgeInsets.fromLTRB(20, 16, 20, 4)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Les modules décochés n\'apparaissent plus dans « À réviser aujourd\'hui » '
                '(leur calendrier est gardé).',
                style: _latin.copyWith(fontSize: 12.5, height: 1.4, color: P.muted)),
          ),
          for (final e in ReviewStore.modules.entries)
            PremiumTile(
              title: e.value,
              trailing: Switch(value: store.isOn(e.key), onChanged: (v) => store.setModule(e.key, v)),
              onTap: () => store.setModule(e.key, !store.isOn(e.key)),
            ),
          const SectionTitle('RAPPEL', padding: EdgeInsets.fromLTRB(20, 16, 20, 4)),
          if (_on != null)
            PremiumTile(
              title: 'Rappel des révisions',
              subtitle: _on!
                  ? 'Chaque jour à ${two(_minutes ~/ 60)}:${two(_minutes % 60)}, seulement s\'il y a des révisions'
                  : 'Désactivé',
              trailing: Switch(
                value: _on!,
                onChanged: (v) async {
                  if (v) await _service.requestPermission();
                  setState(() => _on = v);
                  await _service.setReminder(_reminder, enabled: v);
                },
              ),
            ),
          if (_on == true)
            PremiumTile(
              leading: Icon(Icons.schedule_rounded, color: P.gold),
              title: 'Heure du rappel',
              subtitle: '${two(_minutes ~/ 60)}:${two(_minutes % 60)}',
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _pickTime,
            ),
        ]),
      ),
    );
  }
}
